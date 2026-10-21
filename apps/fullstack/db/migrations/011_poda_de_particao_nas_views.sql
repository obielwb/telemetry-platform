-- Partition pruning for virtual-time views.
-- Availability-only filters can scan future time partitions before rejecting rows.
-- Bounds on partition keys enable pruning. CHECK constraints enforce availability
-- no earlier than event time, making those bounds equivalent to the existing filter.
-- CREATE OR REPLACE preserves the reader grants.

ALTER TABLE silver.signal_point
  ADD CONSTRAINT signal_point_disponivel_depois
  CHECK (available_at >= ts);

ALTER TABLE silver.signal_bucket
  ADD CONSTRAINT signal_bucket_disponivel_depois
  CHECK (available_at >= bucket_ts);

ALTER TABLE silver.session_event
  ADD CONSTRAINT session_event_disponivel_depois
  CHECK (available_at >= ts);

ALTER TABLE gold.feature_bucket
  ADD CONSTRAINT feature_bucket_disponivel_depois
  CHECK (available_at >= bucket_ts);

CREATE OR REPLACE VIEW silver.v_signal_point AS
  SELECT ts, source, entity, metric, value, tags
    FROM silver.signal_point
   WHERE available_at <= sim.now()
     AND ts <= sim.now();

CREATE OR REPLACE VIEW silver.v_signal_bucket AS
  SELECT bucket_ts, source, entity, metric, value
    FROM silver.signal_bucket
   WHERE available_at <= sim.now()
     AND bucket_ts <= sim.now();

CREATE OR REPLACE VIEW silver.v_session_event AS
  SELECT ts, event_id, event_name, session_id, device_id, user_id,
         app_bucket, app_env, app_target, app_version,
         device_manufacturer, device_model, device_os,
         route_path, duration, uf, isp, payload
    FROM silver.session_event
   WHERE available_at <= sim.now()
     AND ts <= sim.now();

CREATE OR REPLACE VIEW gold.v_feature_bucket AS
  SELECT bucket_ts, source, entity, metric, value, hora_brt, dow, tem_jogo
    FROM gold.feature_bucket
   WHERE available_at <= sim.now()
     AND bucket_ts <= sim.now();
