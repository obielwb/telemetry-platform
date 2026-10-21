-- Index event sequence numbers for incremental ETL.
-- Timestamp partitions cannot prune LSN filters used by batch discovery and event
-- ETL. This transactional migration uses ordinary CREATE INDEX. A deployment
-- requiring a lower-lock rollout needs a separately planned per-partition concurrent
-- build and index attachment outside this migration runner.

CREATE INDEX event_lsn ON bronze.event (_lsn);

COMMENT ON INDEX bronze.event_lsn IS
  'Incremental ETL access path for _lsn, which differs from the timestamp partition key.';
