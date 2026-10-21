-- Index circadian baselines by source, series, local hour, and time.
-- The hour before the time range avoids reading unrelated hours. Included values
-- and availability support index-based baseline reads.

CREATE INDEX feature_bucket_baseline_horario
  ON gold.feature_bucket (source, entity, metric, hora_brt, bucket_ts)
  INCLUDE (value, available_at)
  WHERE value IS NOT NULL;
