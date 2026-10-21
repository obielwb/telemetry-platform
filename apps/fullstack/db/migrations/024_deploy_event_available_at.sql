-- Derive deployment availability from event time plus modeled source latency.
-- Bulk capture wall time can differ from replay time and is unsuitable as a replay
-- visibility boundary. Unknown latency falls back to zero. Refresh existing rows
-- through the idempotent build function.

CREATE OR REPLACE FUNCTION gold.build_deploy_event() RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE n bigint;
BEGIN
  INSERT INTO gold.deploy_event (
    event_id, kind, target_type, target_value, owner,
    started_at, ended_at, duration_ms, error, available_at)
  SELECT e.uniqueid, e.kind, e.target_type, e.target_value, e.owner,
         silver.ts_from_ms(e.start_time_ms),
         silver.ts_from_ms(e.end_time_ms),
         e.duration_ms, e.error,
         silver.ts_from_ms(e.start_time_ms) + silver.latency_of('tsuru')
    FROM bronze.tsuru_event e
   WHERE e.start_time_ms IS NOT NULL AND e.uniqueid IS NOT NULL
  ON CONFLICT (event_id) DO UPDATE
     SET ended_at = EXCLUDED.ended_at, duration_ms = EXCLUDED.duration_ms,
         error = EXCLUDED.error, available_at = EXCLUDED.available_at;
  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END
$$;

COMMENT ON COLUMN gold.deploy_event.available_at IS
  'Event time plus modeled source latency defining replay visibility.';

SELECT gold.build_deploy_event();
