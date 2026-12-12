"""Validate and package the Android APK used by GitHub Releases (stdlib only)."""

from __future__ import annotations

import argparse
import base64
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET
import zipfile
from pathlib import Path

APP = Path(__file__).resolve().parents[1]
ROOT = APP.parents[1]
ANDROID_NS = "{http://schemas.android.com/apk/res/android}"


def version() -> str:
    match = re.search(
        r"^version:\s*(\d+\.\d+\.\d+\+[1-9]\d*)\s*$",
        (APP / "pubspec.yaml").read_text(encoding="utf-8"),
        re.M,
    )
    if not match:
        raise ValueError("pubspec.yaml must contain version: x.y.z+N (N > 0)")
    return match[1]


def metadata() -> dict:
    full = version()
    return {"version": full, "name": full.split("+")[0], "tag": f"android-v{full}"}


def permissions(manifest: Path) -> list[dict]:
    root = ET.parse(manifest).getroot()
    return sorted(
        [
            {
                "tag": item.tag,
                **{
                    key.removeprefix(ANDROID_NS): value
                    for key, value in item.attrib.items()
                },
            }
            for item in root
            if item.tag.startswith("uses-permission")
        ],
        key=lambda item: (item["name"], item["tag"]),
    )


def check() -> None:
    version()
    fingerprint = (
        (APP / "android/release-certificate.sha256").read_text(encoding="utf-8").strip()
    )
    if not re.fullmatch(r"[0-9a-f]{64}", fingerprint):
        raise ValueError("Missing or invalid public release certificate fingerprint")
    tracked = subprocess.check_output(
        ["git", "ls-files"], cwd=ROOT, text=True
    ).splitlines()
    sensitive = [
        p
        for p in tracked
        if re.search(
            r"(^|/)key\.properties$|\.(jks|keystore|p12|p8)$|(^|/)[^/]*service[-_]account[^/]*\.json$",
            p,
            re.I,
        )
    ]
    if sensitive:
        raise ValueError(
            "Signing/store credentials are tracked: " + ", ".join(sensitive)
        )
    gradle = (APP / "android/app/build.gradle.kts").read_text(encoding="utf-8")
    if re.search(r'signingConfigs\.getByName\("debug"\)', gradle):
        raise ValueError("Release must never fall back to debug signing")
    if (
        'signingConfigs.getByName("release")' not in gradle
        or "releaseRequested" not in gradle
    ):
        raise ValueError("Missing release signing validation")
    source = ET.parse(APP / "android/app/src/main/AndroidManifest.xml").getroot()
    if not any(
        node.get(ANDROID_NS + "name") == "android.permission.INTERNET"
        for node in source.findall("uses-permission")
    ):
        raise ValueError("Main manifest must explicitly declare INTERNET")
    config = json.loads((APP / "config/prod.json").read_text(encoding="utf-8"))
    if (
        config.get("FLAVOR") != "prod"
        or config.get("BACKEND") != "live"
        or config.get("API_BASE_URL") != "https://sweep-food-backend.onrender.com/api"
    ):
        raise ValueError(
            "Release must use the official Render production configuration"
        )
    banned = re.compile(
        r"eraseDatabaseOnSchemaChange|DevMenu|seedFixtures|debugPrintRebuildDirtyWidgets|debugDefaultTargetPlatformOverride"
    )
    for path in (APP / "lib").rglob("*.dart"):
        if banned.search(path.read_text(encoding="utf-8")):
            raise ValueError(
                f"Review debug affordance before release: {path.relative_to(APP)}"
            )
    print("Release hygiene passed; version " + version())


def prepare_secrets() -> None:
    required = [
        "ANDROID_KEYSTORE_BASE64",
        "ANDROID_STORE_PASSWORD",
        "ANDROID_KEY_ALIAS",
        "ANDROID_KEY_PASSWORD",
        "ANDROID_GOOGLE_SERVICES_BASE64",
    ]
    missing = [key for key in required if not os.environ.get(key)]
    if missing:
        raise ValueError("Missing GitHub Actions secrets: " + ", ".join(missing))
    keystore = Path(os.environ["RUNNER_TEMP"]) / "sweepfood-release.jks"
    keystore.write_bytes(
        base64.b64decode(os.environ["ANDROID_KEYSTORE_BASE64"], validate=True)
    )
    keystore.chmod(0o600)
    google = base64.b64decode(
        os.environ["ANDROID_GOOGLE_SERVICES_BASE64"], validate=True
    )
    firebase = json.loads(google)
    packages = {
        client.get("client_info", {}).get("android_client_info", {}).get("package_name")
        for client in firebase.get("client", [])
    }
    if "com.example.sweepfood" not in packages:
        raise ValueError("Firebase config does not match com.example.sweepfood")
    (APP / "android/app/google-services.json").write_bytes(google)
    props = {
        "storeFile": keystore.as_posix(),
        "storePassword": os.environ["ANDROID_STORE_PASSWORD"],
        "keyAlias": os.environ["ANDROID_KEY_ALIAS"],
        "keyPassword": os.environ["ANDROID_KEY_PASSWORD"],
    }

    # java.util.Properties treats backslashes specially. Reject line breaks too.
    def escape(value: str) -> str:
        if "\n" in value or "\r" in value:
            raise ValueError("Signing credentials must not contain line breaks")
        return value.replace("\\", "\\\\").replace(" ", "\\ ")

    path = APP / "android/key.properties"
    path.write_text(
        "\n".join(key + "=" + escape(value) for key, value in props.items()) + "\n"
    )
    path.chmod(0o600)
    print("Release signing and Firebase files prepared (values not logged)")


def signer_certificate_digests(output: str) -> set[str]:
    # SDK 37 labels each signing scheme as "V2 Signer:"; older SDKs use "Signer #1".
    return {
        digest.lower()
        for digest in re.findall(
            r"^(?:Signer #\d+ |V\d(?:\.\d+)? Signer: )certificate SHA-256 digest: ([0-9a-fA-F]{64})\s*$",
            output,
            flags=re.M,
        )
    }


def package(apk: Path, manifest: Path, apksigner: Path) -> None:
    check()
    merged = ET.parse(manifest).getroot()
    app = merged.find("application")
    if merged.get("package") != "com.example.sweepfood" or app is None:
        raise ValueError("APK manifest has an unexpected application identity")
    if app.get(ANDROID_NS + "debuggable", "false") != "false":
        raise ValueError("Debuggable APK must not be released")
    full = version()
    if (
        merged.get(ANDROID_NS + "versionName") != full.split("+")[0]
        or merged.get(ANDROID_NS + "versionCode") != full.split("+")[1]
    ):
        raise ValueError("Merged APK version differs from pubspec.yaml")
    actual_permissions = permissions(manifest)
    expected = json.loads(
        (APP / "android/release-permissions.json").read_text(encoding="utf-8")
    )
    if actual_permissions != expected:
        raise ValueError(
            "Merged release permissions changed; review android/release-permissions.json before shipping"
        )
    result = subprocess.run(
        [str(apksigner), "verify", "--verbose", "--print-certs", str(apk)],
        capture_output=True,
        text=True,
        check=True,
    )
    digests = signer_certificate_digests(result.stdout)
    expected_cert = (
        (APP / "android/release-certificate.sha256")
        .read_text(encoding="utf-8")
        .strip()
        .lower()
    )
    if digests != {expected_cert} or "CN=Android Debug" in result.stdout:
        raise ValueError(
            "APK is not signed by SweepFood's registered release certificate"
        )
    data = metadata()
    output = APP / "build/github-release" / data["version"]
    output.mkdir(parents=True, exist_ok=True)
    target = output / f"SweepFood-{data['version']}.apk"
    shutil.copy2(apk, target)
    symbols = APP / "build/symbols" / data["version"]
    mapping = APP / "build/app/outputs/mapping/release/mapping.txt"
    symbol_files = sorted(symbols.glob("*.symbols"))
    if not symbol_files or not mapping.is_file():
        raise ValueError("Missing Dart symbols or R8 mapping from this exact build")
    archive = output / f"SweepFood-{data['version']}-symbols.zip"
    with zipfile.ZipFile(archive, "w", zipfile.ZIP_DEFLATED) as bundle:
        for path in symbol_files:
            bundle.write(path, "dart/" + path.name)
        bundle.write(mapping, "android/mapping.txt")
    data.update(
        {
            "commit": subprocess.check_output(
                ["git", "rev-parse", "HEAD"], cwd=ROOT, text=True
            ).strip(),
            "application_id": "com.example.sweepfood",
            "certificate_sha256": expected_cert,
            "apk_size_bytes": target.stat().st_size,
            "merged_permissions": actual_permissions,
            "api_base_url": "https://sweep-food-backend.onrender.com/api",
            "on_device_verified": False,
        }
    )
    (output / "build-metadata.json").write_text(json.dumps(data, indent=2) + "\n")
    files = sorted(path for path in output.iterdir() if path.name != "SHA256SUMS.txt")
    (output / "SHA256SUMS.txt").write_text(
        "".join(
            hashlib.sha256(path.read_bytes()).hexdigest() + "  " + path.name + "\n"
            for path in files
        )
    )
    print("Signed release packaged at " + str(output))


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "command", choices=["check", "metadata", "prepare-secrets", "package"]
    )
    parser.add_argument("--apk", type=Path)
    parser.add_argument("--manifest", type=Path)
    parser.add_argument("--apksigner", type=Path)
    args = parser.parse_args()
    if args.command == "check":
        check()
    elif args.command == "metadata":
        data = metadata()
        print(json.dumps(data))
        if os.environ.get("GITHUB_OUTPUT"):
            with open(os.environ["GITHUB_OUTPUT"], "a") as output:
                output.write(
                    "".join(key + "=" + value + "\n" for key, value in data.items())
                )
    elif args.command == "prepare-secrets":
        prepare_secrets()
    else:
        if not all([args.apk, args.manifest, args.apksigner]):
            parser.error("package requires --apk, --manifest, --apksigner")
        package(args.apk.resolve(), args.manifest.resolve(), args.apksigner.resolve())


if __name__ == "__main__":
    try:
        main()
    except (ValueError, OSError, subprocess.CalledProcessError) as error:
        print("Release validation failed: " + str(error), file=sys.stderr)
        sys.exit(1)
