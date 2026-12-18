import {
  ConflictException,
  Injectable,
  NotFoundException,
  UnprocessableEntityException,
} from '@nestjs/common';
import { PoolClient } from 'pg';
import { z } from 'zod';
import { latSchema, lonSchema } from '../common/geo';
import { audit, DbService, isUniqueViolation } from '../db.service';

/** Un arrêt plus éloigné du tracé que cette distance est une erreur de saisie. */
const MAX_STOP_DISTANCE_M = 200;

export const citySchema = z.object({ name: z.string().trim().min(2).max(80) });
export const lineSchema = z.object({
  cityId: z.number().int().positive(),
  label: z.string().trim().min(1).max(80),
  direction: z.string().trim().min(3).max(120),
  /** Noms en arabe, facultatifs : l'application arabe les préfère, sinon elle affiche le français. */
  labelAr: z.string().trim().min(1).max(80).optional(),
  directionAr: z.string().trim().min(3).max(120).optional(),
  /** Tracé GeoJSON : [longitude, latitude], dans le sens de circulation. */
  coordinates: z.array(z.tuple([lonSchema, latSchema])).min(2).max(5000),
  stops: z.array(z.object({ name: z.string().trim().min(1).max(80), nameAr: z.string().trim().min(1).max(80).optional(), lon: lonSchema, lat: latSchema })).min(2).max(100),
});
export const reverseSchema = z.object({
  direction: z.string().trim().min(3).max(120),
  directionAr: z.string().trim().min(3).max(120).optional(),
});
type LineInput = z.infer<typeof lineSchema>;

const SELECT = `
  SELECT l.id, l.city_id AS "cityId", l.label, l.direction, l.label_ar AS "labelAr", l.direction_ar AS "directionAr",
         l.version, l.published,
         ST_AsGeoJSON(l.geom)::json -> 'coordinates' AS coordinates,
         round(ST_Length(l.geom::geography)) AS "lengthM",
         (SELECT coalesce(json_agg(json_build_object('ord', s.ord, 'name', s.name, 'nameAr', s.name_ar, 'lon', ST_X(s.geom),
                   'lat', ST_Y(s.geom), 'progress', s.progress) ORDER BY s.ord), '[]')
          FROM line_stops s WHERE s.line_id = l.id) AS stops
  FROM lines l`;

@Injectable()
export class LinesService {
  constructor(private readonly db: DbService) {}

  async cities() {
    return (await this.db.query('SELECT id, name FROM cities ORDER BY name')).rows;
  }

  async createCity(adminId: string, name: string) {
    try {
      return await this.db.tx(async (c) => {
        const { rows } = await c.query('INSERT INTO cities (name) VALUES ($1) RETURNING id, name', [name]);
        await audit(c, adminId, 'city.create', String(rows[0].id));
        return rows[0];
      });
    } catch (e) {
      if (isUniqueViolation(e)) throw new ConflictException('city_exists');
      throw e;
    }
  }

  async listByCity(cityId: number, includeDrafts: boolean) {
    const { rows } = await this.db.query(
      `${SELECT} WHERE l.city_id = $1 AND (l.published OR $2) ORDER BY l.label, l.direction, l.version DESC`,
      [cityId, includeDrafts],
    );
    return rows;
  }

  async get(id: string, includeDrafts: boolean) {
    const { rows } = await this.db.query(`${SELECT} WHERE l.id = $1 AND (l.published OR $2)`, [id, includeDrafts]);
    if (!rows[0]) throw new NotFoundException('line_not_found');
    return rows[0];
  }

  async create(adminId: string, input: LineInput) {
    const id = await this.insert(adminId, input);
    return this.get(id, true);
  }

  /** Crée le sens inverse en brouillon : tracé et ordre des arrêts retournés (BF1-US04). */
  async reverse(adminId: string, id: string, direction: string, directionAr?: string) {
    const line = await this.get(id, true);
    if (direction === line.direction) throw new ConflictException('same_direction');
    return this.create(adminId, {
      cityId: line.cityId,
      label: line.label,
      direction,
      labelAr: line.labelAr ?? undefined,
      directionAr,
      coordinates: [...line.coordinates].reverse(),
      stops: [...line.stops]
        .reverse()
        .map(({ name, nameAr, lon, lat }: LineInput['stops'][number]) => ({ name, nameAr: nameAr ?? undefined, lon, lat })),
    });
  }

  /** Publie cette version et retire la précédente du même sens, dans la même transaction. */
  async publish(adminId: string, id: string) {
    try {
      await this.db.tx(async (c) => {
        const { rows } = await c.query('SELECT city_id, label, direction FROM lines WHERE id = $1', [id]);
        if (!rows[0]) throw new NotFoundException('line_not_found');
        await c.query(
          `UPDATE lines SET published = false
           WHERE city_id = $1 AND label = $2 AND direction = $3 AND published AND id <> $4`,
          [rows[0].city_id, rows[0].label, rows[0].direction, id],
        );
        await c.query('UPDATE lines SET published = true WHERE id = $1', [id]);
        await audit(c, adminId, 'line.publish', id);
      });
    } catch (e) {
      if (isUniqueViolation(e)) throw new ConflictException('concurrent_publication');
      throw e;
    }
    return this.get(id, true);
  }

  private async insert(adminId: string, input: LineInput): Promise<string> {
    try {
      return await this.db.tx(async (c) => {
        const city = await c.query('SELECT 1 FROM cities WHERE id = $1', [input.cityId]);
        if (!city.rowCount) throw new NotFoundException('city_not_found');
        const geojson = JSON.stringify({ type: 'LineString', coordinates: input.coordinates });
        const { rows } = await c.query(
          `INSERT INTO lines (city_id, label, direction, geom, version, label_ar, direction_ar)
           SELECT $1, $2, $3, ST_SetSRID(ST_GeomFromGeoJSON($4), 4326),
                  COALESCE((SELECT max(version) FROM lines
                            WHERE city_id = $1 AND label = $2 AND direction = $3), 0) + 1,
                  $5, $6
           RETURNING id, ST_Length(geom::geography) AS length`,
          [input.cityId, input.label, input.direction, geojson, input.labelAr ?? null, input.directionAr ?? null],
        );
        if (!(rows[0].length > 0)) throw new UnprocessableEntityException({ error: 'empty_line' });
        await this.insertStops(c, rows[0].id, input.stops);
        await audit(c, adminId, 'line.create', rows[0].id);
        return rows[0].id as string;
      });
    } catch (e) {
      if (isUniqueViolation(e)) throw new ConflictException('concurrent_version');
      throw e;
    }
  }

  private async insertStops(c: PoolClient, lineId: string, stops: LineInput['stops']) {
    let previous = -1;
    for (const [i, stop] of stops.entries()) {
      const { rows } = await c.query(
        `SELECT fn_line_progress(l.geom, p.pt) AS progress,
                ST_Distance(l.geom::geography, p.pt::geography) AS distance
         FROM lines l, (SELECT ST_SetSRID(ST_MakePoint($2, $3), 4326) AS pt) p WHERE l.id = $1`,
        [lineId, stop.lon, stop.lat],
      );
      const { progress, distance } = rows[0];
      if (distance > MAX_STOP_DISTANCE_M)
        throw new UnprocessableEntityException({ error: 'stop_off_line', stop: stop.name, distanceM: Math.round(distance) });
      if (progress <= previous)
        throw new UnprocessableEntityException({ error: 'stop_out_of_order', stop: stop.name });
      previous = progress;
      await c.query(
        `INSERT INTO line_stops (line_id, ord, name, geom, progress, name_ar)
         VALUES ($1, $2, $3, ST_SetSRID(ST_MakePoint($4, $5), 4326), $6, $7)`,
        [lineId, i + 1, stop.name, stop.lon, stop.lat, progress, stop.nameAr ?? null],
      );
    }
  }
}
