# Tools

Support utilities for migrations, synthetic demonstration data, replay, and hypothesis batches.

The supported public workflow uses:

- `migrate.py`: applies pending database migrations and reports migration status.
- `seed_demo.py`: generates synthetic signal changes and application events, runs local ETL, and fixes the virtual demo clock.

Run `make migrate` and `make seed` from the [repository root](../../../README.md). The tools obtain database connections from `DATABASE_URL`; use the dedicated local demo database.

Other utilities are retained implementation aids. Inspect their arguments and dependencies before use; they may assume an ingestion endpoint or a prepared database. Historical external inputs are not included. See [development](../../../docs/development.md) and [data contracts](../../../docs/data-contracts.md).
