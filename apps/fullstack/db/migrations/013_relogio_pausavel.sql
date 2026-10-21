-- Pause virtual time atomically when a replay run closes.
-- Reanchoring prevents wall-clock interpolation from advancing investigation time
-- after producers stop. Inactive runs remain within their known replay window.

CREATE FUNCTION sim.pause_clock(p_now timestamptz DEFAULT NULL)
RETURNS timestamptz
LANGUAGE plpgsql AS $$
DECLARE
  v_now timestamptz;
BEGIN
  UPDATE sim.clock
     SET sim_now = COALESCE(
           p_now,
           sim_now + (now() - anchor_wall) * speed
         ),
         speed = 0,
         anchor_wall = now(),
         updated_at = now()
   WHERE id = 1
  RETURNING sim_now INTO v_now;

  RETURN v_now;
END
$$;

COMMENT ON FUNCTION sim.pause_clock(timestamptz) IS
  'Freeze virtual time at the requested timestamp or current sim.now().';

CREATE FUNCTION sim.close_run(
  p_run_id bigint,
  p_status text,
  p_now timestamptz DEFAULT NULL
)
RETURNS timestamptz
LANGUAGE plpgsql AS $$
DECLARE
  v_now timestamptz;
BEGIN
  IF p_status NOT IN ('paused', 'done') THEN
    RAISE EXCEPTION 'status final invalido: %', p_status
      USING ERRCODE = 'check_violation';
  END IF;

  UPDATE sim.run
     SET status = p_status
   WHERE run_id = p_run_id;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'sim.run inexistente: %', p_run_id
      USING ERRCODE = 'no_data_found';
  END IF;

  v_now := sim.pause_clock(p_now);
  RETURN v_now;
END
$$;

COMMENT ON FUNCTION sim.close_run(bigint, text, timestamptz) IS
  'Close a replay run and freeze its clock atomically.';

DO $$
DECLARE
  v_recovery_now timestamptz;
BEGIN
  IF EXISTS (SELECT 1 FROM sim.run)
     AND NOT EXISTS (SELECT 1 FROM sim.run WHERE status = 'running')
     AND EXISTS (SELECT 1 FROM sim.clock WHERE id = 1 AND speed <> 0) THEN
    SELECT LEAST(sim.now(), max(t1))
      INTO v_recovery_now
      FROM sim.run;
    PERFORM sim.pause_clock(v_recovery_now);
  END IF;
END
$$;
