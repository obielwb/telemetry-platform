# Processing

Coordinates bronze-to-silver and silver-to-gold ETL, then analyzes captured checkpoints to produce source-quality findings, anomalies, groups, and hypotheses.

SQL migrations implement database transformations and persistent coordination. Python handles ETL scheduling, claim leases and heartbeats, input capture, rule evaluation, scoring, and publication. Catalogs in `src/argus_processing/catalogs` define sources, metrics, entity relationships, and rule behavior.

Analysis uses checkpoints and fencing tokens to guard ownership. Hypotheses retain evidence, contradictions, revision lineage, and scores. These are investigative suggestions under configured rules, rather than proof of causation.

The [local demo](../../../README.md) uses the seed tool to exercise ETL on generated inputs. The continuously running module is an additional processing entry point. Database-backed tests cover migrations, ETL, coordination, visibility, and revisions; unit tests cover analysis logic. See [architecture](../../../docs/architecture.md) and [testing](../../../docs/testing.md).

## Synthetic parity fixtures

`benchmarks` contains a Python/Go comparison harness for the isolated analysis calculation. Its fixtures are generated from hand-built test scenarios using neutral synthetic topology. They are not captured operational observations or published performance results.

From this directory, check that the fixture files match their generator:

```sh
uv run --frozen python -m benchmarks.gerar_fixtures --check
```

Omit `--check` to regenerate fixtures, then review the diff. With Go installed, compare the Python and Go implementations:

```sh
uv run --frozen python -m benchmarks.verificar_paridade --go go
```

Functional parity for these scenarios does not establish equivalent production behavior or a capacity advantage. Measurement helpers are outside the local quickstart, and cloud measurement is not part of the public validation path.
