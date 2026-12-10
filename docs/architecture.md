# Architecture

The supported public path is a local PostgreSQL database, a Flask API, and a Next.js dashboard. Synthetic input enters through [`seed_demo.py`](../apps/fullstack/tools/seed_demo.py). The full implementation also retains asynchronous ingestion and deployment adapters for reference.

![Telemetry Platform architecture](images/architecture.svg)

## Data flow

```mermaid
flowchart TD
    subgraph Local["Supported local demo"]
        Seed["Synthetic changes and events"] --> B["bronze · captured input"]
        B --> BS["Bronze-to-silver ETL"]
        BS --> S["silver · normalized signals and sessions"]
        S --> SG["Silver-to-gold ETL"]
        SG --> G["gold · feature buckets and context"]
        G --> CP["Processing checkpoint"]
        CP --> A["Analysis claim and input capture"]
        A --> D["Anomalies and source quality"]
        D --> H["Grouped hypotheses and evidence"]
        G --> API["Query API"]
        H --> API
        API --> Web["Dashboard"]
    end
    Queue["Reference path · SQS workers"] -.-> B
    Replay["Reference path · simulator"] -.-> Queue
    Model["Optional model refinement"] -.-> API
```

## Responsibilities

- **Bronze** preserves application events, source records, and change history. Known source tables have explicit schemas; flexible payload fields allow evolution within the contract.
- **Silver** normalizes operational measurements and session events into queryable facts.
- **Gold** stores aggregates and investigation context. Database views use `sim.now()` to constrain visibility to the virtual present.
- **Processing** advances ETL watermarks and analysis checkpoints. Analysis workers use claims, leases, heartbeats, and fencing tokens to control concurrent work. Captured input versions and catalog manifests support traceability.
- **Hypothesis generation** groups findings, evaluates rule families, records evidence and contradictions, assigns scores, and maintains revisions. Feedback is stored separately from the generated reasoning.
- **The API** assembles event, series, signal, timeline, and hypothesis responses. Repository adapters isolate SQL access from application use cases. Optional model refinement is a separate adapter.
- **The dashboard** provides current signals, exploration, comparison, time cuts, timelines, and hypotheses. Portuguese route and domain names are retained.

## Time and reproducibility

Wall-clock time and investigation time serve different purposes. The database's virtual clock supports controlled replay and consistent screen windows. ETL watermarks track processed input; gold checkpoints define analysis boundaries. A delayed source is therefore different from an operational anomaly and has its own quality evidence.

The public seed fixes investigation time and supplies generated input. It demonstrates the local flow without recreating historical production observations. Restarting a UI does not advance or rewind the database's virtual clock.

## Tradeoffs

SQL transformations can update state transactionally near the data, but changes must preserve migration compatibility and database performance. Shared PostgreSQL storage simplifies local operation while creating a shared capacity boundary for ingestion, analysis, and API queries.

The deterministic engine makes rule evaluation inspectable and testable. Its thresholds, catalogs, entity relations, and input quality still constrain what it can conclude. Hypotheses are investigative suggestions, including contradictory or insufficient evidence, rather than verified root causes.

The frontend supports static export and uses the API as its source of truth. API location and source-mode settings are frontend build configuration, so a static deployment needs a rebuild when those values change.

## Reference deployment paths

[`infra`](../apps/fullstack/infra) contains AWS resource templates; [`k8s`](../apps/fullstack/k8s) contains base resources and overlays. [`observability`](../apps/fullstack/observability) contains monitoring configuration. These files are retained to explain the implementation's deployment boundaries. They have not been validated as a deployable public environment and are not invoked by the local Makefile.
