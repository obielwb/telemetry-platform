-- Index captured time by source for ingestion observability.
-- Descending capture time supports latest-record probes instead of scanning the
-- append-only history during worker cycles. Derive the global maximum from source
-- maxima. The index adds storage and write cost in exchange for this access path.

CREATE INDEX change_log_fonte_e_captura
  ON bronze.change_log (source_table, captured_at DESC);
