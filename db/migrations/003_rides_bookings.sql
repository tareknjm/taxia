-- ───────────────────────── BF2 / BF3 / BF4 : courses, réservations ─────────────────────────
CREATE TABLE rides (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  driver_id        uuid NOT NULL REFERENCES users(id),
  vehicle_id       uuid NOT NULL REFERENCES vehicles(id),
  line_id          uuid NOT NULL REFERENCES lines(id),
  capacity_offered smallint NOT NULL CHECK (capacity_offered BETWEEN 1 AND 6),   -- BF2-RG01
  committed_seats  smallint NOT NULL DEFAULT 0 CHECK (committed_seats >= 0),     -- Acceptée + En approche
  onboard_seats    smallint NOT NULL DEFAULT 0 CHECK (onboard_seats >= 0),       -- À bord
  state            ride_state NOT NULL DEFAULT 'open',
  last_position    geometry(Point, 4326),
  last_progress    double precision,
  last_position_at timestamptz,
  last_seq         bigint NOT NULL DEFAULT 0,                                    -- BF4-RG02
  is_simulated     boolean NOT NULL DEFAULT false,                               -- BF6-RG02
  opened_at        timestamptz NOT NULL DEFAULT now(),
  closed_at        timestamptz,
  -- Garantie de zéro dépassement, indépendante du code applicatif (BF3-RG01)
  CONSTRAINT ride_capacity_never_exceeded
    CHECK (committed_seats + onboard_seats <= capacity_offered)
);
-- BF2-RG01 : une seule course ouverte par chauffeur et par véhicule
CREATE UNIQUE INDEX one_open_ride_per_driver  ON rides (driver_id)  WHERE state = 'open';
CREATE UNIQUE INDEX one_open_ride_per_vehicle ON rides (vehicle_id) WHERE state = 'open';
CREATE INDEX rides_open_line_idx ON rides (line_id) WHERE state = 'open';

CREATE TABLE bookings (
  id               uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  ride_id          uuid NOT NULL REFERENCES rides(id),
  client_id        uuid NOT NULL REFERENCES users(id),
  party_size       smallint NOT NULL CHECK (party_size BETWEEN 1 AND 6),
  pickup           geometry(Point, 4326) NOT NULL,
  dropoff          geometry(Point, 4326) NOT NULL,
  pickup_progress  double precision NOT NULL,
  dropoff_progress double precision NOT NULL,
  state            booking_state NOT NULL DEFAULT 'pending',
  refusal_reason   text,
  expires_at       timestamptz NOT NULL,
  version          int NOT NULL DEFAULT 1,
  created_at       timestamptz NOT NULL DEFAULT now(),
  -- BF2-RG02 : la dépose est atteignable après la montée
  CHECK (dropoff_progress > pickup_progress)
);
CREATE INDEX bookings_ride_idx   ON bookings (ride_id);
CREATE INDEX bookings_client_idx ON bookings (client_id, created_at DESC);
CREATE INDEX bookings_pending_expiry_idx ON bookings (expires_at) WHERE state = 'pending';

-- Idempotence : un command_id rejoué renvoie le résultat enregistré (BF3-RG03)
CREATE TABLE commands (
  id         uuid PRIMARY KEY,
  actor_id   uuid NOT NULL REFERENCES users(id),
  kind       text NOT NULL,
  result     jsonb NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE ride_positions (
  ride_id     uuid NOT NULL REFERENCES rides(id),
  seq         bigint NOT NULL,
  geom        geometry(Point, 4326) NOT NULL,
  measured_at timestamptz NOT NULL,
  PRIMARY KEY (ride_id, seq)
);

CREATE TABLE notifications (
  id         uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id    uuid NOT NULL REFERENCES users(id),
  event      text NOT NULL,
  payload    jsonb NOT NULL DEFAULT '{}',
  delivered  boolean NOT NULL DEFAULT false,
  attempts   int NOT NULL DEFAULT 0,
  created_at timestamptz NOT NULL DEFAULT now()
);
