import { Injectable } from '@nestjs/common';
import type { PoolClient } from 'pg';
import { z } from 'zod';
import { pointSchema } from '../common/geo';
import { config } from '../config';
import { DbService } from '../db.service';

export const searchSchema = z.object({
  cityId: z.number().int().positive(),
  pickup: pointSchema,
  dropoff: pointSchema,
  partySize: z.number().int().min(1).max(6),
});

@Injectable()
export class SearchService {
  constructor(private readonly db: DbService) {}

  /**
   * BF2-RG02 / RG03 : tous les filtres passent avant le classement.
   * - direct : la dépose est dans le corridor ;
   * - croisé : la dépose est hors corridor, le taxi quitte la ligne puis y revient. Le détour est
   *   estimé par l'aller-retour à vol d'oiseau, corrigé du facteur routier (OSRM le remplacera).
   * Montée devant le taxi, ou à sa hauteur : à la station, client et taxi sont au même point.
   * La position est arrondie (environ 100 m) : la position exacte est réservée au groupe accepté (BF4-RG01).
   */
  async search(q: z.infer<typeof searchSchema>) {
    const rows = await this.match(q, { cityId: q.cityId });
    return rows.map(({ pickupProgress: _pickup, dropoffProgress: _dropoff, ...taxi }) => taxi);
  }

  /** Mémes filtres pour la recherche (une ville) et pour la demande (une course précise). */
  async match(
    q: Omit<z.infer<typeof searchSchema>, 'cityId'>,
    scope: { cityId: number } | { rideId: string },
    client: Pick<PoolClient, 'query'> = this.db.pool,
    /** BF6-RG02 : un compte simulé ne cherche que parmi les courses simulées, un vrai compte que parmi les vraies. */
    simulated = false,
  ) {
    const { rows } = await client.query(
      `WITH p AS (
         SELECT ST_SetSRID(ST_MakePoint($2, $3), 4326) AS pickup,
                ST_SetSRID(ST_MakePoint($4, $5), 4326) AS dropoff,
                $9::float8 / 3.6 AS speed
       ), compatible AS (
         SELECT r.id, r.driver_id, r.last_position, r.last_position_at, r.last_progress,
                r.capacity_offered - r.committed_seats - r.onboard_seats - r.walk_in_seats AS free_seats,
                l.id AS line_id, l.label, l.direction, l.label_ar, l.direction_ar, u.display_name, v.model, p.speed,
                ST_Length(l.geom::geography) AS length_m,
                fn_line_progress(l.geom, p.pickup) AS pickup_progress,
                fn_line_progress(l.geom, p.dropoff) AS dropoff_progress,
                ST_Distance(l.geom::geography, p.dropoff::geography) AS dropoff_distance
         FROM rides r
         JOIN lines l ON l.id = r.line_id
         JOIN users u ON u.id = r.driver_id AND u.state = 'active'
         JOIN vehicles v ON v.id = r.vehicle_id
         CROSS JOIN p
         WHERE r.state = 'open' AND r.is_simulated = $13::boolean
           AND ($1::int IS NULL OR l.city_id = $1) AND ($12::uuid IS NULL OR r.id = $12)
           AND r.capacity_offered - r.committed_seats - r.onboard_seats - r.walk_in_seats >= $6
           AND r.last_position_at > now() - make_interval(secs => $8::float8)
           AND ST_DWithin(l.geom::geography, p.pickup::geography, $7::float8)
       ), timed AS (
         SELECT *, greatest(0, pickup_progress - last_progress) * length_m / speed AS eta_s,
                CASE WHEN dropoff_distance <= $7::float8 THEN 0
                     ELSE 2 * dropoff_distance * $10::float8 / speed END AS detour_s
         FROM compatible
         WHERE (pickup_progress - last_progress) * length_m >= -$14::float8
           AND dropoff_progress > greatest(pickup_progress, last_progress)
       )
       SELECT t.id AS "rideId", t.line_id AS "lineId", t.label, t.direction, t.label_ar AS "labelAr", t.direction_ar AS "directionAr",
              t.pickup_progress AS "pickupProgress", t.dropoff_progress AS "dropoffProgress",
              t.display_name AS "driverName", t.model AS "vehicleModel", t.free_seats AS "freeSeats",
              CASE WHEN t.detour_s = 0 THEN 'direct' ELSE 'crossed' END AS kind,
              round(t.eta_s)::int AS "etaSec", round(t.detour_s)::int AS "detourSec",
              rv.rating, rv.count AS "ratingCount",
              json_build_object('lon', round(ST_X(t.last_position)::numeric, 3),
                                'lat', round(ST_Y(t.last_position)::numeric, 3)) AS position,
              t.last_position_at AS "positionAt"
       FROM timed t
       CROSS JOIN LATERAL (SELECT round(avg(rating), 1)::float8 AS rating, count(*)::int AS count
                           FROM reviews WHERE driver_id = t.driver_id) rv
       WHERE t.detour_s <= $11::float8
       ORDER BY t.eta_s + t.detour_s, rv.rating DESC NULLS LAST, t.id
       LIMIT 20`,
      [
        'cityId' in scope ? scope.cityId : null, q.pickup.lon, q.pickup.lat, q.dropoff.lon, q.dropoff.lat, q.partySize,
        config.corridorM, config.positionTtlS, config.avgSpeedKmh, config.roadFactor, config.maxDetourS,
        'rideId' in scope ? scope.rideId : null, simulated, config.boardingToleranceM,
      ],
    );
    return rows;
  }
}
