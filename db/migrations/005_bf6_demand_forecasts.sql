-- ───────────────────────── BF6 : agrégats et prévisions ─────────────────────────
CREATE TABLE demand_events (
  command_id   uuid PRIMARY KEY,           -- une demande logique comptée une fois (BF6-RG01)
  line_id      uuid NOT NULL REFERENCES lines(id),
  party_size   smallint NOT NULL,
  requested_at timestamptz NOT NULL DEFAULT now(),
  is_simulated boolean NOT NULL DEFAULT false
);
CREATE INDEX demand_events_line_time_idx ON demand_events (line_id, requested_at);

CREATE TABLE forecasts (
  line_id      uuid NOT NULL REFERENCES lines(id),
  slot_start   timestamptz NOT NULL,       -- tranche d'une heure
  expected_pax numeric(8,2) NOT NULL,
  model_version text NOT NULL,
  computed_at  timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (line_id, slot_start, model_version)
);
