-- Detector runs and anomaly output.
-- Recorded run identifiers and parameters support comparisons over the same window.
-- Independent-source counts expose corroboration without establishing causation.

CREATE TABLE detect.run (
  run_id      bigserial PRIMARY KEY,
  sim_run_id  bigint REFERENCES sim.run ON DELETE SET NULL,
  detector    text  NOT NULL,
  params      jsonb NOT NULL DEFAULT '{}',
  started_at  timestamptz,
  finished_at timestamptz
);

COMMENT ON COLUMN detect.run.params IS
  'Recorded run parameters needed for interpretable comparisons.';

CREATE TABLE detect.anomaly (
  run_id    bigint      NOT NULL REFERENCES detect.run ON DELETE CASCADE,
  bucket_ts timestamptz NOT NULL,
  source    text        NOT NULL,
  entity    text        NOT NULL,
  metric    text        NOT NULL,
  z         double precision,
  score     double precision,
  n_sources smallint,
  PRIMARY KEY (run_id, bucket_ts, source, entity, metric)
);

COMMENT ON COLUMN detect.anomaly.n_sources IS
  'Number of independent sources corroborating this bucket deviation.';

CREATE INDEX anomaly_janela ON detect.anomaly (run_id, bucket_ts);
