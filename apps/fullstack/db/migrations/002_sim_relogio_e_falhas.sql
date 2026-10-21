-- Virtual time and fault injection.
-- STABLE evaluates investigation time consistently within one statement without
-- freezing it across statements. Reset both anchors to avoid unintended time jumps.

CREATE TABLE sim.clock (
  id          smallint PRIMARY KEY DEFAULT 1 CHECK (id = 1),
  sim_now     timestamptz NOT NULL,
  speed       numeric     NOT NULL DEFAULT 1.0 CHECK (speed >= 0),
  anchor_wall timestamptz NOT NULL,
  updated_at  timestamptz NOT NULL DEFAULT now()
);

COMMENT ON TABLE sim.clock IS
  'One virtual present, enforced by CHECK (id = 1).';
COMMENT ON COLUMN sim.clock.speed IS
  '1.0 means real-time progression; 0 pauses virtual time.';
COMMENT ON COLUMN sim.clock.anchor_wall IS
  'Wall-clock anchor used by sim.now() to interpolate without periodic updates.';

INSERT INTO sim.clock (id, sim_now, speed, anchor_wall)
VALUES (1, timestamptz '2026-07-12 00:00:00+00', 1.0, now())
ON CONFLICT (id) DO NOTHING;

CREATE FUNCTION sim.now() RETURNS timestamptz
LANGUAGE sql STABLE AS $$
  SELECT sim_now + (now() - anchor_wall) * speed FROM sim.clock WHERE id = 1;
$$;

COMMENT ON FUNCTION sim.now() IS
  'Virtual present used by availability filters.';

CREATE FUNCTION sim.set_clock(p_now timestamptz, p_speed numeric DEFAULT NULL)
RETURNS timestamptz LANGUAGE sql AS $$
  UPDATE sim.clock
     SET sim_now     = p_now,
         speed       = COALESCE(p_speed, speed),
         anchor_wall = now(),
         updated_at  = now()
   WHERE id = 1
  RETURNING sim_now;
$$;

CREATE TABLE sim.run (
  run_id     bigserial PRIMARY KEY,
  seed       bigint      NOT NULL,
  t0         timestamptz NOT NULL,
  t1         timestamptz NOT NULL,
  speed      numeric     NOT NULL,
  status     text        NOT NULL DEFAULT 'pending'
             CHECK (status IN ('pending', 'running', 'paused', 'done')),
  created_at timestamptz NOT NULL DEFAULT now(),
  CHECK (t1 > t0)
);

COMMENT ON COLUMN sim.run.seed IS
  'Repeatable fault-generation seed for comparable replay scenarios.';

CREATE TABLE sim.fault (
  fault_id bigserial PRIMARY KEY,
  run_id   bigint      NOT NULL REFERENCES sim.run ON DELETE CASCADE,
  kind     text        NOT NULL,
  target   jsonb       NOT NULL,
  ts_start timestamptz NOT NULL,
  ts_end   timestamptz NOT NULL,
  params   jsonb       NOT NULL DEFAULT '{}',
  CHECK (ts_end > ts_start)
);

COMMENT ON COLUMN sim.fault.kind IS
  'Extensible fault category, such as error_spike, latency, or source_outage.';
COMMENT ON COLUMN sim.fault.target IS
  'Target dimensions: source/entity/metric or session dimensions such as device_model/uf.';

CREATE INDEX ON sim.fault (run_id, ts_start);
