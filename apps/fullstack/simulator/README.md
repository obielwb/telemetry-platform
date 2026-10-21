# Simulator

Replays supported source records against a virtual clock and emits change envelopes. Fault configuration can alter replay behavior to exercise delayed or degraded inputs.

The simulator uses PostgreSQL state and an explicitly configured changes endpoint. `CHANGES_URL` and an optional `CHANGES_TOKEN` configure emission. Its clock, emitter, and fault handling have unit tests.

This is a retained ingestion reference component. The [public quickstart](../../../README.md) generates data directly with `make seed` and does not start a replay service or require private source records. See [architecture](../../../docs/architecture.md).
