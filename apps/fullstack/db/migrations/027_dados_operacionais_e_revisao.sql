-- Review state belongs to the application, not to an upstream source schema.

CREATE TABLE gold.finding_review (
  finding_id     bigint      NOT NULL
    REFERENCES detect.anomaly (anomaly_id),
  state          text        NOT NULL DEFAULT 'tracking'
    CHECK (state IN ('reviewed', 'tracking', 'known', 'no_action')),
  cause_id       text,
  root_cause     text,
  ticket         text,
  incident       text,
  affected_users bigint
    CHECK (affected_users IS NULL OR affected_users >= 0),
  feed_agents    boolean     NOT NULL DEFAULT false,
  notes          text,
  reviewed_by    text,
  created_at     timestamptz NOT NULL DEFAULT clock_timestamp(),
  updated_at     timestamptz NOT NULL DEFAULT clock_timestamp(),
  PRIMARY KEY (finding_id)
);


CREATE INDEX finding_review_state
  ON gold.finding_review (state, updated_at DESC);

CREATE TABLE gold.finding_status_log (
  status_log_id bigint      GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  finding_id    bigint      NOT NULL,
  from_status   text
    CHECK (from_status IS NULL OR from_status IN ('new', 'resolved', 'regressed', 'chronic')),
  to_status     text        NOT NULL
    CHECK (to_status IN ('new', 'resolved', 'regressed', 'chronic')),
  changed_at    timestamptz NOT NULL DEFAULT clock_timestamp(),
  changed_by    text,
  reason        text,
  CHECK (from_status IS NULL OR from_status <> to_status)
);


CREATE INDEX finding_status_log_finding_tempo
  ON gold.finding_status_log (finding_id, changed_at DESC, status_log_id DESC);
