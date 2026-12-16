import { randomUUID } from 'node:crypto';
import pg from 'pg';

export const pool = new pg.Pool({
  connectionString: process.env.DATABASE_URL ?? 'postgres://taxi:taxi_dev@localhost:5433/taxi',
  max: 10,
});

const q = (text, params) => pool.query(text, params);

/** Crée un chauffeur, un véhicule, une ligne et une course ouverte de `capacity` places. */
export async function makeRide(capacity) {
  const id = randomUUID().slice(0, 8);
  const user = async (role) =>
    (await q(`INSERT INTO users (email, password_hash, display_name, role)
              VALUES ($1,'x',$1,$2) RETURNING id`, [`${role}-${id}-${randomUUID().slice(0, 4)}@t.local`, role])).rows[0].id;
  const driver = await user('driver');
  const vehicle = (await q(`INSERT INTO vehicles (plate, model, max_seats) VALUES ($1,'Mercedes 240D',6) RETURNING id`, [`T-${id}`])).rows[0].id;
  const city = (await q(`INSERT INTO cities (name) VALUES ($1) RETURNING id`, [`Ville-${id}`])).rows[0].id;
  const line = (await q(
    `INSERT INTO lines (city_id,label,direction,geom,published)
     VALUES ($1,'L1','A→B', ST_GeomFromText('LINESTRING(-6.85 34.00, -6.80 34.03)',4326), true) RETURNING id`, [city])).rows[0].id;
  const ride = (await q(
    `INSERT INTO rides (driver_id,vehicle_id,line_id,capacity_offered) VALUES ($1,$2,$3,$4) RETURNING id`,
    [driver, vehicle, line, capacity])).rows[0].id;
  return { driver, ride, line, user };
}

/** Réservation en attente de `party` places, valide 30 s. */
export async function makeBooking(ride, client, party, expiresInSec = 30) {
  return (await q(
    `INSERT INTO bookings (ride_id,client_id,party_size,pickup,dropoff,pickup_progress,dropoff_progress,expires_at)
     VALUES ($1,$2,$3, ST_SetSRID(ST_MakePoint(-6.84,34.005),4326), ST_SetSRID(ST_MakePoint(-6.81,34.025),4326),
             0.1, 0.8, now() + make_interval(secs => $4)) RETURNING id`,
    [ride, client, party, expiresInSec])).rows[0].id;
}

export const call = (kind, booking, command, actor) =>
  q('SELECT fn_booking_command($1,$2,$3,$4) AS r', [kind, booking, command, actor]).then((r) => r.rows[0].r);

export const ride = (id) => q('SELECT * FROM rides WHERE id=$1', [id]).then((r) => r.rows[0]);
export { q, randomUUID };
