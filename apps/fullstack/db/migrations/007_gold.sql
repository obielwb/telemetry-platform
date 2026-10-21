-- Feature buckets, causal baselines, and investigation context.
-- Feed identity and event identity remain separate for simultaneous broadcasts.
-- EXISTS avoids multiplying buckets through calendar joins. Source-key uniqueness
-- makes incident ETL idempotent. Keep label provenance visible so detector-derived
-- labels are not treated as independent ground truth.

CREATE TABLE gold.feature_bucket (
  bucket_ts    timestamptz NOT NULL,
  source       text        NOT NULL,
  entity       text        NOT NULL,
  metric       text        NOT NULL,
  value        double precision,
  hora_brt     smallint    NOT NULL CHECK (hora_brt BETWEEN 0 AND 23),
  dow          smallint    NOT NULL CHECK (dow BETWEEN 0 AND 6),
  tem_jogo     boolean     NOT NULL DEFAULT false,
  available_at timestamptz NOT NULL,
  PRIMARY KEY (bucket_ts, source, entity, metric)
) PARTITION BY RANGE (bucket_ts);

COMMENT ON TABLE gold.feature_bucket IS
  'Fifteen-minute feature bucket aligned with source signal buckets.';
COMMENT ON COLUMN gold.feature_bucket.hora_brt IS
  'Hour in America/Sao_Paulo used by the circadian baseline.';
COMMENT ON COLUMN gold.feature_bucket.tem_jogo IS
  'External event flag populated with EXISTS to avoid duplicate buckets for simultaneous feeds.';

DO $$
DECLARE
  dia date := date '2026-07-01';
BEGIN
  WHILE dia < date '2026-09-01' LOOP
    EXECUTE format(
      'CREATE TABLE gold.feature_bucket_p%s PARTITION OF gold.feature_bucket '
      'FOR VALUES FROM (%L) TO (%L)',
      to_char(dia, 'YYYYMMDD'), dia, dia + 1
    );
    dia := dia + 1;
  END LOOP;
END
$$;

CREATE TABLE gold.feature_bucket_default PARTITION OF gold.feature_bucket DEFAULT;

CREATE INDEX feature_bucket_serie ON gold.feature_bucket (source, entity, metric, bucket_ts);
CREATE INDEX feature_bucket_disponivel ON gold.feature_bucket (available_at);

CREATE TABLE gold.circadian_state (
  series_key text     NOT NULL,
  hora_brt   smallint NOT NULL CHECK (hora_brt BETWEEN 0 AND 23),
  mean       double precision,
  var        double precision,
  n          integer  NOT NULL DEFAULT 0,
  updated_at timestamptz NOT NULL,
  PRIMARY KEY (series_key, hora_brt)
);

COMMENT ON TABLE gold.circadian_state IS
  'Causal EWMA baseline updated only from already available buckets.';

CREATE TABLE gold.live_event_window (
  event_key   text        NOT NULL,
  tid         integer     NOT NULL,
  ts_start    timestamptz NOT NULL,
  ts_end      timestamptz NOT NULL,
  slug        text,
  channel     text,
  competition text,
  sport       text,
  team_home   text,
  team_away   text,
  event_date  date        NOT NULL,
  first_seen  timestamptz,
  PRIMARY KEY (tid, ts_start)
);

COMMENT ON TABLE gold.live_event_window IS
  'Calendar context preserving separate feed and event identities for simultaneous broadcasts.';
COMMENT ON COLUMN gold.live_event_window.event_key IS
  'Stable event identity used to group the same event across feeds.';
COMMENT ON COLUMN gold.live_event_window.event_date IS
  'Local programming date, which may differ from the UTC start date.';

CREATE INDEX live_event_window_janela ON gold.live_event_window (ts_start, ts_end);
CREATE INDEX live_event_window_chave  ON gold.live_event_window (event_key);

CREATE TABLE gold.incident_window (
  window_id  bigserial PRIMARY KEY,
  ts_start   timestamptz NOT NULL,
  ts_end     timestamptz NOT NULL,
  origem     text        NOT NULL
             CHECK (origem IN ('incidents', 'incident_label', 'detector')),
  ref_id     text,
  verdict    text,
  severity   text,
  provenance text,
  CHECK (ts_end >= ts_start),

  UNIQUE (origem, ref_id)
);

COMMENT ON COLUMN gold.incident_window.provenance IS
  'Label origin retained for evaluation. Detector-derived labels measure agreement, not independent accuracy.';

CREATE INDEX incident_window_janela ON gold.incident_window (ts_start, ts_end);

CREATE TABLE gold.detection_match (
  window_id    bigint  NOT NULL REFERENCES gold.incident_window ON DELETE CASCADE,
  run_id       bigint  NOT NULL,
  detection_id bigint  NOT NULL,
  lead_time_s  integer,
  matched      boolean NOT NULL,
  PRIMARY KEY (window_id, run_id, detection_id)
);

COMMENT ON COLUMN gold.detection_match.lead_time_s IS
  'Negative values indicate detection before the reference incident opened.';
