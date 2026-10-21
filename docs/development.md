# Local development

Run commands from the repository root. Root targets forward to [`apps/fullstack/Makefile`](../apps/fullstack/Makefile), where the service layout is preserved.

## Setup

Install Python 3.12+, uv, Node.js and npm, GNU Make, and Docker. Then run:

```sh
make setup
make db-up
make migrate
make seed
```

`db-up` manages the dedicated `telemetry-public-db-1` container on loopback port `55433`. Use the fresh `argus_public` database for demo work. The public defaults are local credentials for this isolated container, not credentials for any shared environment.

`migrate` applies numbered SQL files through [`tools/migrate.py`](../apps/fullstack/tools/migrate.py). The runner records checksums in `public.schema_migrations` and applies each pending file in its own transaction. Add a new numbered migration for schema changes; editing an applied migration causes a checksum mismatch.

`seed` runs [`tools/seed_demo.py`](../apps/fullstack/tools/seed_demo.py). It generates operational signal changes and application events and advances the local ETL with a fixed virtual clock. It requires no imported dataset and is designed for repeatable invocation. It does not emulate every reference ingestion or source family. It does not start the analysis worker; hypothesis screens may remain empty after seeding.

## Start the application

In separate terminals:

```sh
make backend
```

```sh
make frontend
```

The backend listens at `http://127.0.0.1:5001`, and the frontend at `http://127.0.0.1:3000`. Keep the hostname consistent when changing CORS or frontend configuration.

The dashboard retains its Portuguese access screen. Enter 64 zeroes as the local demo token when prompted. The local API disables authentication, and this token is only a browser format placeholder. Closing the browser tab ends its stored access session.

## Configuration boundaries

| Setting | Purpose |
| --- | --- |
| `DATABASE_URL` | Database connection for the API, tools, and processing |
| `TEST_DATABASE_URL` | Separate disposable database for integration tests |
| `AUTH_REQUIRED` | Backend Bearer enforcement; local demo uses `0` |
| `CORS_ORIGINS` | Allowed dashboard origins |
| `USER_ID_HASH_SALT` | Stable salt used for user identifiers in API responses |
| `NEXT_PUBLIC_API_URL` | Browser API base URL, embedded in the frontend build |
| `NEXT_PUBLIC_HYPOTHESES_SOURCE` | Selects API or explicit mock hypothesis data |
| `OLLAMA_URL` | Optional refinement endpoint; leave unset for the demo |

See the checked-in example configuration and the Makefile for public defaults. Keep personal configuration untracked. A `NEXT_PUBLIC_*` value is visible to browser users and must never contain a secret.

## Work on a component

Each Python service has its own `pyproject.toml` and uv environment. The shared package is under [`common`](../apps/fullstack/common). Run service commands from the relevant directory so dependency resolution uses the intended project.

The frontend is a Next.js application with `output: "export"`. `make frontend-build` checks the production build; generated output is not source. Unit and contract tests use Vitest. Browser tests use Playwright and their own API/static-server ports; see [testing](testing.md).

Use `make help` for the public command surface. Cloud deployment, credential rotation, historical import, and destructive reset commands are intentionally outside this local workflow.
