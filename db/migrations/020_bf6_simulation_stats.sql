-- ───────────── BF6 : isolation des données simulées, simulations, origine des prévisions ─────────────
-- BF6-RG02 : un compte simulé ne voit que des courses simulées, et réciproquement.
ALTER TABLE users ADD COLUMN is_simulated boolean NOT NULL DEFAULT false;

-- Une prévision dit d'où viennent les données qui l'ont produite (BF6-US03).
ALTER TABLE forecasts
  ADD COLUMN origin text NOT NULL DEFAULT 'real' CHECK (origin IN ('real', 'simulated', 'mixed')),
  ADD COLUMN observations int NOT NULL DEFAULT 0;

-- BF6-US02 : une simulation se rejoue à partir de sa graine et de ses paramètres.
CREATE TABLE simulations (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  seed        bigint NOT NULL,
  scenario    text NOT NULL,
  params      jsonb NOT NULL,
  fleet       jsonb NOT NULL,               -- chauffeurs et clients simulés créés pour l'exécution
  events      jsonb NOT NULL,               -- série d'entrées générée : identique à graine et paramètres égaux
  events_hash text NOT NULL,
  results     jsonb NOT NULL,
  created_by  uuid NOT NULL REFERENCES users(id),
  created_at  timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX simulations_seed_idx ON simulations (seed, scenario);
