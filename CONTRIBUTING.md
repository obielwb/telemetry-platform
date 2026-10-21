# Contributing

This public edition comes from a collaborative team project. Preserve existing contributor attribution, describe your own changes accurately, and avoid implying sole authorship of the platform.

Use the [local synthetic setup](README.md) to reproduce a change. Keep the service layout under `apps/fullstack`, add a new numbered migration for database changes, and update the English documentation when commands or contracts change. The existing Portuguese UI and domain identifiers are intentional.

Run the checks relevant to your change, followed by `make privacy-check`. The full local command is `make check`; report skipped database or browser checks explicitly. Database tests require the separate disposable test database.

Include the problem, resulting behavior, validation performed, and any remaining limitation in a proposed change. Use generated inputs in examples and tests. Do not add private datasets, credentials, state files, captured model transcripts, or environment-specific deployment identifiers.

The repository includes cloud reference templates. Changes to them need explicit environment-specific review and validation; a local application check does not verify a deployment. These contribution notes do not grant a software license or change contributor rights.
