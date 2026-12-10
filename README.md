# Telemetry Platform

**A distributed telemetry and incident-investigation platform.** It ingests application events and source-row changes through a queue, transforms them across PostgreSQL `bronze`/`silver`/`gold` layers, detects anomalies and source-quality issues with a deterministic engine, and turns the results into a scored, evidence-backed incident timeline in a dashboard.

> This is a standalone public edition of a collaborative systems project. The service implementation and the Portuguese UI/domain identifiers are retained, while the documentation and the local demo are English and self-contained: no partner datasets, credentials, deployment state, or original project materials are distributed. The included AWS and Kubernetes files are reference templates, not a verified deployment.

---

## Contents

- [Why it exists](#why-it-exists)
- [Highlights](#highlights)
- [Architecture](#architecture)
- [Quickstart](#quickstart)
- [Project map](#project-map)
- [Tech stack](#tech-stack)
- [Design notes and limitations](#design-notes-and-limitations)
- [Validation](#validation)
- [Documentation](#documentation)
- [Contributors](#contributors)

## Why it exists

Streaming delivery chains are usually monitored in silos: the player, CDN, backend, identity, and catalog teams each have their own panels and their own metric vocabulary. During an incident, triage spends more time deciding *who* fixes it than actually fixing it, and degradations that do not raise errors (high buffering, slow startup) never trip the current alerts at all.

This platform attacks that with one ingestion contract, one normalized vocabulary, and one investigation surface: an asynchronous ingestion pipeline writes raw input into PostgreSQL, SQL transformations canonicalize it into queryable facts, and a deterministic engine groups findings into hypotheses with explicit evidence and contradictions. The dashboard then returns a single timeline of the incident with the affected window made explicit.

## Highlights

- **One ingestion contract, two streams** — application events and source-row changes arrive through separate queues, are validated against an explicit envelope, and are persisted idempotently so at-least-once delivery is safe to retry.
- **Layered data model in PostgreSQL** — `bronze` (raw, append-only log + merged current tables), `silver` (normalized, UTC-consistent facts), and `gold` (features, quality, hypotheses, evidence), with most transformation logic living in versioned SQL migrations.
- **A virtual clock** — every read view filters on `sim.now()`, so a replayed historical dataset behaves like a live system without leaking the "future", and delayed sources are distinguished from real anomalies.
- **Explainable analysis** — rule families, evidence, contradictions, revision lineage, and coverage/confidence scores; a high score means strong evidence under configured rules, not proven causation.
- **Two presentation surfaces** — a hexagonal Flask query API (`GET /docs` serves OpenAPI) and a static-export Next.js dashboard backed by React Query.
- **Optional model refinement** — a separate adapter that is disabled unless explicitly configured; the deterministic engine remains the core path.

## Architecture

![Telemetry Platform architecture: sources feed an API Gateway ingestion edge and SQS queues, ECS workers write PostgreSQL bronze, SQL ETL builds silver and gold, a deterministic analysis engine writes hypotheses, and a Flask API serves the Next.js incident dashboard](docs/images/architecture.svg)

<details>
<summary>Text version (Mermaid)</summary>

```mermaid
flowchart LR
    subgraph Ingest["Ingestion (reference path)"]
        App["Application events"] --> APIGW["HTTP ingestion API"]
        Sim["Change replay"] --> APIGW2["HTTP changes API"]
        APIGW --> QE["SQS · events"]
        APIGW2 --> QC["SQS · changes"]
        QE --> WE["Event worker"]
        QC --> WM["Merge worker"]
    end

    subgraph DB["PostgreSQL"]
        WE --> Bronze["bronze · raw log + current tables"]
        WM --> Bronze
        Bronze -->|"incremental SQL ETL"| Silver["silver · normalized facts"]
        Silver -->|"incremental SQL ETL"| Gold["gold · features + context"]
    end

    subgraph Read["Read and analysis"]
        Gold --> Engine["Deterministic analysis"]
        Engine --> Hypo["Findings, hypotheses, evidence"]
        Gold --> API["Flask query API · :5001"]
        Hypo --> API
        API --> UI["Next.js dashboard · :3000"]
    end

    Seed["Synthetic seed (local demo)"] -.-> Bronze
```

</details>

Inside the database, data moves through layers that each do one job:

| Layer | Holds | Why it exists |
| --- | --- | --- |
| `bronze` | An append-only `change_log`, a merged *current* table per source, and application events | The log is the source of truth; the current table is its `MERGE`. The current state can be rebuilt from the log. |
| `silver` | Normalized signal buckets and session facts | Canonicalizes time and keeps immutable versions tied to a log-sequence number. |
| `gold` | Feature buckets, quality signals, incident context, hypotheses, and evidence | Read products and the explainable results of the analysis engine. |
| `processing` state | Runs, claims, leases, cursors, checkpoints | Coordinates and fences concurrent analysis by checkpoint. |

The supported **local demo path** seeds synthetic input directly with `make seed`; the SQS workers, simulator, Terraform, and Kubernetes files describe additional ingestion and deployment paths and are retained for reference.

## Quickstart

Run the full stack locally with Docker and no cloud credentials.

**Prerequisites:** Python 3.12+, [uv](https://docs.astral.sh/uv/), Node.js (see `.nvmrc`) with npm, GNU Make, and a running Docker daemon.

```sh
# from the repository root
make setup      # install locked Python and frontend dependencies
make db-up      # start the dedicated PostgreSQL container on 127.0.0.1:55433
make migrate    # apply the ordered SQL migrations
make seed       # load synthetic events and run the ETL
```

Then start each service in its own terminal:

```sh
make backend    # Flask query API on http://127.0.0.1:5001
```

```sh
make frontend   # dashboard on http://127.0.0.1:3000
```

Open <http://127.0.0.1:3000> and, if the Portuguese access screen appears, paste the local demo token:

```text
0000000000000000000000000000000000000000000000000000000000000000
```

This value only passes the browser's token-format check — the local API runs with `AUTH_REQUIRED=0`. PostgreSQL, the API, and the frontend all bind to loopback; this is a local development configuration, not a hardened deployment. Stop the database with `make db-stop`.

- The dedicated container is `telemetry-public-db-1`; the demo database is `argus_public` and tests use a separate `argus_public_test`.
- The seed is synthetic and repeatable; it requires no private dataset. It runs ETL but does not start the analysis worker, so hypothesis screens can remain empty.
- API readiness: <http://127.0.0.1:5001/health/ready> · API contract: <http://127.0.0.1:5001/docs>

## Project map

Everything lives under [`apps/fullstack`](apps/fullstack):

| Service | Responsibility |
| --- | --- |
| [`backend`](apps/fullstack/backend) | Flask query API (domain / use cases / repository ports / SQL adapters / HTTP handlers), hypothesis feedback, optional refinement adapter |
| [`frontend`](apps/fullstack/frontend) | Next.js + React Query dashboard with a static-export build |
| [`processing`](apps/fullstack/processing) | Incremental ETL, analysis coordination, detection, and hypothesis generation |
| [`db`](apps/fullstack/db) | Ordered PostgreSQL migrations and database functions |
| [`worker`](apps/fullstack/worker) | Validated SQS ingestion for changes and application events |
| [`common`](apps/fullstack/common) | Shared database, lifecycle, logging, and observability helpers |
| [`simulator`](apps/fullstack/simulator) | Virtual-time source replay and fault injection |
| [`loader`](apps/fullstack/loader) | Bulk-loading implementation for externally supplied inputs |
| [`tools`](apps/fullstack/tools) | Migration runner, synthetic seed, and support utilities |
| [`authorizer`](apps/fullstack/authorizer) | Bearer-token Lambda authorizer reference |
| [`agente`](apps/fullstack/agente) | Experimental model-driven investigation pilot with synthetic tests |
| [`infra`](apps/fullstack/infra) · [`k8s`](apps/fullstack/k8s) | AWS Terraform and Kubernetes reference templates |

## Tech stack

| Area | Choices |
| --- | --- |
| Services | Python 3.12, `uv`, Pydantic; Flask + gunicorn for the API |
| Data | PostgreSQL 16; transformations and coordination state defined in SQL migrations |
| Messaging | Amazon SQS (with dead-letter queues) in the reference ingestion path |
| Frontend | Next.js (static export), React 19, React Query, Radix UI primitives, Tailwind CSS |
| Testing | pytest, Vitest + Testing Library, Playwright |
| Infrastructure | Docker, Terraform, Kubernetes (reference templates) |

## Design notes and limitations

- PostgreSQL holds both the data layers and much of the transformation logic, which keeps checkpoints and derived state close to the underlying transactions and makes the pipeline inspectable — at the cost of coupling processing to database functions and requiring careful migration and query planning.
- Hypotheses are **investigative suggestions**, including contradictory or insufficient evidence; scores express rule-based evidence strength, not calibrated probabilities or verified root causes.
- The synthetic seed demonstrates behavior. It is **not** evidence of production accuracy, throughput, or resilience, and the retained load-test scripts and observability templates do not imply their targets were verified for this edition.
- Optional model refinement moves investigation data to an external service when configured; it is off by default and is not needed for the demo.
- The Terraform and Kubernetes files are reference material with environment-specific assumptions and require independent review before any real deployment.

## Validation

```sh
make test           # Python suites (pytest) and frontend unit/contract suites (Vitest)
make lint           # ruff for Python, ESLint for the frontend
make frontend-build # type-check and static-export the dashboard
make privacy-check  # scan the publishable tree for private material and broken links
make check          # runs all of the above
```

Database-backed tests need the dedicated test database (`make db-up`); some suites skip cleanly when it is unavailable, so a green run can still include untested SQL paths. A passing unit suite alone does not verify ingestion infrastructure or cloud deployment. See [testing](docs/testing.md) for scope and prerequisites.

## Documentation

| Document | Covers |
| --- | --- |
| [Architecture](docs/architecture.md) | Data flow, layer responsibilities, time and reproducibility, tradeoffs |
| [Local development](docs/development.md) | Setup, commands, configuration boundaries, working on a component |
| [Data contracts](docs/data-contracts.md) | Event and change envelopes, processing/analysis model, HTTP API surface |
| [Security](docs/security.md) | Local-demo boundaries, data handling, optional auth and model refinement |
| [Testing](docs/testing.md) | Public checks, database-backed suites, browser tests, scope of evidence |

Each service also has its own README linked from the [project map](#project-map).

## Contributors

Originally built by a student team as a collaborative distributed-systems project. This public edition preserves the service implementation; the documentation and examples are English and synthetic. Credit to every contributor:

Christian Vinícius Gandra dos Santos · Diego Figueiredo Silva · Gabriel Willian Bartmanovicz · Lívia Sabóia Tavares · Lorenzo Ferrari Aggio · Luiz Gustavo Borges Oliveira · Nicole Riedla Paiva Neves · Vinícius de Castro Cadena

See [contributing](CONTRIBUTING.md) for change and attribution guidelines.
