-- Append-only source history supports replay of current and derived layers.
-- JSON row images allow payload evolution. Fixed LSN ranges bound partitions;
-- DEFAULT accepts later records. The source/LSN index supports ordered replay
-- without adding payload-search indexes to the ingestion write path.

CREATE TABLE bronze.change_log (
  lsn          bigserial   NOT NULL,
  source_table text        NOT NULL,
  op           char(1)     NOT NULL CHECK (op IN ('i', 'u', 'd', 'r')),
  pk           jsonb       NOT NULL,
  before       jsonb,
  after        jsonb,
  captured_at  timestamptz NOT NULL,
  received_at  timestamptz NOT NULL DEFAULT now(),
  run_id       bigint,
  PRIMARY KEY (lsn)
) PARTITION BY RANGE (lsn);

COMMENT ON TABLE bronze.change_log IS
  'Append-only source history supporting replay of current and derived layers.';
COMMENT ON COLUMN bronze.change_log.op IS
  'i = insert, u = update, d = delete, r = snapshot read.';
COMMENT ON COLUMN bronze.change_log.captured_at IS
  'Time the source observed the change.';
COMMENT ON COLUMN bronze.change_log.received_at IS
  'Pipeline receipt time; the difference from captured_at describes ingestion lag.';

DO $$
DECLARE
  i int;
BEGIN
  FOR i IN 0..9 LOOP
    EXECUTE format(
      'CREATE TABLE bronze.change_log_p%s PARTITION OF bronze.change_log '
      'FOR VALUES FROM (%s) TO (%s)',
      lpad(i::text, 2, '0'), i::bigint * 10000000, (i + 1)::bigint * 10000000
    );
  END LOOP;
END
$$;

CREATE TABLE bronze.change_log_default PARTITION OF bronze.change_log DEFAULT;

CREATE INDEX change_log_source_lsn ON bronze.change_log (source_table, lsn);
