-- ───────────────────────── BF1 : comptes, dossiers, lignes ─────────────────────────
CREATE TABLE users (
  id            uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  email         text NOT NULL UNIQUE,
  password_hash text NOT NULL,
  display_name  text NOT NULL,
  role          user_role NOT NULL,
  state         account_state NOT NULL DEFAULT 'active',
  created_at    timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE vehicles (
  id          uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  plate       text NOT NULL UNIQUE,
  model       text NOT NULL,
  max_seats   smallint NOT NULL CHECK (max_seats BETWEEN 1 AND 6)
);

CREATE TABLE driver_dossiers (
  id              uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  driver_id       uuid NOT NULL REFERENCES users(id),
  vehicle_id      uuid NOT NULL REFERENCES vehicles(id),
  license_number  text NOT NULL,            -- agrément
  documents       jsonb NOT NULL DEFAULT '[]',
  state           dossier_state NOT NULL DEFAULT 'draft',
  decision_reason text,
  decided_by      uuid REFERENCES users(id),
  decided_at      timestamptz,
  created_at      timestamptz NOT NULL DEFAULT now(),
  -- BF1-RG03 : la décision conserve son auteur et sa date
  CHECK (state NOT IN ('approved', 'rejected') OR (decided_by IS NOT NULL AND decided_at IS NOT NULL)),
  -- BF1-US03 : un refus est motivé
  CHECK (state <> 'rejected' OR decision_reason IS NOT NULL)
);
CREATE INDEX ON driver_dossiers (driver_id);

CREATE TABLE cities (
  id   serial PRIMARY KEY,
  name text NOT NULL UNIQUE
);

CREATE TABLE lines (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  city_id    int  NOT NULL REFERENCES cities(id),
  label      text NOT NULL,
  direction  text NOT NULL,                          -- ex. « Agdal → Hay Riad »
  geom       geometry(LineString, 4326) NOT NULL,    -- tracé orienté dans le sens de circulation
  published  boolean NOT NULL DEFAULT false,
  version    int NOT NULL DEFAULT 1,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (city_id, label, direction)
);
CREATE INDEX lines_geom_gix ON lines USING gist (geom);

CREATE TABLE line_stops (
  line_id  uuid NOT NULL REFERENCES lines(id) ON DELETE CASCADE,
  ord      int  NOT NULL,
  name     text NOT NULL,
  geom     geometry(Point, 4326) NOT NULL,
  progress double precision NOT NULL CHECK (progress BETWEEN 0 AND 1),  -- ST_LineLocatePoint
  PRIMARY KEY (line_id, ord)
);
