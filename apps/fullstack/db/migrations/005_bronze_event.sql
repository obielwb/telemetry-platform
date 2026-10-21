-- Session events use a typed envelope and flexible payload.
-- Unknown families remain ingestible through the generic event model. Monthly
-- partitions and dimension indexes support time-window exploration.

CREATE TABLE bronze.event (
  event_id            text        NOT NULL,
  ts                  timestamptz NOT NULL,
  event_name          text        NOT NULL,
  session_id          text        NOT NULL,
  device_id           text,
  user_id             text,
  app_bucket          text,
  app_env             text,
  app_target          text,
  app_version         text,
  device_manufacturer text,
  device_model        text,
  device_model_year   integer,
  device_os           text,
  device_os_version   text,
  route_path          text,
  route_params        jsonb,
  duration            double precision,
  payload             jsonb       NOT NULL DEFAULT '{}',
  _lsn                bigint      NOT NULL,
  _captured_at        timestamptz NOT NULL,
  PRIMARY KEY (ts, event_id)
) PARTITION BY RANGE (ts);

COMMENT ON TABLE bronze.event IS
  'Session event stream with a typed envelope and JSON payload.';
COMMENT ON COLUMN bronze.event.event_name IS
  'Event family, including request, screen_view, session, video_view, vitals, error, and generic families.';
COMMENT ON COLUMN bronze.event.payload IS
  'Event-specific request, media, error, capability, and enrichment fields.';

DO $$
DECLARE
  mes date := date '2026-05-01';
BEGIN
  WHILE mes < date '2027-01-01' LOOP
    EXECUTE format(
      'CREATE TABLE bronze.event_p%s PARTITION OF bronze.event '
      'FOR VALUES FROM (%L) TO (%L)',
      to_char(mes, 'YYYYMM'), mes, mes + interval '1 month'
    );
    mes := mes + interval '1 month';
  END LOOP;
END
$$;

CREATE TABLE bronze.event_default PARTITION OF bronze.event DEFAULT;

CREATE INDEX event_name_ts   ON bronze.event (event_name, ts DESC);
CREATE INDEX event_session   ON bronze.event (session_id, ts);
CREATE INDEX event_device    ON bronze.event (device_model, ts DESC)
  WHERE device_model IS NOT NULL;
