# Kubernetes reference manifests

Contains base backend/frontend resources, migration jobs, and environment overlays. The manifests describe deployment, service, ingress, availability, and autoscaling boundaries.

These resources are reference templates and are not deployed by the public local workflow. Cluster controllers, image registries and tags, secrets, database access, ingress settings, and resource budgets require independent configuration and validation.

Migration jobs alter the target database. Review the target connection and image content before adapting them. Do not place live credentials in tracked manifests.

Start with the [local synthetic quickstart](../../../README.md). See [architecture](../../../docs/architecture.md) and [security](../../../docs/security.md).
