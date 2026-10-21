# Security and public-data boundaries

The public quickstart is a local demonstration with synthetic data. Its PostgreSQL, API, and frontend bind to `127.0.0.1`; backend authentication is disabled. Keep these defaults on a trusted local machine.

The access screen's 64-zero demo token is a format placeholder. It is not a credential and does not protect the local API. A production deployment needs an independently reviewed authentication, authorization, network, and secret-management configuration.

## Data handling

- Use generated inputs for demos, screenshots, fixtures, and bug reports. The seed does not require historical exports.
- Keep `.env` files, credentials, private keys, database dumps, Terraform state, logs, and generated outputs out of version control.
- Treat `NEXT_PUBLIC_*` values as public because the frontend embeds them in browser code.
- Raw events can retain identifiers and payload data. Hashing `user_id` during API reads does not anonymize the database or arbitrary payload fields.
- Use a unique `USER_ID_HASH_SALT` for a deployment that requires pseudonymization; the development default is public and predictable.
- Review feedback text and optional model inputs before sharing them with an external service.

Run `make privacy-check` before sharing changes. Automated scanning supports review but cannot prove that every input, identifier, or generated artifact is safe to publish.

## Optional authentication and refinement

The backend supports Bearer-token enforcement using `AUTH_REQUIRED` and `DASHBOARD_TOKEN_SHA256`. The retained Lambda authorizer implements a separate cloud authorization adapter. Neither is exercised as a complete production security boundary by the local demo.

The dashboard stores an entered token in browser `sessionStorage` and sends it explicitly in request headers. Browser-side storage does not prevent access by compromised same-origin code.

Model refinement is optional. Leave `OLLAMA_URL` and SSH adapter configuration unset for the supported demo. Configuring a remote model can move investigation data outside the local process and requires review of the destination and data being sent.

## Database and deployment

The migration runner changes schema, and database tests truncate tables. Use `argus_public` only for the synthetic demo and `argus_public_test` only for disposable test data. Do not repoint these commands at a shared environment.

The schema includes reader-role and virtual-time views, but local development uses convenient database credentials. A deployment should provide separately scoped runtime roles and verify that its grants match the API's reads and feedback writes.

Terraform and Kubernetes templates require independent review of IAM, ingress, secrets, database exposure, image references, and operational assumptions. Their presence does not establish a hardened or verified deployment.
