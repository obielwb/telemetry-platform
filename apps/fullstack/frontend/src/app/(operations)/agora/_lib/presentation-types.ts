/** Presentation contracts for data returned by the API. */

/** Visual severity assigned to an API signal. */
export type SignalSeverity = "critical" | "warning" | "stable";

/** Formatted deviation values and navigation for one signal. */
export type SignalDeviation = {
  baseline: string;
  current: string;
  delta: string;
  id: string;
  threshold: string;
  detectedAt: string;
  lastObservedAt: string;
  interpretation: string;
  relatedPaths: { timeline: string; cut: string; hypotheses?: string };
  metric: string;
  scope: string;
  sessions: string;
  severity: SignalSeverity;
  source: string;
  title: string;
  trend: number[];
  zScore?: string;
};

/** Summary of an active degradation returned by the API. */
export type OpenDegradation = {
  description: string;
  id: string;
  openedAt: string;
  scope: string;
  severity: "alto" | "atenção";
  source: string;
  title: string;
};
