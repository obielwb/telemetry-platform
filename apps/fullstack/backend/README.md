# Backend

Flask query API for application events, operational series, signals, timelines, and hypotheses. It also accepts hypothesis feedback and supports an optional model-refinement adapter.

The source separates domain entities, application use cases, repository ports, PostgreSQL adapters, and HTTP handlers. `run.py` is the local entry point; `lambda_handler.py` and the Dockerfile are deployment adapters.

Run `make backend` from the [repository root](../../../README.md) after migrating and seeding the local database. The supported endpoint is `http://127.0.0.1:5001`; `/docs` and `/openapi.json` describe the HTTP contract. `/health/live` checks liveness and `/health/ready` checks readiness.

The local configuration uses `AUTH_REQUIRED=0`. Optional Ollama settings are unset for the demo. See [security](../../../docs/security.md) before configuring remote services or exposing the API.

Tests cover request contracts and application logic, with separate PostgreSQL-backed cases. Database fixtures require a disposable `TEST_DATABASE_URL` and can truncate tables. See [testing](../../../docs/testing.md).
