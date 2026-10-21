-- Maintain a derived source-series catalog for dashboard listing.
-- One row per series avoids repeatedly aggregating complete feature history.
-- The latest-source index includes availability for virtual-time filtering.
-- Rebuild the catalog after the feature buckets it depends on.

CREATE TABLE gold.source_series (
  source             text        NOT NULL,
  entity             text        NOT NULL,
  metric             text        NOT NULL,
  first_available_at timestamptz NOT NULL,
  PRIMARY KEY (source, entity, metric)
);

COMMENT ON TABLE gold.source_series IS
  'Derived series catalog supporting source listing without full history aggregation.';

CREATE INDEX source_series_disponivel
  ON gold.source_series (first_available_at, source);

CREATE INDEX feature_bucket_source_recente
  ON gold.feature_bucket (source, bucket_ts DESC)
  INCLUDE (available_at);

CREATE FUNCTION gold.refresh_source_series() RETURNS bigint
LANGUAGE plpgsql AS $$
DECLARE
  n bigint;
BEGIN
  TRUNCATE gold.source_series;

  INSERT INTO gold.source_series (source, entity, metric, first_available_at)
  SELECT source, entity, metric, min(available_at)
    FROM gold.feature_bucket
   GROUP BY source, entity, metric;

  GET DIAGNOSTICS n = ROW_COUNT;
  RETURN n;
END
$$;

COMMENT ON FUNCTION gold.refresh_source_series() IS
  'Rebuild the series catalog from gold.feature_bucket.';

CREATE VIEW gold.v_source_series AS
  SELECT source, entity, metric, first_available_at
    FROM gold.source_series
   WHERE first_available_at <= sim.now();

GRANT SELECT ON gold.v_source_series TO argus_reader;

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
END
$$;

SELECT gold.refresh_source_series();
