import { Injectable } from '@nestjs/common';
import { z } from 'zod';
import { DbService } from '../db.service';

/** Fuseau d'affichage des créneaux : l'heure locale des usagers, pas l'heure du serveur. */
export const TIME_ZONE = 'Africa/Casablanca';

export const statsSchema = z.object({
  cityId: z.coerce.number().int().positive().optional(),
  lineId: z.string().uuid().optional(),
  from: z.string().datetime({ offset: true }).optional(),
  to: z.string().datetime({ offset: true }).optional(),
  /** Par défaut, seules les vraies demandes : le simulateur n'est jamais mêlé sans le dire (BF6-RG02). */
  source: z.enum(['real', 'simulated', 'all']).default('real'),
});

@Injectable()
export class StatsService {
  constructor(private readonly db: DbService) {}

  /**
   * BF6-US01 : une ligne par ligne, date et créneau d'une heure.
   * Distingue la demande exprimée (une demande logique = une ligne de `demand_events`, BF6-RG01),
   * les places acceptées et les passagers réellement transportés (BF6-RG02).
   */
  async demand(q: z.infer<typeof statsSchema>) {
    const to = q.to ?? new Date().toISOString();
    const from = q.from ?? new Date(Date.parse(to) - 7 * 24 * 3600 * 1000).toISOString();
    const { rows } = await this.db.query(
      `WITH d AS (
         SELECT de.command_id, de.line_id, de.party_size,
                date_trunc('hour', de.requested_at AT TIME ZONE $1) AS slot
         FROM demand_events de
         JOIN lines l ON l.id = de.line_id
         WHERE de.requested_at >= $2 AND de.requested_at < $3
           AND ($4::int IS NULL OR l.city_id = $4) AND ($5::uuid IS NULL OR l.id = $5)
           AND ($6 = 'all' OR de.is_simulated = ($6 = 'simulated'))
       )
       SELECT l.id AS "lineId", l.label, l.direction,
              to_char(d.slot, 'YYYY-MM-DD') AS date, extract(hour FROM d.slot)::int AS hour,
              count(*)::int AS requests,
              sum(d.party_size)::int AS "passengersRequested",
              coalesce(sum(d.party_size) FILTER (WHERE b.state IN ('accepted', 'approaching', 'on_board', 'dropped')), 0)::int
                AS "seatsAccepted",
              coalesce(sum(d.party_size) FILTER (WHERE b.state = 'dropped'), 0)::int AS "passengersTransported"
       FROM d
       JOIN lines l ON l.id = d.line_id
       LEFT JOIN commands c ON c.id = d.command_id
       LEFT JOIN bookings b ON b.id = c.booking_id
       GROUP BY l.id, l.label, l.direction, d.slot
       ORDER BY d.slot, l.label`,
      [TIME_ZONE, from, to, q.cityId ?? null, q.lineId ?? null, q.source],
    );
    const total = rows.reduce(
      (t, r) => ({
        requests: t.requests + r.requests,
        passengersRequested: t.passengersRequested + r.passengersRequested,
        seatsAccepted: t.seatsAccepted + r.seatsAccepted,
        passengersTransported: t.passengersTransported + r.passengersTransported,
      }),
      { requests: 0, passengersRequested: 0, seatsAccepted: 0, passengersTransported: 0 },
    );
    return { from, to, source: q.source, timeZone: TIME_ZONE, rows, total };
  }
}
