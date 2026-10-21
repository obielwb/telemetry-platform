/**
 * Independently authored synthetic examples for the explicit mock adapter.
 * Scores and evidence are illustrative; no incident, rollout, or cause is factual.
 * Factor weights sum to one and contributions sum to each displayed score.
 */
import type { HypothesesReport } from "../_lib/types";

export const hypothesesScenario: HypothesesReport = {
  window: { from: "2030-01-15T10:00:00Z", to: "2030-01-15T10:30:00Z", label: "Synthetic demo window" },
  generated: 2,
  discarded: 1,
  scope: [
    { id: "demo-device", label: "device", value: "DemoTV A" },
    { id: "demo-region", label: "region", value: "Demo North" },
  ],
  summary: { hypotheses: 2, families: 2, sources: 3 },
  hypotheses: [
    {
      id: "demo-hypothesis-alpha",
      category: "Synthetic edge example",
      title: "Demo: investigate a simulated edge deviation",
      summary: "An illustrative signal for testing evidence presentation, with no asserted root cause.",
      score: 60,
      confidence: "média",
      timelineAnchor: "2030-01-15T10:10:00Z",
      segment: "device=DemoTV A,region=Demo North",
      kind: "synthetic",
      coverage: 1,
      reviewStatus: "não revisada",
      factors: [
        {
          id: "demo-shape",
          label: "Illustrative signal shape",
          weight: 0.5,
          contribution: 35,
          value: 0.7,
          applicability: "available",
          rationale: "A constructed signal pattern exercises the higher-support factor state.",
        },
        {
          id: "demo-control",
          label: "Illustrative comparison group",
          weight: 0.5,
          contribution: 25,
          value: 0.5,
          applicability: "available",
          rationale: "A separate fictional group demonstrates partial support without establishing causation.",
        },
      ],
      evidence: [
        { source: "demo-edge", detail: "Synthetic edge observation demo-evidence-alpha.", polarity: "a favor" },
        { source: "demo-control", detail: "Synthetic control observation demo-evidence-beta.", polarity: "contra" },
      ],
    },
    {
      id: "demo-hypothesis-beta",
      category: "Synthetic device example",
      title: "Demo: compare a simulated device group",
      summary: "A second independent example exercises lower-support presentation.",
      score: 30,
      confidence: "baixa",
      timelineAnchor: "2030-01-15T10:20:00Z",
      segment: "device=DemoTV B,region=Demo South",
      kind: "synthetic",
      coverage: 0.5,
      reviewStatus: "não revisada",
      factors: [
        {
          id: "demo-device-shape",
          label: "Illustrative device signal",
          weight: 0.5,
          contribution: 20,
          value: 0.4,
          applicability: "available",
          rationale: "A fictional device signal demonstrates limited support.",
        },
        {
          id: "demo-device-control",
          label: "Illustrative control signal",
          weight: 0.5,
          contribution: 10,
          value: 0.2,
          applicability: "available",
          rationale: "The constructed control provides little support for this example.",
        },
      ],
      evidence: [
        { source: "demo-device", detail: "Synthetic device observation demo-evidence-gamma.", polarity: "a favor" },
        { source: "demo-control", detail: "No real-world cause is inferred from this fixture.", polarity: "ausente" },
      ],
    },
  ],
  discardedHypotheses: [
    {
      id: "demo-discarded-alpha",
      score: 5,
      title: "Demo: unsupported alternative",
      reason: "This constructed example has no supporting demo evidence.",
    },
  ],
};
