"""Print REC-0312 source/export evidence, read-only. Run from any directory."""
import csv
import hashlib
import json
from collections import Counter
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = ROOT / 'sweep-food-AI/data/processed/recipes'
EXPORT = ROOT / 'src/backend/AI/data/catalog'
MIRROR = ROOT / 'sweep-food-AI/data/main/catalog'
KEYS = {'recipes': 'id', 'recipe_ingredients': 'recipe_id',
        'recipe_canonical_mapping': 'canonical_recipe_id'}


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def rows(path):
    if path.suffix == '.json':
        yield from json.loads(path.read_bytes())
    else:
        with path.open(encoding='utf-8-sig', newline='') as handle:
            yield from csv.DictReader(handle)


def records(path, key, selected=None):
    # A multiset (not a set) detects omitted or duplicated ingredient rows.
    return Counter(json.dumps(row, sort_keys=True, ensure_ascii=False) for row in rows(path)
                   if selected is None or row[key] in selected)


def main():
    manifest = json.loads((EXPORT / 'catalog_manifest.json').read_bytes())
    ids = set(manifest['selected_recipe_ids'])
    limits = dict(zip(KEYS, (manifest['count'], manifest['ingredient_rows'], manifest['mapping_rows'])))
    files = {}
    valid = len(ids) == len(manifest['selected_recipe_ids']) == manifest['count'] and digest(EXPORT / 'catalog_manifest.json') == digest(MIRROR / 'catalog_manifest.json')
    for stem, key in KEYS.items():
        for extension in ('csv', 'json'):
            name = f'{stem}.{extension}'
            expected = manifest['source_sha256'][name]
            source_hash, export_hash, mirror_hash = (digest(base / name) for base in (SOURCE, EXPORT, MIRROR))
            wanted = records(SOURCE / name, key, ids)
            actual = records(EXPORT / name, key)
            same = wanted == actual
            ok = source_hash == expected and export_hash == mirror_hash and same and actual.total() == limits[stem]
            files[name] = dict(key=key, manifest_source_sha256=expected, source_sha256=source_hash, export_sha256=export_hash,
                               mirror_sha256=mirror_hash, export_rows=actual.total(), selected_source_rows=wanted.total(),
                               equal_including_multiplicities=same, passed=ok)
            valid &= ok
    print(json.dumps(dict(revision=manifest['revision'], source=str(SOURCE.relative_to(ROOT).as_posix()),
                          export=str(EXPORT.relative_to(ROOT).as_posix()), mirror=str(MIRROR.relative_to(ROOT).as_posix()),
                          selected_ids=len(ids), passed=valid, files=files), indent=2))
    return 0 if valid else 1


if __name__ == '__main__':
    raise SystemExit(main())
