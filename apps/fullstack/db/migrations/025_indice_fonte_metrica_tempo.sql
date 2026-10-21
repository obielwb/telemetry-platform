-- Index cross-entity aggregation by source, metric, and time window.
-- An entity-first index requires a known entity; the primary key leads with time.
-- This access path supports metric filters while date partitions still prune time.

CREATE INDEX feature_bucket_fonte_metrica_tempo
  ON gold.feature_bucket (source, metric, bucket_ts);
