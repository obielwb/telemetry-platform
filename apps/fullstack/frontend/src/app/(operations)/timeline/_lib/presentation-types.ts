/** Presentation contracts for data returned by the API. */

/** Source lane positioned within the displayed time window. */
export type TimelineRow = {
  label: string;
  source: string;
  event: string;
  detail: string;
  kind: "deploy" | "critical" | "neutral" | "empty";
  start: number;
  width: number;
};

/** Timestamped entry in the reconstructed chronology. */
export type ChronologyEntry = {
  hour: string;
  source: string;
  description: string;
  accent?: boolean;
};
