-- Un dossier par chauffeur, et l'historique de toutes les décisions (T01 : refus ET approbation datés).
ALTER TABLE driver_dossiers ADD CONSTRAINT one_dossier_per_driver UNIQUE (driver_id);

CREATE TABLE dossier_decisions (
  id         bigserial PRIMARY KEY,
  dossier_id uuid NOT NULL REFERENCES driver_dossiers(id),
  decision   dossier_state NOT NULL CHECK (decision IN ('approved', 'rejected')),
  reason     text,
  decided_by uuid NOT NULL REFERENCES users(id),
  decided_at timestamptz NOT NULL DEFAULT now(),
  CHECK (decision <> 'rejected' OR reason IS NOT NULL)
);
CREATE INDEX ON dossier_decisions (dossier_id, decided_at);
