import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import type { PoolClient } from 'pg';
import { z } from 'zod';
import { pointSchema } from '../common/geo';
import { config } from '../config';
import { audit, DbService, isUniqueViolation } from '../db.service';

export const openRideSchema = z.object({
  lineId: z.string().uuid(),
  capacity: z.number().int().min(1).max(6),
});

/** Nombre total de passagers pris dans la rue, et non un écart : renvoyer la même valeur est sans effet. */
export const walkInsSchema = z.object({ count: z.number().int().min(0).max(6) });

export const positionSchema = pointSchema.extend({
  /** Numéro croissant par course ; reprendre après `lastSeq` au redémarrage de l'app. */
  seq: z.number().int().positive().max(Number.MAX_SAFE_INTEGER),
  measuredAt: z.string().datetime({ offset: true }),
});

const SELECT = `
  SELECT r.id, r.state, r.line_id AS "lineId", l.label, l.direction, l.label_ar AS "labelAr", l.direction_ar AS "directionAr",
         r.capacity_offered AS capacity, r.committed_seats AS "committedSeats",
         r.onboard_seats AS "onboardSeats",
         r.walk_in_seats AS "walkInSeats",
         r.capacity_offered - r.committed_seats - r.onboard_seats - r.walk_in_seats AS "freeSeats",
         r.last_seq::float8 AS "lastSeq", r.last_position_at AS "lastPositionAt",
         r.last_progress AS progress, r.opened_at AS "openedAt", r.closed_at AS "closedAt",
         back.direction AS "returnDirection", back.direction_ar AS "returnDirectionAr"
  FROM rides r JOIN lines l ON l.id = r.line_id
  LEFT JOIN lines back ON r.state = 'open' AND back.id = fn_return_line(r.line_id)`;

@Injectable()
export class RidesService {
  constructor(private readonly db: DbService) {}

  async current(driverId: string) {
    const { rows } = await this.db.query(`${SELECT} WHERE r.driver_id = $1 AND r.state = 'open'`, [driverId]);
    if (!rows[0]) throw new NotFoundException('no_open_ride');
    return rows[0];
  }

  /** BF1-RG01 et BF2-RG01 : dossier approuvé, ligne publiée, une seule course ouverte. */
  async open(driverId: string, input: z.infer<typeof openRideSchema>) {
    await this.opening((c) => this.insert(c, driverId, input));
    return this.current(driverId);
  }

  /** BF4-RG03 : pas de clôture tant qu'un groupe est en attente, engagé ou à bord. */
  async close(driverId: string, rideId: string) {
    await this.db.tx(async (c) => {
      const ride = await this.lock(c, driverId, rideId);
      if (ride.state === 'open') await this.end(c, driverId, rideId); // sinon : rejeu sans effet
    });
    return (await this.db.query(`${SELECT} WHERE r.id = $1`, [rideId])).rows[0];
  }

  /**
   * Demi-tour : clôt la course et ouvre celle du sens inverse, ou ne fait rien du tout.
   * Les passagers de la rue sont descendus : la course de retour repart avec toutes ses places.
   */
  async turnBack(driverId: string, rideId: string) {
    await this.opening(async (c) => {
      const ride = await this.lock(c, driverId, rideId);
      if (ride.state === 'closed') {
        // Double appui ou réponse perdue : le retour est déjà ouvert.
        const back = await c.query(`SELECT 1 FROM rides WHERE previous_ride_id = $1 AND state = 'open'`, [rideId]);
        if (back.rowCount) return;
        throw new ConflictException('ride_closed');
      }
      const { rows } = await c.query('SELECT fn_return_line($1) AS id', [ride.line_id]);
      if (!rows[0].id) throw new ConflictException('no_return_line');
      await this.end(c, driverId, rideId);
      await this.insert(c, driverId, { lineId: rows[0].id, capacity: ride.capacity_offered }, rideId);
    });
    return this.current(driverId);
  }

  /** Passagers montés dans la rue, sans l'application : leurs places ne sont plus proposées. */
  async walkIns(driverId: string, rideId: string, count: number) {
    await this.db.tx(async (c) => {
      const ride = await this.lock(c, driverId, rideId);
      if (ride.state === 'closed') throw new ConflictException('ride_closed');
      if (ride.committed_seats + ride.onboard_seats + count > ride.capacity_offered)
        throw new ConflictException('places_indisponibles');
      await c.query('UPDATE rides SET walk_in_seats = $2 WHERE id = $1', [rideId, count]);
    });
    return this.current(driverId);
  }

  private async lock(c: PoolClient, driverId: string, rideId: string) {
    const { rows } = await c.query('SELECT * FROM rides WHERE id = $1 AND driver_id = $2 FOR UPDATE', [rideId, driverId]);
    if (!rows[0]) throw new NotFoundException('ride_not_found');
    return rows[0];
  }

  private async end(c: PoolClient, driverId: string, rideId: string) {
    const active = await c.query(
      `SELECT 1 FROM bookings WHERE ride_id = $1
         AND (state IN ('accepted','approaching','on_board') OR (state = 'pending' AND expires_at > now()))
       LIMIT 1`,
      [rideId],
    );
    if (active.rowCount) throw new ConflictException('active_bookings');
    await c.query(`UPDATE rides SET state = 'closed', closed_at = now() WHERE id = $1`, [rideId]);
    await audit(c, driverId, 'ride.close', rideId);
  }

  private async insert(c: PoolClient, driverId: string, input: z.infer<typeof openRideSchema>, previous: string | null = null) {
    // Verrou partagé : le dossier ne peut pas être modifié pendant l'ouverture.
    const dossier = await c.query(
      `SELECT d.state, d.vehicle_id, v.max_seats
       FROM driver_dossiers d JOIN vehicles v ON v.id = d.vehicle_id
       WHERE d.driver_id = $1 FOR SHARE OF d`,
      [driverId],
    );
    const d = dossier.rows[0];
    if (d?.state !== 'approved') throw new ConflictException('dossier_not_approved');
    if (input.capacity > d.max_seats) throw new ConflictException('capacity_exceeds_vehicle');

    const line = await c.query('SELECT 1 FROM lines WHERE id = $1 AND published FOR SHARE', [input.lineId]);
    if (!line.rowCount) throw new ConflictException('line_not_published');

    const { rows } = await c.query(
      `INSERT INTO rides (driver_id, vehicle_id, line_id, capacity_offered, previous_ride_id)
       VALUES ($1,$2,$3,$4,$5) RETURNING id`,
      [driverId, d.vehicle_id, input.lineId, input.capacity, previous],
    );
    await audit(c, driverId, 'ride.open', rows[0].id);
  }

  private async opening(work: (c: PoolClient) => Promise<void>) {
    try {
      await this.db.tx(work);
    } catch (e) {
      if (isUniqueViolation(e)) {
        const byVehicle = (e as { constraint?: string }).constraint === 'one_open_ride_per_vehicle';
        throw new ConflictException(byVehicle ? 'vehicle_already_in_use' : 'ride_already_open');
      }
      throw e;
    }
  }

  /**
   * BF4-RG02 : une mesure plus ancienne que la dernière traitée est ignorée, sans erreur.
   * Une heure de téléphone en avance est ramenée à l'heure du serveur.
   * La même mesure constate l'arrivée du taxi au point de montée des groupes engagés, ou son départ.
   */
  async position(driverId: string, rideId: string, p: z.infer<typeof positionSchema>) {
    const { rows } = await this.db.query(
      `WITH m AS (
         SELECT ST_SetSRID(ST_MakePoint($3, $4), 4326) AS pt, least($6::timestamptz, now()) AS at
       ), moved AS (
         UPDATE rides r
         SET last_position = m.pt, last_position_at = m.at, last_seq = $5,
             last_progress = fn_line_progress(l.geom, m.pt)
         FROM m, lines l
         WHERE r.id = $1 AND r.driver_id = $2 AND r.state = 'open' AND l.id = r.line_id
           AND r.last_seq < $5 AND (r.last_position_at IS NULL OR r.last_position_at <= m.at)
         RETURNING r.id, r.last_progress, ST_Length(l.geom::geography) AS length_m
       ), saved AS (
         INSERT INTO ride_positions (ride_id, seq, geom, measured_at)
         SELECT moved.id, $5, m.pt, m.at FROM moved, m
       ), near AS (
         -- Le long de la ligne : le point de montée peut en être à 200 m, le taxi, lui, reste dessus.
         SELECT b.id, b.arrived_at, abs(b.pickup_progress - moved.last_progress) * moved.length_m AS gap_m
         FROM bookings b JOIN moved ON moved.id = b.ride_id
         WHERE b.state IN ('accepted', 'approaching')
       ), arrivals AS (
         UPDATE bookings b
         SET arrived_at = CASE WHEN near.arrived_at IS NULL THEN now() END, version = b.version + 1
         FROM near
         WHERE b.id = near.id AND b.state IN ('accepted', 'approaching')
           AND CASE WHEN near.arrived_at IS NULL THEN near.gap_m <= $7::float8 ELSE near.gap_m > 2 * $7::float8 END
         RETURNING b.id
       )
       SELECT last_progress AS progress, (SELECT count(*)::int FROM arrivals) AS arrivals,
              pg_notify('ride_position', id::text) FROM moved`,
      [rideId, driverId, p.lon, p.lat, p.seq, p.measuredAt, config.arrivalM],
    );
    if (rows[0]) {
      // `bookingsChanged` : l'application du chauffeur relit ses groupes, le délai d'attente a commencé ou cessé.
      return { accepted: true, progress: rows[0].progress, bookingsChanged: rows[0].arrivals > 0 };
    }

    const ride = await this.db.query('SELECT state FROM rides WHERE id = $1 AND driver_id = $2', [rideId, driverId]);
    if (!ride.rows[0]) throw new NotFoundException('ride_not_found');
    if (ride.rows[0].state === 'closed') throw new ConflictException('ride_closed');
    return { accepted: false, reason: 'outdated' };
  }
}
