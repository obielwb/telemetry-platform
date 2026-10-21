# Database

Ordered PostgreSQL migrations define the bronze, silver, gold, simulation, ETL, and detection contracts. The database owns transformation functions, processing state, virtual-time views, checkpoints, findings, hypotheses, and feedback storage.

From the [repository root](../../../README.md), run `make db-up` and `make migrate` to prepare the dedicated local demo database. `make seed` then supplies generated input.

[`tools/migrate.py`](../tools/migrate.py) applies pending numbered SQL files in lexical order, with one transaction per migration. Applied versions and checksums live in `public.schema_migrations`. Add a new migration rather than editing an applied file.

The supported public path starts with a fresh `argus_public` database. Integration tests use the separate disposable `argus_public_test` database and may truncate tables. See [data contracts](../../../docs/data-contracts.md), [development](../../../docs/development.md), and [security](../../../docs/security.md).
