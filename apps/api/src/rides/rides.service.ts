import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { z } from 'zod';
import { pointSchema } from '../common/geo';
import { audit, DbService, isUniqueViolation } from '../db.service';

export const openRideSchema = z.object({
  lineId: z.string().uuid(),
  capacity: z.number().int().min(1).max(6),
});

export const positionSchema = pointSchema.extend({
  /** Numéro croissant par course ; reprendre après `lastSeq` au redémarrage de l'app. */
  seq: z.number().int().positive().max(Number.MAX_SAFE_INTEGER),
  measuredAt: z.string().datetime({ offset: true }),
});

const SELECT = `
  SELECT r.id, r.state, r.line_id AS "lineId", l.label, l.direction, l.label_ar AS "labelAr", l.direction_ar AS "directionAr",
         r.capacity_offered AS capacity, r.committed_seats AS "committedSeats",
         r.onboard_seats AS "onboardSeats",
         r.capacity_offered - r.committed_seats - r.onboard_seats AS "freeSeats",
         r.last_seq::float8 AS "lastSeq", r.last_position_at AS "lastPositionAt",
         r.last_progress AS progress, r.opened_at AS "openedAt", r.closed_at AS "closedAt"
  FROM rides r JOIN lines l ON l.id = r.line_id`;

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
    try {
      await this.db.tx(async (c) => {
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
          `INSERT INTO rides (driver_id, vehicle_id, line_id, capacity_offered)
           VALUES ($1,$2,$3,$4) RETURNING id`,
          [driverId, d.vehicle_id, input.lineId, input.capacity],
        );
        await audit(c, driverId, 'ride.open', rows[0].id);
      });
    } catch (e) {
      if (isUniqueViolation(e)) {
        const byVehicle = (e as { constraint?: string }).constraint === 'one_open_ride_per_vehicle';
        throw new ConflictException(byVehicle ? 'vehicle_already_in_use' : 'ride_already_open');
      }
      throw e;
    }
    return this.current(driverId);
  }

  /** BF4-RG03 : pas de clôture tant qu'un groupe est en attente, engagé ou à bord. */
  async close(driverId: string, rideId: string) {
    await this.db.tx(async (c) => {
      const { rows } = await c.query('SELECT state FROM rides WHERE id = $1 AND driver_id = $2 FOR UPDATE', [
        rideId,
        driverId,
      ]);
      if (!rows[0]) throw new NotFoundException('ride_not_found');
      if (rows[0].state === 'closed') return; // rejeu sans effet
      const active = await c.query(
        `SELECT 1 FROM bookings WHERE ride_id = $1
           AND (state IN ('accepted','approaching','on_board') OR (state = 'pending' AND expires_at > now()))
         LIMIT 1`,
        [rideId],
      );
      if (active.rowCount) throw new ConflictException('active_bookings');
      await c.query(`UPDATE rides SET state = 'closed', closed_at = now() WHERE id = $1`, [rideId]);
      await audit(c, driverId, 'ride.close', rideId);
    });
    return (await this.db.query(`${SELECT} WHERE r.id = $1`, [rideId])).rows[0];
  }

  /**
   * BF4-RG02 : une mesure plus ancienne que la dernière traitée est ignorée, sans erreur.
   * Une heure de téléphone en avance est ramenée à l'heure du serveur.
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
         RETURNING r.id, r.last_progress
       ), saved AS (
         INSERT INTO ride_positions (ride_id, seq, geom, measured_at)
         SELECT moved.id, $5, m.pt, m.at FROM moved, m
       )
       SELECT last_progress AS progress, pg_notify('ride_position', id::text) FROM moved`,
      [rideId, driverId, p.lon, p.lat, p.seq, p.measuredAt],
    );
    if (rows[0]) return { accepted: true, progress: rows[0].progress };

    const ride = await this.db.query('SELECT state FROM rides WHERE id = $1 AND driver_id = $2', [rideId, driverId]);
    if (!ride.rows[0]) throw new NotFoundException('ride_not_found');
    if (ride.rows[0].state === 'closed') throw new ConflictException('ride_closed');
    return { accepted: false, reason: 'outdated' };
  }
}
