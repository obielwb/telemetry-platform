-- Materialize platform changes from the Tsuru source contract.
-- Keep event kind as source-provided text rather than an assumed closed list.
-- The rebuild stage is independent of other Gold products. Reader access follows
-- the view-grant model. Migration 024 subsequently aligns replay availability.

CREATE TABLE gold.deploy_event (
  event_id     text        PRIMARY KEY,
  kind         text,
  target_type  text,
  target_value text,
  owner        text,
  started_at   timestamptz NOT NULL,
  ended_at     timestamptz,
  duration_ms  bigint,
  error        text,
  available_at timestamptz NOT NULL
);

COMMENT ON TABLE gold.deploy_event IS
  'Platform changes from bronze.tsuru_event; other change sources require separate adapters.';
COMMENT ON COLUMN gold.deploy_event.kind IS
  'Source-provided Tsuru event kind without an assumed closed value list.';
COMMENT ON COLUMN gold.deploy_event.available_at IS
  'Capture time used by this initial adapter; migration 024 replaces it with event-time availability.';

CREATE INDEX deploy_event_janela ON gold.deploy_event (started_at);
CREATE INDEX deploy_event_disponivel ON gold.deploy_event (available_at);

CREATE FUNCTION gold.build_deploy_event() RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE n bigint;
BEGIN
  INSERT INTO gold.deploy_event (
    event_id, kind, target_type, target_value, owner,
    started_at, ended_at, duration_ms, error, available_at)
  SELECT e.uniqueid, e.kind, e.target_type, e.target_value, e.owner,
         silver.ts_from_ms(e.start_time_ms),
         silver.ts_from_ms(e.end_time_ms),
         e.duration_ms, e.error, e._captured_at
    FROM bronze.tsuru_event e
   WHERE e.start_time_ms IS NOT NULL AND e.uniqueid IS NOT NULL
  ON CONFLICT (event_id) DO UPDATE
     SET ended_at = EXCLUDED.ended_at, duration_ms = EXCLUDED.duration_ms,
         error = EXCLUDED.error, available_at = EXCLUDED.available_at;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END
$$;

COMMENT ON FUNCTION gold.build_deploy_event() IS
  'Full deployment-event rebuild used by gold.rebuild_tudo(); no incremental variant is defined here.';

CREATE OR REPLACE FUNCTION gold.rebuild_tudo()
RETURNS TABLE (etapa text, linhas bigint)
LANGUAGE plpgsql AS $$
BEGIN
  etapa := 'silver.signal_point';    linhas := silver.build_signal_point();    RETURN NEXT;
  etapa := 'silver.signal_bucket';   linhas := silver.build_signal_bucket();   RETURN NEXT;
  etapa := 'silver.session_event';   linhas := silver.build_session_event();   RETURN NEXT;
  etapa := 'gold.live_event_window'; linhas := gold.build_live_event_window(); RETURN NEXT;
  etapa := 'gold.incident_window';   linhas := gold.build_incident_window();   RETURN NEXT;
  etapa := 'gold.feature_bucket';    linhas := gold.build_feature_bucket();    RETURN NEXT;
  etapa := 'gold.source_series';     linhas := gold.refresh_source_series();   RETURN NEXT;
  etapa := 'gold.deploy_event';      linhas := gold.build_deploy_event();      RETURN NEXT;
END
$$;

SELECT gold.build_deploy_event();

CREATE VIEW gold.v_deploy_event AS
  SELECT event_id, kind, target_type, target_value, owner,
         started_at, ended_at, duration_ms, error
    FROM gold.deploy_event
   WHERE available_at <= sim.now();

GRANT SELECT ON gold.v_deploy_event TO argus_reader;
