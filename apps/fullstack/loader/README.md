# Loader

Bulk-loading implementation for externally supplied tabular input. It loads supported source tables, constructs change-log records, and checks loaded counts against an input manifest.

The loader can change table contents and constraints during loading. It is outside the supported public demo workflow, and its historical input files are not distributed. Use `make seed` from the [repository root](../../../README.md) for synthetic data.

The Dockerfile uses the parent `apps/fullstack` directory as its build context because the package depends on [`common`](../common). See [data contracts](../../../docs/data-contracts.md) for public boundaries.
