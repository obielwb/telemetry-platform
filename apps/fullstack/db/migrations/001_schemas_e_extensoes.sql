-- Layered schemas and explicit reader permissions.
-- View grants enforce virtual-time visibility; login credentials are provisioned separately.

CREATE SCHEMA IF NOT EXISTS sim;
CREATE SCHEMA IF NOT EXISTS bronze;
CREATE SCHEMA IF NOT EXISTS silver;
CREATE SCHEMA IF NOT EXISTS gold;
CREATE SCHEMA IF NOT EXISTS detect;

COMMENT ON SCHEMA sim IS
  'Virtual clock and fault injection defining investigation time.';
COMMENT ON SCHEMA bronze IS
  'Append-only ingestion history and current source records.';
COMMENT ON SCHEMA silver IS
  'Normalized types, timestamps, and modeled availability.';
COMMENT ON SCHEMA gold IS
  'Features and context windows exposed through investigation views.';
COMMENT ON SCHEMA detect IS
  'Detector runs and analysis output identified by run_id.';

DO $$
BEGIN
  IF NOT EXISTS (SELECT 1 FROM pg_roles WHERE rolname = 'argus_reader') THEN
    CREATE ROLE argus_reader NOLOGIN;
  END IF;
END
$$;

COMMENT ON ROLE argus_reader IS
  'Explicit view-read permission bundle. Base-table access requires a deliberate exception.';
