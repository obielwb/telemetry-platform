-- Normalize timestamps, payload types, and modeled source availability.
-- Epoch values are milliseconds. Tolerant JSON conversion returns NULL for
-- unparseable tags rather than aborting ETL. Unknown sources use zero latency.
-- Series indexes support time-range reads; nullable session dimensions allow enrichment.

CREATE FUNCTION silver.ts_from_ms(ms bigint) RETURNS timestamptz
LANGUAGE sql IMMUTABLE PARALLEL SAFE AS $$
  SELECT to_timestamp(ms / 1000.0);
$$;

COMMENT ON FUNCTION silver.ts_from_ms(bigint) IS
  'Convert epoch milliseconds to a timestamp by dividing by 1000.';

CREATE FUNCTION silver.jsonb_or_null(raw text) RETURNS jsonb
LANGUAGE plpgsql IMMUTABLE PARALLEL SAFE AS $$
BEGIN
  IF raw IS NULL OR btrim(raw) = '' THEN
    RETURN NULL;
  END IF;
  RETURN raw::jsonb;
EXCEPTION WHEN others THEN
  RETURN NULL;
END
$$;

CREATE FUNCTION silver.ts_from_iso(raw text) RETURNS timestamptz
LANGUAGE plpgsql IMMUTABLE PARALLEL SAFE AS $$
BEGIN
  IF raw IS NULL OR btrim(raw) = '' THEN
    RETURN NULL;
  END IF;
  RETURN raw::timestamptz;
EXCEPTION WHEN others THEN
  RETURN NULL;
END
$$;

CREATE TABLE silver.source_latency (
  source    text     PRIMARY KEY,
  latency   interval NOT NULL,
  rationale text
);

COMMENT ON TABLE silver.source_latency IS
  'Modeled delay added to event time to derive available_at.';

INSERT INTO silver.source_latency (source, latency, rationale) VALUES
  ('youbora',             interval '28 hours',
   'latencia estrutural do batch BigQuery da NPAW'),
  ('youbora_player_live', interval '28 hours',
   'latencia estrutural do batch BigQuery da NPAW'),
  ('npaw',                interval '28 hours',
   'latencia estrutural do batch BigQuery da NPAW'),
  ('newrelic',            interval '1 hour',
   'granularidade mista: 5 min na janela recente, 1 h no historico. Assume o '
   'pior caso, porque prometer o melhor faria o detector "acertar" com dado '
   'que ele nao teria'),
  ('prometheus',          interval '1 minute',
   'quase real-time: e a fonte que sustenta a tela marcada ao vivo'),
  ('rpaas',               interval '15 minutes',
   'bucket de 15 min fechado na origem'),
  ('cloudarmor',          interval '5 minutes', NULL),
  ('apollo',              interval '5 minutes', NULL),
  ('tsuru',               interval '1 minute',  NULL);

CREATE FUNCTION silver.latency_of(p_source text) RETURNS interval
LANGUAGE sql STABLE PARALLEL SAFE AS $$
  SELECT COALESCE(
    (SELECT latency FROM silver.source_latency WHERE source = p_source),
    interval '0'
  );
$$;

CREATE TABLE silver.signal_point (
  ts           timestamptz NOT NULL,
  source       text        NOT NULL,
  entity       text        NOT NULL,
  metric       text        NOT NULL,
  value        double precision,
  tags         jsonb,
  available_at timestamptz NOT NULL,
  _lsn         bigint      NOT NULL,
  PRIMARY KEY (ts, source, entity, metric)
) PARTITION BY RANGE (ts);

COMMENT ON COLUMN silver.signal_point.available_at IS
  'Event time plus modeled latency; prevents access before availability in replay.';

CREATE TABLE silver.signal_bucket (
  bucket_ts    timestamptz NOT NULL,
  source       text        NOT NULL,
  entity       text        NOT NULL,
  metric       text        NOT NULL,
  value        double precision,
  available_at timestamptz NOT NULL,
  _lsn         bigint      NOT NULL,
  PRIMARY KEY (bucket_ts, source, entity, metric)
) PARTITION BY RANGE (bucket_ts);

DO $$
DECLARE
  tabela text;
  dia    date;
BEGIN
  FOREACH tabela IN ARRAY ARRAY['signal_point', 'signal_bucket'] LOOP
    dia := date '2026-07-01';
    WHILE dia < date '2026-09-01' LOOP
      EXECUTE format(
        'CREATE TABLE silver.%I PARTITION OF silver.%I FOR VALUES FROM (%L) TO (%L)',
        tabela || '_p' || to_char(dia, 'YYYYMMDD'), tabela, dia, dia + 1
      );
      dia := dia + 1;
    END LOOP;
    EXECUTE format(
      'CREATE TABLE silver.%I PARTITION OF silver.%I DEFAULT', tabela || '_default', tabela
    );
  END LOOP;
END
$$;

CREATE INDEX signal_point_serie ON silver.signal_point (source, entity, metric, ts);
CREATE INDEX signal_point_disponivel ON silver.signal_point (available_at);

CREATE TABLE silver.session_event (
  ts           timestamptz NOT NULL,
  event_id     text        NOT NULL,
  event_name   text        NOT NULL,
  session_id   text        NOT NULL,
  device_id    text,
  user_id      text,
  app_bucket   text,
  app_env      text,
  app_target   text,
  app_version  text,
  device_manufacturer text,
  device_model text,
  device_os    text,
  route_path   text,
  duration     double precision,

  uf           text,
  isp          text,
  payload      jsonb       NOT NULL DEFAULT '{}',
  available_at timestamptz NOT NULL,
  _lsn         bigint      NOT NULL,
  PRIMARY KEY (ts, event_id)
) PARTITION BY RANGE (ts);

DO $$
DECLARE
  mes date := date '2026-05-01';
BEGIN
  WHILE mes < date '2027-01-01' LOOP
    EXECUTE format(
      'CREATE TABLE silver.session_event_p%s PARTITION OF silver.session_event '
      'FOR VALUES FROM (%L) TO (%L)',
      to_char(mes, 'YYYYMM'), mes, mes + interval '1 month'
    );
    mes := mes + interval '1 month';
  END LOOP;
END
$$;

CREATE TABLE silver.session_event_default PARTITION OF silver.session_event DEFAULT;

CREATE INDEX session_event_nome ON silver.session_event (event_name, ts DESC);
CREATE INDEX session_event_disponivel ON silver.session_event (available_at);
