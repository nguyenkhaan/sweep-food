# Changelog

All notable backend changes are recorded in this file. The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Changed

- Recipe suggestions and meal plans now recognize snails, freshwater clams and other shellfish, plus additional ingredient names across all eight allergy groups. Similar names such as oyster mushrooms do not by themselves indicate an allergen; an unknown ingredient is still unverified.
- Profile updates and recommendations now share normalization rules for health conditions, allergies, and disliked ingredients. Updates still reject invalid input; recommendations still tolerate malformed stored preferences.
- Authentication and profile requests now share contact validators. Catalog import commands share text normalization, JSON I/O and nutrition-row naming. The Compose ARQ entry point (`src.module.notification.notification_worker.WorkerSettings`) is now the only notification worker implementation.
- The catalog, pantry parser, cooking matcher and recommendation pipeline now source their ingredient name rules from `AI/ingredient_names.py`. Candidate retrieval reuses each pantry item's matches for diversity selection; recommendation response mapping lives in the API mapper.

### Removed

- Superseded root/backend/frontend implementation plans, execution trackers, and
  task-specific authentication/user/planning API specs. Current API, product,
  database and operational documentation remains; navigation and code comments
  no longer point to the removed documents.

## Changelog Rules

- Add user-visible, API-contract, schema, security, operational, or dependency changes under `Unreleased` in the same change set.
- Move `Unreleased` entries into a dated semantic version only when that version is released.
- Write entries in terms of observable behavior and migration impact, not internal implementation trivia.
- Call out breaking API, database, authentication, or environment changes explicitly under `Changed`, `Removed`, or `Security`.
- Never include credentials, phone numbers, email addresses, OTPs, tokens, or private provider configuration.
