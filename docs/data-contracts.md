# Data contracts

The implementation retains Portuguese identifiers and domain terminology. This document describes the public boundaries; source models, migrations, and the generated OpenAPI document remain authoritative for field details.

## Application events

[`worker/models.py`](../apps/fullstack/worker/src/argus_worker/models.py) defines the event envelope with these required fields:

| Field | Meaning |
| --- | --- |
| `timestamp` | Event time, normalized to UTC |
| `event_name` | Event family |
| `session_id` | Session identifier |
| `device_id` | Device identifier |

Optional dimensions include application environment, version and target, device metadata, user identifier, and event-specific payload fields. Recognized families include `request`, `screen_view`, `session`, `video_view`, `vitals`, and `error`; the parser also supports a generic event path.

[`worker/keys.py`](../apps/fullstack/worker/src/argus_worker/keys.py) derives stable event keys when the sender does not provide an event identifier. Clock-skew and incomplete-data indicators preserve questionable events for investigation rather than silently discarding them. User identifiers are hashed on API reads; raw ingestion is not anonymization.

## Change events

[`worker/changes.py`](../apps/fullstack/worker/src/argus_worker/changes.py) validates the change envelope:

| Field | Meaning |
| --- | --- |
| `source_table` | Explicitly supported source table |
| `op` | `i` insert, `u` update, `d` delete, or `r` snapshot read |
| `pk` | Nonempty object identifying the source row |
| `before`, `after` | Optional source row objects |
| `captured_at` | Capture time, normalized to UTC |
| `run_id` | Optional source-run identifier |

Source tables are allowlisted; a new source needs an intentional schema change. Row objects are flexible, while merge functions and relational constraints govern persistence. Change-log sequence numbers track ingestion order independently of event time.

The SQS consumers accept individual records or batches under their expected envelope keys. They validate records before persistence and quarantine invalid input when the configured dead-letter path is available. Delivery is at least once; idempotent database writes make retries safe for supported keys. This is not a claim of exactly-once queue delivery.

## Processing and analysis

The migrations under [`db/migrations`](../apps/fullstack/db/migrations) define the persistent contract. The public source schema uses a minimal set of 15 tables required by the retained transformations; it does not reproduce a historical external database. The synthetic demo exercises a subset of these tables. ETL watermarks track input progress, and gold checkpoints provide analysis boundaries. Analysis records capture catalog manifests and input references, while leases and fencing guard ownership.

Hypotheses contain scope, time windows, score, coverage, confidence, evaluation state, revision lineage, findings, evidence, and contradictions. Human feedback is recorded separately. A high score indicates strength under configured rules and inputs; it is not a calibrated probability or proof of a causal explanation.

## HTTP API

The API exposes `/openapi.json` and `/docs`. Most application routes live under `/api/v1`:

- `/events`, `/sessions/...`, `/devices/...`: event exploration and session detail.
- `/metrics/...`, `/series/...`, `/facets`: aggregations, dimensions, and operational series.
- `/clock`, `/sources`, `/signals`, `/timeline`: investigation time, source quality, current signals, and context.
- `/incidents`, `/live-events`, `/changes`, `/anomalies`: supporting investigation records.
- `/hypothesis-runs`, `/hypotheses`, `/hypotheses/{id}`: analysis runs and generated hypotheses.
- `POST /hypotheses/{id}/feedback`: operator feedback.
- `POST /hypotheses/{id}/refinement`: optional model-assisted refinement when configured.

`/health/live` and `/health/ready` distinguish process liveness from readiness. Errors use `application/problem+json` with a request identifier. Query windows and visibility are tied to the virtual clock; a valid database record beyond that time may be intentionally absent from a response.

The supported seed populates a synthetic subset of this contract. Empty responses for unseeded source families are expected.
