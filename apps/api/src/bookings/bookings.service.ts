import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { z } from 'zod';
import { pointSchema } from '../common/geo';
import { config } from '../config';
import { DbService, isUniqueViolation } from '../db.service';
import { SearchService } from '../rides/search.service';
import { ExpiryService } from './expiry.service';

export const requestSchema = z.object({
  /** UUID créé par l'app à chaque intention : un double appui renvoie le même. */
  commandId: z.string().uuid(),
  rideId: z.string().uuid(),
  pickup: pointSchema,
  dropoff: pointSchema,
  partySize: z.number().int().min(1).max(6),
});
export const commandSchema = z.object({ commandId: z.string().uuid() });
export const historySchema = z.object({
  limit: z.coerce.number().int().min(1).max(50).default(20),
  before: z.string().uuid().optional(),
});
export const driverActionSchema = z.enum(['accept', 'refuse', 'approach', 'board', 'drop', 'no_show']);
/** Le chauffeur renonce à un groupe déjà accepté : le client voit toujours pourquoi. */
export const abandonSchema = commandSchema.extend({
  reason: z.enum(['chauffeur_panne', 'chauffeur_plein', 'chauffeur_autre']),
});
export type BookingCommand = z.infer<typeof driverActionSchema> | 'cancel' | 'abandon';

// Une demande échue se lit « expired » même si le balayage n'est pas encore passé.
const SELECT = `
  SELECT b.id, b.reference, b.ride_id AS "rideId", b.party_size AS "partySize", b.version,
         CASE WHEN b.state = 'pending' AND b.expires_at <= now() THEN 'expired' ELSE b.state END AS state,
         b.refusal_reason AS "refusalReason", b.expires_at AS "expiresAt",
         CASE WHEN b.state = 'pending'
              THEN greatest(0, ceil(extract(epoch FROM b.expires_at - now())))::int END AS "secondsLeft",
         -- Taxi sur place : secondes d'attente encore dues au client avant de pouvoir le déclarer absent.
         CASE WHEN b.state IN ('accepted','approaching') AND b.arrived_at IS NOT NULL
              THEN greatest(0, ceil(extract(epoch FROM b.arrived_at - now()) + ${config.noShowWaitS}))::int END AS "waitLeft",
         json_build_object('lon', ST_X(b.pickup), 'lat', ST_Y(b.pickup)) AS pickup,
         json_build_object('lon', ST_X(b.dropoff), 'lat', ST_Y(b.dropoff)) AS dropoff,
         l.label, l.direction, l.label_ar AS "labelAr", l.direction_ar AS "directionAr",
         d.display_name AS "driverName", c.display_name AS "clientName",
         EXISTS (SELECT 1 FROM reviews v WHERE v.booking_id = b.id) AS reviewed,
         b.created_at AS "createdAt"
  FROM bookings b
  JOIN rides r ON r.id = b.ride_id
  JOIN lines l ON l.id = r.line_id
  JOIN users d ON d.id = r.driver_id
  JOIN users c ON c.id = b.client_id`;

const ACTIVE = `(b.state IN ('accepted','approaching','on_board') OR (b.state = 'pending' AND b.expires_at > now()))`;

@Injectable()
export class BookingsService {
  constructor(
    private readonly db: DbService,
    private readonly search: SearchService,
    private readonly expiry: ExpiryService,
  ) {}

  /** BF3-US01 : crée la demande, ou renvoie celle déjà créée par la même commande. */
  async request(clientId: string, q: z.infer<typeof requestSchema>) {
    // Hors transaction : libère une ancienne demande échue sans tenir de verrou sur elle.
    await this.expiry.sweep(clientId);
    try {
      const id = await this.db.tx(async (c) => {
        // Les demandes d'un même client passent une par une ; NO KEY laisse libres les clés étrangères.
        const me = await c.query('SELECT is_simulated FROM users WHERE id = $1 FOR NO KEY UPDATE', [clientId]);
        const simulated: boolean = me.rows[0].is_simulated;

        const replay = await c.query('SELECT actor_id, kind, booking_id FROM commands WHERE id = $1', [q.commandId]);
        if (replay.rows[0]) {
          const { actor_id, kind, booking_id } = replay.rows[0];
          if (actor_id !== clientId || kind !== 'request') throw new ConflictException('command_reused');
          return booking_id as string;
        }

        // Empêche la clôture de la course pendant la création, puis reprend tous les filtres de BF2.
        await c.query('SELECT 1 FROM rides WHERE id = $1 FOR SHARE', [q.rideId]);
        const [match] = await this.search.match(q, { rideId: q.rideId }, c, simulated);
        if (!match) throw new ConflictException('ride_not_available');

        const { rows } = await c.query(
          `INSERT INTO bookings (ride_id, client_id, party_size, pickup, dropoff,
                                 pickup_progress, dropoff_progress, expires_at)
           VALUES ($1, $2, $3, ST_SetSRID(ST_MakePoint($4, $5), 4326), ST_SetSRID(ST_MakePoint($6, $7), 4326),
                   $8, $9, clock_timestamp() + make_interval(secs => $10::float8))
           RETURNING id`,
          [
            q.rideId, clientId, q.partySize, q.pickup.lon, q.pickup.lat, q.dropoff.lon, q.dropoff.lat,
            match.pickupProgress, match.dropoffProgress, config.responseTtlS,
          ],
        );
        await c.query(
          `INSERT INTO commands (id, actor_id, kind, booking_id, result)
           VALUES ($1, $2, 'request', $3, '{"ok": true}')`,
          [q.commandId, clientId, rows[0].id],
        );
        // BF6-RG01 : la demande exprimée est comptée une seule fois, quelle que soit son issue.
        await c.query('INSERT INTO demand_events (command_id, line_id, party_size, is_simulated) VALUES ($1, $2, $3, $4)', [
          q.commandId, match.lineId, q.partySize, simulated,
        ]);
        return rows[0].id as string;
      });
      return await this.get(clientId, id);
    } catch (e) {
      if (isUniqueViolation(e)) {
        const active = (e as { constraint?: string }).constraint === 'one_active_booking_per_client';
        throw new ConflictException(active ? 'active_booking_exists' : 'command_reused');
      }
      throw e;
    }
  }

  /** Décision ou étape du chauffeur, ou annulation du client ; le résultat d'un rejeu est identique. */
  async command(kind: BookingCommand, actorId: string, bookingId: string, commandId: string, reason: string | null = null) {
    let result: { ok: boolean; state?: string; reason?: string };
    try {
      const { rows } = await this.db.query('SELECT fn_booking_command($1, $2, $3, $4, $5, $6) AS r', [
        kind, bookingId, commandId, actorId, reason, config.noShowWaitS,
      ]);
      result = rows[0].r;
    } catch (e) {
      if (isUniqueViolation(e)) throw new ConflictException('command_reused');
      throw e;
    }
    if (result.ok) return { state: result.state };
    // Une réservation d'autrui et une réservation inexistante donnent la même réponse.
    if (result.reason === 'not_found' || result.reason === 'forbidden')
      throw new NotFoundException('booking_not_found');
    throw new ConflictException(result.reason);
  }

  /** Visible par son client et par le chauffeur de la course, par personne d'autre. */
  async get(userId: string, id: string) {
    const { rows } = await this.db.query(`${SELECT} WHERE b.id = $1 AND $2 IN (b.client_id, r.driver_id)`, [
      id, userId,
    ]);
    if (!rows[0]) throw new NotFoundException('booking_not_found');
    return rows[0];
  }

  async current(clientId: string) {
    const { rows } = await this.db.query(`${SELECT} WHERE b.client_id = $1 AND ${ACTIVE}`, [clientId]);
    if (!rows[0]) throw new NotFoundException('no_active_booking');
    return rows[0];
  }

  /** BF5-US01 : de la plus récente à la plus ancienne ; `next` se passe dans `before`. */
  async history(clientId: string, { limit, before }: z.infer<typeof historySchema>) {
    const { rows } = await this.db.query(
      `${SELECT} WHERE b.client_id = $1
         AND ($2::uuid IS NULL OR (b.created_at, b.id) <
              (SELECT x.created_at, x.id FROM bookings x WHERE x.id = $2 AND x.client_id = $1))
       ORDER BY b.created_at DESC, b.id DESC LIMIT $3`,
      [clientId, before ?? null, limit + 1],
    );
    const items = rows.slice(0, limit);
    return { items, next: rows.length > limit ? items[items.length - 1].id : null };
  }

  /** Demandes en attente et groupes engagés de la course ouverte, dans l'ordre des points de montée. */
  async forDriver(driverId: string) {
    const { rows } = await this.db.query(
      `${SELECT} WHERE r.driver_id = $1 AND r.state = 'open' AND ${ACTIVE} ORDER BY b.pickup_progress, b.created_at`,
      [driverId],
    );
    return rows;
  }
}
