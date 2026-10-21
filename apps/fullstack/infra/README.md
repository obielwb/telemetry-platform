# Infrastructure reference templates

Terraform files describe AWS infrastructure boundaries for storage, queues, compute, networking, API access, observability, and static frontend hosting.

These are reference templates. The public release does not include deployment state, working credentials, or a verified cloud environment. Resource settings, modules, permissions, image references, and environment assumptions require independent review before deployment. The public Makefile has no deployment recipes.

Example files are starting points for configuration, not evidence that a deployment is complete. Do not commit populated variable files, credentials, or Terraform state.

Use the [local synthetic quickstart](../../../README.md) to run the application. See [architecture](../../../docs/architecture.md) and [security](../../../docs/security.md) for boundaries.
