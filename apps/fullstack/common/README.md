# Common Python helpers

Shared package for pipeline services. It provides PostgreSQL access, virtual-clock helpers, process lifecycle and graceful shutdown, heartbeat files, structured logging, and metrics support.

The worker, processing, simulator, and loader packages depend on this directory. Their Docker builds use the parent `apps/fullstack` directory as context so the shared package is available.

The backend has its own repository and observability adapters. See the [architecture](../../../docs/architecture.md) for service boundaries and the [development guide](../../../docs/development.md) for local setup.
