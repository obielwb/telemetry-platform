# Authorizer reference

AWS Lambda Bearer-token authorizer implementation for separate read and ingestion audiences. Configuration and token material are obtained through its cloud adapter rather than embedded in the frontend.

This component is not required by the [local demo](../../../README.md), where the backend disables authentication on a loopback listener. Its unit tests exercise header handling, audience checks, secret lookup, and rotation behavior with controlled service responses.

The packaging script and Terraform integration are retained reference material. They do not establish a deployed or verified public authorization service. See [security](../../../docs/security.md) before adapting them.
