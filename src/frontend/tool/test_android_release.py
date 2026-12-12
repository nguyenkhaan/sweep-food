"""Regression checks for the release gates; run with Python's unittest."""

import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

import android_release as release


class ReleaseGateTests(unittest.TestCase):
    def test_certificate_digest_supports_old_and_scheme_specific_sdk_output(self):
        digest = "a" * 64
        for prefix in ["Signer #1 ", "V2 Signer: ", "V3 Signer: ", "V3.1 Signer: "]:
            with self.subTest(prefix=prefix):
                self.assertEqual(
                    release.signer_certificate_digests(
                        prefix + "certificate SHA-256 digest: " + digest
                    ),
                    {digest},
                )

    def test_certificate_parser_retains_all_signers_for_pin_comparison(self):
        output = (
            "Signer #1 certificate SHA-256 digest: "
            + "a" * 64
            + "\n"
            + "Signer #2 certificate SHA-256 digest: "
            + "b" * 64
        )
        self.assertEqual(
            release.signer_certificate_digests(output), {"a" * 64, "b" * 64}
        )
        self.assertEqual(
            release.signer_certificate_digests("unrecognized output"), set()
        )

    def test_requires_build_number_and_rejects_untrusted_version_text(self):
        with tempfile.TemporaryDirectory() as folder:
            app = Path(folder)
            with patch.object(release, "APP", app):
                for value in ["1.0.0", "1.0.0+0", "1.0.0+2; echo unsafe"]:
                    (app / "pubspec.yaml").write_text("version: " + value + "\n")
                    with self.subTest(value=value), self.assertRaises(ValueError):
                        release.version()
                (app / "pubspec.yaml").write_text("version: 1.0.0+2\n")
                self.assertEqual(release.metadata()["tag"], "android-v1.0.0+2")

    def test_permission_audit_retains_sdk_limits_and_flags(self):
        with tempfile.TemporaryDirectory() as folder:
            manifest = Path(folder) / "AndroidManifest.xml"
            manifest.write_text("""<manifest xmlns:android="http://schemas.android.com/apk/res/android">
                <uses-permission android:name="android.permission.INTERNET" />
                <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" />
                <uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation" />
            </manifest>""")
            audited = {item["name"]: item for item in release.permissions(manifest)}
            self.assertEqual(
                audited["android.permission.READ_EXTERNAL_STORAGE"]["maxSdkVersion"],
                "32",
            )
            self.assertEqual(
                audited["android.permission.BLUETOOTH_SCAN"]["usesPermissionFlags"],
                "neverForLocation",
            )
            self.assertEqual(len(audited), 3)

    def test_missing_ci_signing_secrets_fail_before_writing_files(self):
        with patch.dict(release.os.environ, {}, clear=True):
            with self.assertRaisesRegex(ValueError, "Missing GitHub Actions secrets"):
                release.prepare_secrets()

    def test_wrong_firebase_package_is_rejected(self):
        import base64
        import json

        with tempfile.TemporaryDirectory() as folder:
            environment = {
                "RUNNER_TEMP": folder,
                "ANDROID_KEYSTORE_BASE64": base64.b64encode(b"test-only").decode(),
                "ANDROID_STORE_PASSWORD": "test-only",
                "ANDROID_KEY_ALIAS": "test-only",
                "ANDROID_KEY_PASSWORD": "test-only",
                "ANDROID_GOOGLE_SERVICES_BASE64": base64.b64encode(
                    json.dumps({"client": []}).encode()
                ).decode(),
            }
            with patch.dict(release.os.environ, environment, clear=True):
                with self.assertRaisesRegex(
                    ValueError, "Firebase config does not match"
                ):
                    release.prepare_secrets()


if __name__ == "__main__":
    unittest.main()
