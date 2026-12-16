-- BF5 : signalements suivis par référence, actions du support et décisions sur les comptes.
CREATE SEQUENCE report_reference_seq START 100000;
ALTER TABLE reports
  ADD COLUMN reference text NOT NULL UNIQUE DEFAULT 'SIG-' || nextval('report_reference_seq'),
  ADD COLUMN assigned_to uuid REFERENCES users(id),
  DROP CONSTRAINT reports_state_check,
  ADD CONSTRAINT reports_state_check CHECK (state IN ('open', 'in_review', 'closed')),
  ADD CONSTRAINT review_has_agent CHECK (state <> 'in_review' OR assigned_to IS NOT NULL),
  -- BF5-US04 : pas de clôture sans motif, auteur et date
  ADD CONSTRAINT closed_has_decision
    CHECK (state <> 'closed' OR (decision IS NOT NULL AND decided_by IS NOT NULL AND decided_at IS NOT NULL));

-- Un double envoi ne crée pas deux dossiers pour la même réservation.
CREATE UNIQUE INDEX one_active_report_per_booking ON reports (booking_id, author_id) WHERE state <> 'closed';
CREATE INDEX reports_state_idx ON reports (state, created_at);
CREATE INDEX reports_author_idx ON reports (author_id, created_at DESC);

CREATE TABLE report_actions (
  id        bigserial PRIMARY KEY,
  report_id uuid NOT NULL REFERENCES reports(id),
  agent_id  uuid NOT NULL REFERENCES users(id),
  kind      text NOT NULL CHECK (kind IN ('take', 'note', 'suspend', 'close')),
  note      text,
  at        timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON report_actions (report_id, id);

CREATE TABLE account_decisions (
  id         bigserial PRIMARY KEY,
  user_id    uuid NOT NULL REFERENCES users(id),
  decision   text NOT NULL CHECK (decision IN ('suspended', 'reinstated')),
  reason     text NOT NULL,
  report_id  uuid REFERENCES reports(id),
  decided_by uuid NOT NULL REFERENCES users(id),
  decided_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX ON account_decisions (user_id, id);

CREATE INDEX reviews_driver_idx ON reviews (driver_id);
CREATE INDEX commands_booking_idx ON commands (booking_id);
