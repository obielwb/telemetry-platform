# Testing

Tests cover contracts and implementation behavior at several levels. None of the commands below establishes production capacity or deployment readiness.

## Public checks

From the repository root:

```sh
make test
make lint
make frontend-build
make privacy-check
```

`make check` collects the supported public checks. Read its output for skips as well as failures.

| Area | What the suite exercises |
| --- | --- |
| Backend | Request validation, query contracts, normalization, redaction, signals, hypotheses, errors, authentication, and optional refinement adapters |
| Worker | Event models, change envelopes, idempotent keys, queue consumption, and persistence integration |
| Processing | ETL, watermarks, checkpoint capture, claims, fencing, rule evaluation, source quality, hypothesis revisions, and visibility |
| Simulator | Virtual clock, replay emission, and fault behavior |
| Frontend | API contracts, operational state, hypothesis presentation, pagination, and theme behavior |
| Authorizer and tools | Token handling and support-tool behavior |

Tests that rely on removed historical inputs are not a supported public validation path. Public fixtures should contain generated data only.

## Database-backed tests

Use a dedicated disposable database. The local test database is `argus_public_test` on `127.0.0.1:55433`, separate from `argus_public`. Start the dedicated container with `make db-up` before running database suites.

Several Python fixtures apply migrations and truncate tables between tests. `TEST_DATABASE_URL` must never point to the demo database or a shared database. Suites skip database-dependent cases when the connection is absent or unavailable; this means a successful exit can include untested SQL paths.

Database tests should run serially unless their database isolation is explicitly arranged. Concurrent suites that truncate the same tables can invalidate one another.

## Browser tests

The frontend's [`playwright.config.ts`](../apps/fullstack/frontend/playwright.config.ts) starts a backend on port `5100` and serves a static frontend build on port `3100`. These differ from the interactive development ports. Install the Playwright Chromium browser before exercising browser suites:

```sh
cd apps/fullstack/frontend
npx playwright install chromium
```

Review the configuration and SQL fixture before running `npm run test:e2e`: browser integration requires a migrated test database, suitable fixture data, and an exported frontend built against the test API. The configuration is retained as a development aid; `make test` is not a promise that browser integration ran.

## Scope of evidence

The synthetic seed is a demonstration dataset, not a benchmark. Retained load-test scripts and observability templates do not imply that their targets or thresholds have been verified for this public edition. Cloud resources, SQS delivery, Kubernetes scheduling, and optional external model availability require separate environment-specific validation.
