# Ingestion workers

SQS consumers validate and persist two input streams: source-row changes and application events. Event models use Pydantic; source changes use an explicit envelope and source-table allowlist.

Consumers receive messages, validate records, persist them, and acknowledge successfully handled input. Invalid input can be quarantined through a dead-letter queue. Idempotent persistence handles at-least-once delivery and retries; it does not change the queue's delivery guarantee.

The worker depends on [`common`](../common) for database, lifecycle, and observability helpers. Its entry point selects change-merge or event mode, with queue URLs and database access supplied through environment configuration.

The [public quickstart](../../../README.md) seeds synthetic data directly and does not need SQS or running workers. Unit tests use controlled queue adapters; database-backed tests need the disposable test database. See [data contracts](../../../docs/data-contracts.md) and [testing](../../../docs/testing.md).
