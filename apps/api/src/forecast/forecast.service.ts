import { Injectable } from '@nestjs/common';
import { z } from 'zod';
import { config } from '../config';
import { DbService } from '../db.service';
import { TIME_ZONE } from '../stats/stats.service';

/** Moyenne par jour de la semaine et heure sur les quatre dernières semaines. Simple, lisible, sans IA. */
export const MODEL_VERSION = 'baseline-dow-hour-v1';
const WEEKS = 4;

export const computeSchema = z.object({
  lineId: z.string().uuid().optional(),
  horizonHours: z.number().int().min(1).max(72).default(24),
  /** Données utilisées : par défaut le réel ; `simulated` ou `all` pour la démonstration (BF6-US03). */
  source: z.enum(['real', 'simulated', 'all']).default('real'),
});
export const tableSchema = z.object({
  lineId: z.string().uuid().optional(),
  cityId: z.coerce.number().int().positive().optional(),
  from: z.string().datetime({ offset: true }).optional(),
  to: z.string().datetime({ offset: true }).optional(),
  source: z.enum(['real', 'simulated', 'all']).default('real'),
});

@Injectable()
export class ForecastService {
  constructor(private readonly db: DbService) {}

  /**
   * BF6-US03 : calcule l'estimation des heures à venir pour chaque ligne publiée qui a assez d'historique.
   * Les lignes sans assez de demandes sont signalées, pas inventées.
   */
  async compute(q: z.infer<typeof computeSchema>) {
    const tz = TIME_ZONE;
    const src = [q.source];
    const history = `
      SELECT de.line_id, de.party_size, de.is_simulated,
             (de.requested_at AT TIME ZONE $1) AS local_ts
      FROM demand_events de JOIN lines l ON l.id = de.line_id AND l.published
      WHERE de.requested_at >= now() - make_interval(days => ${WEEKS * 7}) AND de.requested_at < now()
        AND ($2::uuid IS NULL OR de.line_id = $2)
        AND ($3 = 'all' OR de.is_simulated = ($3 = 'simulated'))`;
    const { rows: written } = await this.db.query(
      `WITH hist AS (${history}),
       agg AS (
         SELECT line_id, extract(isodow FROM local_ts)::int AS dow, extract(hour FROM local_ts)::int AS hr,
                sum(party_size)::float8 / ${WEEKS} AS expected
         FROM hist GROUP BY 1, 2, 3
       ), totals AS (
         SELECT line_id, count(*)::int AS events, bool_or(is_simulated) AS any_sim, bool_or(NOT is_simulated) AS any_real
         FROM hist GROUP BY line_id HAVING count(*) >= $4
       ), slots AS (
         SELECT generate_series(date_trunc('hour', now() AT TIME ZONE $1) + interval '1 hour',
                                date_trunc('hour', now() AT TIME ZONE $1) + make_interval(hours => $5), interval '1 hour') AS local_slot
       )
       INSERT INTO forecasts (line_id, slot_start, expected_pax, model_version, origin, observations)
       SELECT t.line_id, s.local_slot AT TIME ZONE $1, round(coalesce(a.expected, 0)::numeric, 2), '${MODEL_VERSION}',
              CASE WHEN t.any_sim AND t.any_real THEN 'mixed' WHEN t.any_sim THEN 'simulated' ELSE 'real' END, t.events
       FROM totals t CROSS JOIN slots s
       LEFT JOIN agg a ON a.line_id = t.line_id AND a.dow = extract(isodow FROM s.local_slot)::int
                      AND a.hr = extract(hour FROM s.local_slot)::int
       ON CONFLICT (line_id, slot_start, model_version) DO UPDATE
         SET expected_pax = EXCLUDED.expected_pax, origin = EXCLUDED.origin,
             observations = EXCLUDED.observations, computed_at = now()
       RETURNING line_id`,
      [tz, q.lineId ?? null, src[0], config.forecastMinEvents, q.horizonHours],
    );
    const computed = [...new Set(written.map((r) => r.line_id as string))];
    const { rows: skipped } = await this.db.query(
      `SELECT l.id AS "lineId", l.label,
              (SELECT count(*)::int FROM demand_events de
               WHERE de.line_id = l.id AND de.requested_at >= now() - make_interval(days => ${WEEKS * 7})
                 AND ($2 = 'all' OR de.is_simulated = ($2 = 'simulated'))) AS observations
       FROM lines l
       WHERE l.published AND ($1::uuid IS NULL OR l.id = $1) AND NOT (l.id = ANY($3::uuid[]))
       ORDER BY l.label`,
      [q.lineId ?? null, q.source, computed],
    );
    return {
      modelVersion: MODEL_VERSION,
      computedAt: new Date().toISOString(),
      horizonHours: q.horizonHours,
      minEvents: config.forecastMinEvents,
      linesComputed: computed.length,
      skipped: skipped.map((s) => ({ ...s, reason: 'not_enough_data' })),
    };
  }

  /**
   * BF6-US03 : le tableau distingue l'observé (demandes passées) du prévu (estimation), et dit l'origine des données.
   */
  async table(q: z.infer<typeof tableSchema>) {
    const now = Date.now();
    const from = q.from ?? new Date(now - 24 * 3600_000).toISOString();
    const to = q.to ?? new Date(now + 24 * 3600_000).toISOString();
    const { rows } = await this.db.query(
      `WITH obs AS (
         SELECT de.line_id, date_trunc('hour', de.requested_at AT TIME ZONE $1) AS slot,
                sum(de.party_size)::int AS pax
         FROM demand_events de JOIN lines l ON l.id = de.line_id
         WHERE de.requested_at >= $2 AND de.requested_at < $3
           AND ($4::uuid IS NULL OR de.line_id = $4) AND ($5::int IS NULL OR l.city_id = $5)
           AND ($6 = 'all' OR de.is_simulated = ($6 = 'simulated'))
         GROUP BY 1, 2
       ), fc AS (
         SELECT f.line_id, date_trunc('hour', f.slot_start AT TIME ZONE $1) AS slot, f.expected_pax::float8 AS pax,
                f.origin, f.model_version, f.computed_at
         FROM forecasts f JOIN lines l ON l.id = f.line_id
         WHERE f.slot_start >= $2 AND f.slot_start < $3 AND f.model_version = $7
           AND ($4::uuid IS NULL OR f.line_id = $4) AND ($5::int IS NULL OR l.city_id = $5)
       )
       SELECT l.id AS "lineId", l.label, l.direction,
              to_char(coalesce(o.slot, f.slot), 'YYYY-MM-DD') AS date, extract(hour FROM coalesce(o.slot, f.slot))::int AS hour,
              o.pax AS observed, f.pax AS forecast, f.origin AS "forecastOrigin", f.computed_at AS "computedAt"
       FROM obs o FULL JOIN fc f ON f.line_id = o.line_id AND f.slot = o.slot
       JOIN lines l ON l.id = coalesce(o.line_id, f.line_id)
       ORDER BY coalesce(o.slot, f.slot), l.label`,
      [TIME_ZONE, from, to, q.lineId ?? null, q.cityId ?? null, q.source, MODEL_VERSION],
    );
    const origins = new Set(rows.map((r) => r.forecastOrigin).filter(Boolean));
    return {
      from, to, timeZone: TIME_ZONE, modelVersion: MODEL_VERSION, source: q.source,
      available: rows.some((r) => r.forecast !== null),
      // Données de démonstration : l'origine est dite en toutes lettres (BF6-US03).
      origin: origins.size === 0 ? null : origins.size === 1 ? [...origins][0] : 'mixed',
      rows,
    };
  }

  /**
   * BF6-US04 / RG03 : créneaux conseillés pour un chauffeur. Toute panne ou absence de prévision exploitable
   * donne « indisponible » ; la réservation et le suivi ne dépendent pas de ce module.
   */
  async hotspots() {
    try {
      const { rows } = await this.db.query(
        `SELECT f.line_id AS "lineId", l.label, l.direction, l.label_ar AS "labelAr", l.direction_ar AS "directionAr", f.slot_start AS "slotStart",
                extract(hour FROM f.slot_start AT TIME ZONE $1)::int AS hour,
                f.expected_pax::float8 AS "expectedPax", f.origin, f.computed_at AS "computedAt"
         FROM forecasts f JOIN lines l ON l.id = f.line_id AND l.published
         WHERE f.model_version = $2
           AND f.slot_start >= date_trunc('hour', now()) AND f.slot_start < date_trunc('hour', now()) + interval '4 hours'
           AND f.computed_at > now() - $3::float8 * interval '1 hour'
         ORDER BY f.expected_pax DESC, f.slot_start, l.label`,
        [TIME_ZONE, MODEL_VERSION, config.forecastMaxAgeH],
      );
      if (!rows.length) return { available: false };
      const best = rows.filter((r) => r.expectedPax > 0).slice(0, 5);
      const origins = new Set(rows.map((r) => r.origin));
      return {
        available: true,
        origin: origins.size === 1 ? [...origins][0] : 'mixed',
        computedAt: rows[0].computedAt,
        slots: best,
      };
    } catch {
      return { available: false };
    }
  }
}
