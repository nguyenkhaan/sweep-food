# FreshCheck release and rollback runbook

This runbook deploys a reviewed FreshCheck knowledge-base release to the Neon
PostgreSQL database configured by `DATABASE_URL`. PostgreSQL remains the runtime
source of truth. YAML is reviewed source material and
`data_freshness/build/freshcheck_kb.json` is the immutable release artifact.

## Safety rules

- Run every command from the directory shown in its section.
- Confirm the intended Neon project and branch before any write operation.
- Never print, paste into command history, or commit `DATABASE_URL`.
- Create a Neon branch or restorable backup before migration and activation.
- Keep the prior release artifact; rollback verifies its version and checksum.
- Do not delete prior KB rows or FreshCheck assessments during a data rollback.
- KB 0.5.0 is a curated scope cutover: exactly 100 catalog ingredients each
  have their own `FOOD_<code>` rubric. Its manifest sets `reviewed_only: true`;
  prior mappings outside that manifest and automatic exact-name candidates do
  not enter the new active release. Historical versions and assessments remain.
- All 100 reviewed catalog codes must resolve before activation. If one is
  missing or ambiguous, repair the catalog/reviewed mapping first; do not map
  it to another food or mark it optional just to complete a seed.
- A missing reviewed storage basis is represented by an empty shelf-life
  object and permits a sensory-only result, not an invented expiry. Verify
  both this path and explicit unknown observations before activation.

## 1. Build and validate the artifact

From `data_freshness`:

```bash
uv sync --all-groups --frozen
uv run python scripts/build_kb.py
timeout 100s uv run pytest -q tests
uv run ruff check scripts/build_kb.py tests/test_kb_invariants.py
uv run ruff format --check scripts/build_kb.py tests/test_kb_invariants.py
uv run mypy --strict scripts/build_kb.py
```

Record the printed `kb_version`, `source_commit`, checksum, and record counts in
the release note. Do not edit the generated JSON by hand.

## 2. Pre-deployment record and backup

Before changing Neon, record:

- deployment commit SHA;
- current Alembic revision from `uv run alembic current`;
- active KB version and checksum from `freshcheck_kb_versions`;
- the Neon project/branch name and backup or branch identifier;
- the prior release artifact location.

Stop if the configured database, active KB, or migration revision differs from
the approved release record.

## 3. Validate, migrate, stage, and activate

From `src/backend`, with `DATABASE_URL` already provided by the deployment
secret store:

### Primary recommended release path (atomic stage, preserve mappings, and activate)

1. Apply database migrations (ensures all schema tables exist before catalog queries):

```bash
uv run alembic upgrade head
```

2. Build the immutable release artifact and dry-run to verify record counts, reviewed scope, and catalog-code resolution:

```bash
uv run python src/seed_freshness.py --dry-run
```

3. Atomically stage the artifact, resolve its reviewed catalog identities, and activate the new release. Normal manifests preserve prior mappings; the curated 0.5.0 manifest explicitly limits coverage to its 100 reviewed ingredients:

```bash
uv run python src/seed_freshness.py --apply --actor "release:<deployment-id>"
```

### Release inspection

To inspect the artifact without database connection, run:

```bash
uv run python -m scripts.sync_freshcheck_kb \
  --artifact ../../data_freshness/build/freshcheck_kb.json \
  --dry-run
```

The dry-run also accepts historical artifacts without per-option guidance so
they can be inspected before rollback. Staging a new release rejects missing,
empty, or whitespace-only `guidance_vi`; a successful dry-run alone does not
guarantee that an old artifact can be staged.

All production database writes must use `src/seed_freshness.py` to ensure that existing active mappings are carried forward and coverage is preserved.
## 4. Smoke verification

Use a non-sensitive owner account and verify:

1. `GET /api/freshness/questions` returns the active `kb_version` for a reviewed
   mapping.
2. Assessment of a mapped batch without a printed expiry writes one immutable
   assessment, one zero-delta metadata audit, and a conservative expiry.
3. Repeating the assessment with the same idempotency key creates no second
   assessment or audit.
4. A manufacturer expiry is unchanged.
5. The notification scan creates one classification for the saved expiry and a
   repeated scan creates no duplicate.
6. Recommendation inference receives `hours_to_expire` derived from the
   earliest owned active batch expiry; inventory quantity and FEFO ordering are
   unchanged.

## 5. Roll back KB data

Use the exact previously recorded artifact. The command rejects a different
checksum, a never-activated staged release, or a missing version.

```bash
uv run python -m scripts.sync_freshcheck_kb \
  --artifact <path-to-previous-freshcheck_kb.json> \
  --dry-run

uv run python -m scripts.sync_freshcheck_kb \
  --artifact <path-to-previous-freshcheck_kb.json> \
  --rollback \
  --actor "rollback:<incident-id>"
```

After rollback, repeat the question and assessment smoke checks. Existing
assessments retain their original KB/rule versions and must not be rewritten.

## 6. Roll back application or schema

- Roll back application code by redeploying the previously recorded commit.
- Prefer leaving additive FreshCheck tables in place during an application
  rollback so assessment history remains available.
- Run an Alembic downgrade only with owner approval and a verified backup. The
  assessment migration downgrade removes assessment history, so it is not the
  normal rollback path.
- Never repair a failed migration with ad-hoc destructive SQL.

## 7. Deploy questionnaire illustrations

The backend image includes `freshcheck_media/webp_manifest.json` and the WebP
files under `freshcheck_media/webp`. Its Dockerfile sets
`FRESHCHECK_MEDIA_DIR=/app/freshcheck_media`; an environment variable in Render
can override this path. The manifest maps each exact
`<catalog-code>/<axis>/<option-value>` to its WebP filename. Only a matching
`FOOD_<catalog-code>` rubric in the active database release receives an image.
A legacy release with generic rubrics such as `LEAFY_VEG` will not receive these
images. Prepare and verify the reviewed KB/mapping release using sections 1–4.

Review image source and content before publishing. The supplied images cover
only some options for catalog codes 4005, 7028, and 20354; missing options
remain text-only. In particular, tomato `observation_1/bat_thuong_nghiem_trong`
and `observation_2/binh_thuong` have no supplied image. Do not substitute an
image for a different option.

To deploy image changes, commit the manifest and WebP files under
`src/backend/freshcheck_media` and deploy the backend image through the normal
Render workflow. Confirm `FORWARDED_ALLOW_IPS` is configured correctly for the
trusted proxy so URLs use HTTPS. Verify an authenticated
`GET /api/freshness/questions?master_ingredient_id=<uuid>` returns the intended
`kb_version`, `archetype_id`, and option image URLs. Fetch a returned URL without
authentication and check for `200 image/webp`; unlisted filenames must return
`404`. If an image is missing, the question text and answer choices remain usable.
