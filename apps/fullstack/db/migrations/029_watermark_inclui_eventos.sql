-- Advance the global ingestion boundary over changes and session events.
-- Both producers allocate sequence values; ignoring either can leave new input
-- outside subsequent ETL batches when the other producer is idle.

CREATE OR REPLACE FUNCTION etl.proxima_faixa_lsn(
  p_from_lsn bigint,
  p_batch_size int
) RETURNS bigint
LANGUAGE sql STABLE AS $$
  SELECT max(lsn)
  FROM (
    SELECT lsn
    FROM (
      SELECT lsn
        FROM bronze.change_log
       WHERE lsn > p_from_lsn
      UNION ALL
      SELECT _lsn AS lsn
        FROM bronze.event
       WHERE _lsn > p_from_lsn
    ) pendentes
    ORDER BY lsn
    LIMIT p_batch_size
  ) faixa;
$$;

COMMENT ON FUNCTION etl.proxima_faixa_lsn(bigint, int) IS
  'Next global LSN interval across changes and session events.';
