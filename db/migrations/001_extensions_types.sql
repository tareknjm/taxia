-- 001_init.sql — schéma initial Grand Taxi intra-ville (PostgreSQL 16 + PostGIS 3)
-- Convention de verrouillage : toujours verrouiller la COURSE (rides) avant la RÉSERVATION (bookings).

CREATE EXTENSION IF NOT EXISTS postgis;

-- ───────────────────────── Types ─────────────────────────
CREATE TYPE user_role      AS ENUM ('client', 'driver', 'admin', 'support');
CREATE TYPE account_state  AS ENUM ('active', 'suspended');
CREATE TYPE dossier_state  AS ENUM ('draft', 'submitted', 'approved', 'rejected');
CREATE TYPE ride_state     AS ENUM ('open', 'closed');
CREATE TYPE booking_state  AS ENUM
  ('pending', 'accepted', 'approaching', 'on_board', 'dropped', 'cancelled', 'refused', 'expired');
