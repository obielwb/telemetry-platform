# Experimental investigation pilot

Model-driven investigation experiment with tool contracts, bounded calls and execution budgets, output validation, and structured investigation traces. It is separate from the deterministic analysis engine in [`processing`](../processing).

The public fixtures under `fixtures/sinteticos` are hand-built examples of synthetic degradation and insufficient evidence. Unit tests use controlled model responses and do not require a running external model. Run them through `make test` from the [repository root](../../../README.md), or from this directory:

```sh
uv run --frozen python -m pytest
```

The pilot is not required for the synthetic dashboard demo. Its CLI retains adapters for explicitly configured model and database access; these are experimental development interfaces. Historical captured cases and model transcripts are not included.

The deterministic engine remains the platform's core hypothesis-generation path. Pilot output is unverified model-generated reasoning and must be assessed against its recorded evidence and validation results. No model-quality or performance result is claimed for the public fixtures. See [security](../../../docs/security.md) before configuring a remote model.
