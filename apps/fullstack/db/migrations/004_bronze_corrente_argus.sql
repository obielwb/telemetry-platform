-- Reduced source contracts for this public demo; upstream-only metadata is omitted.
-- These generic ingestion interfaces are maintained by this implementation.
-- Unknown payload fields are retained in _extra by the merge function.
-- Only canonical time series are partitioned; DEFAULT accepts any demo date.

CREATE TABLE bronze.signal_point (
  ts bigint,
  source text,
  entity text,
  metric text,
  value double precision,
  tags text,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (ts, source, entity, metric)
) PARTITION BY RANGE (ts);
CREATE TABLE bronze.signal_point_default PARTITION OF bronze.signal_point DEFAULT;

CREATE TABLE bronze.signal_bucket (
  bts bigint,
  source text,
  entity text,
  metric text,
  value double precision,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (bts, source, entity, metric)
) PARTITION BY RANGE (bts);
CREATE TABLE bronze.signal_bucket_default PARTITION OF bronze.signal_bucket DEFAULT;

CREATE TABLE bronze.rpaas_bucket (
  bucket_ts_ms bigint,
  region text,
  vhost text,
  requests_total integer,
  requests_4xx integer,
  requests_5xx integer,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (bucket_ts_ms, region, vhost)
);

CREATE TABLE bronze.tsuru_event (
  start_time_ms bigint,
  uniqueid text,
  target_type text,
  target_value text,
  kind text,
  owner_type text,
  owner text,
  end_time_ms bigint,
  duration_ms bigint,
  error text,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (start_time_ms, uniqueid)
);

CREATE TABLE bronze.player_hourly (
  hour_ts bigint,
  player text,
  sessions bigint,
  errors bigint,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (hour_ts, player)
);

CREATE TABLE bronze.device_hourly (
  hour_ts bigint,
  device text,
  sessions bigint,
  errors bigint,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (hour_ts, device)
);

CREATE TABLE bronze.geo_hourly (
  hour_ts bigint,
  state_province text,
  isp text,
  sessions bigint,
  errors bigint,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (hour_ts, state_province, isp)
);

CREATE TABLE bronze.live_qoe_hourly (
  hour_ts bigint,
  sinal text,
  sessions bigint,
  errors bigint,
  startup_errors bigint,
  latency_ms_avg double precision,
  bufferratio_avg double precision,
  jointime_s_avg double precision,
  dropped_frames_avg double precision,
  stalls_avg double precision,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (hour_ts, sinal)
);

CREATE TABLE bronze.player_live_hourly (
  hour_ts bigint,
  player text,
  sessions bigint,
  errors bigint,
  startup_errors bigint,
  jointime_s_avg double precision,
  bufferratio_avg double precision,
  latency_ms_avg double precision,
  dropped_frames_avg double precision,
  stalls_avg double precision,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (hour_ts, player)
);

CREATE TABLE bronze.live_active_15min (
  bucket_ts bigint,
  sinal text,
  active_sessions bigint,
  active_with_error bigint,
  joins_in_bucket bigint,
  latency_ms_p95 double precision,
  bufferratio_avg double precision,
  jointime_s_avg double precision,
  dropped_frames_avg double precision,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (bucket_ts, sinal)
);

CREATE TABLE bronze.live_error_attr_hourly (
  hour_ts bigint,
  sinal text,
  cdn text,
  tier text,
  http_code text,
  error_name text,
  errors bigint,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (hour_ts, sinal, cdn, tier, http_code, error_name)
);

CREATE TABLE bronze.error_cat_hourly (
  hour_ts bigint,
  kind text,
  category text,
  errors bigint,
  top_names text,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (hour_ts, kind, category)
);

CREATE TABLE bronze.live_event (
  tid integer,
  start_ts bigint,
  end_ts bigint,
  event_key text,
  event_date text,
  slug text,
  channel text,
  competition text,
  sport text,
  team_home text,
  team_away text,
  first_seen_ts bigint,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (tid, start_ts)
);

CREATE TABLE bronze.incidents (
  opened_at bigint,
  sys_id text,
  number text,
  resolved_at bigint,
  closed_at bigint,
  priority text,
  external_impact text,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (opened_at, sys_id)
);

CREATE TABLE bronze.incident_label (
  id text,
  ts_start bigint,
  ts_end bigint,
  severity text,
  provenance text,
  verdict text,
  _extra jsonb NOT NULL DEFAULT '{}'
    CHECK (jsonb_typeof(_extra) = 'object'),
  _lsn bigint NOT NULL,
  _op char(1) NOT NULL CHECK (_op IN ('i', 'u', 'd', 'r')),
  _captured_at timestamptz NOT NULL,
  PRIMARY KEY (id)
);
