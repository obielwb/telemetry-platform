# Application services

This directory retains the original service boundaries of the telemetry platform. The supported public workflow runs locally with synthetic data; start with the [repository README](../../README.md).

The root Makefile forwards to this directory. Use `make help` at either level for commands. Python components use individual `pyproject.toml` files and uv environments; the frontend uses npm.

See [architecture](../../docs/architecture.md) for the data flow, [development](../../docs/development.md) for configuration, and [testing](../../docs/testing.md) for validation scope. Cloud resources and cluster manifests are retained as reference templates.
