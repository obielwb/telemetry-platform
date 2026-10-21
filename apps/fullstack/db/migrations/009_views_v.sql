-- Virtual-time views and explicit reader grants.
-- New base tables receive no implicit reader access. The clock table is an explicit
-- exception because the invoker-rights sim.now() function reads it inside views.
-- This avoids adding SECURITY DEFINER privileges solely for clock access.
-- Incident provenance remains visible for independent evaluation decisions.

CREATE VIEW sim.v_clock AS
  SELECT sim.now() AS sim_now,
         c.speed,
         c.updated_at
    FROM sim.clock c
   WHERE c.id = 1;

CREATE VIEW silver.v_signal_point AS
  SELECT ts, source, entity, metric, value, tags
    FROM silver.signal_point
   WHERE available_at <= sim.now();

CREATE VIEW silver.v_signal_bucket AS
  SELECT bucket_ts, source, entity, metric, value
    FROM silver.signal_bucket
   WHERE available_at <= sim.now();

CREATE VIEW silver.v_session_event AS
  SELECT ts, event_id, event_name, session_id, device_id, user_id,
         app_bucket, app_env, app_target, app_version,
         device_manufacturer, device_model, device_os,
         route_path, duration, uf, isp, payload
    FROM silver.session_event
   WHERE available_at <= sim.now();

CREATE VIEW gold.v_feature_bucket AS
  SELECT bucket_ts, source, entity, metric, value, hora_brt, dow, tem_jogo
    FROM gold.feature_bucket
   WHERE available_at <= sim.now();

CREATE VIEW gold.v_circadian_state AS
  SELECT series_key, hora_brt, mean, var, n, updated_at
    FROM gold.circadian_state
   WHERE updated_at <= sim.now();

CREATE VIEW gold.v_live_event_window AS
  SELECT event_key, tid, ts_start, ts_end, slug, channel, competition,
         sport, team_home, team_away, event_date, first_seen
    FROM gold.live_event_window
   WHERE ts_start <= sim.now();

CREATE VIEW gold.v_incident_window AS
  SELECT window_id, ts_start, ts_end, origem, ref_id, verdict, severity, provenance
    FROM gold.incident_window
   WHERE ts_start <= sim.now();

CREATE VIEW gold.v_detection_match AS
  SELECT m.window_id, m.run_id, m.detection_id, m.lead_time_s, m.matched,
         w.ts_start, w.ts_end, w.origem, w.provenance
    FROM gold.detection_match m
    JOIN gold.incident_window w USING (window_id)
   WHERE w.ts_start <= sim.now();

CREATE VIEW detect.v_anomaly AS
  SELECT run_id, bucket_ts, source, entity, metric, z, score, n_sources
    FROM detect.anomaly
   WHERE bucket_ts <= sim.now();

CREATE VIEW detect.v_run AS
  SELECT run_id, sim_run_id, detector, params, started_at, finished_at
    FROM detect.run;

GRANT USAGE ON SCHEMA sim, silver, gold, detect TO argus_reader;

GRANT SELECT ON sim.clock TO argus_reader;

GRANT SELECT ON
  sim.v_clock,
  silver.v_signal_point,
  silver.v_signal_bucket,
  silver.v_session_event,
  gold.v_feature_bucket,
  gold.v_circadian_state,
  gold.v_live_event_window,
  gold.v_incident_window,
  gold.v_detection_match,
  detect.v_anomaly,
  detect.v_run
TO argus_reader;
