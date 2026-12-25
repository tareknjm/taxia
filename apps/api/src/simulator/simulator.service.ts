import { Injectable, NotFoundException } from '@nestjs/common';
import { randomUUID } from 'node:crypto';
import { z } from 'zod';
import { BookingsService } from '../bookings/bookings.service';
import { DbService } from '../db.service';
import { RidesService } from '../rides/rides.service';
import { commandId, eventsHash, generateEvents, historySlot, SimEvent, simulationSchema } from './engine';
import { TIME_ZONE } from '../stats/stats.service';

type Params = z.infer<typeof simulationSchema>;

const pct = (sorted: number[], p: number) => (sorted.length ? sorted[Math.min(sorted.length - 1, Math.floor(p * sorted.length))] : 0);

@Injectable()
export class SimulatorService {
  constructor(
    private readonly db: DbService,
    private readonly bookings: BookingsService,
    private readonly rides: RidesService,
  ) {}

  /** Crée la flotte simulée, joue la série d'entrées, mesure et range le tout (BF6-US02). */
  async run(adminId: string, params: Params) {
    const line = await this.db.query('SELECT id FROM lines WHERE id = $1 AND published', [params.lineId]);
    if (!line.rowCount) throw new NotFoundException('line_not_found');

    const events = generateEvents(params);
    const hash = eventsHash(params, events);
    const runId = randomUUID();
    const tag = runId.slice(0, 8);

    // Flotte : comptes et courses marqués « simulé », donc invisibles du réel (BF6-RG02).
    const drivers: { userId: string; rideId: string }[] = [];
    for (let d = 0; d < params.drivers; d++) {
      const user = await this.db.query(
        `INSERT INTO users (email, password_hash, display_name, role, is_simulated)
         VALUES ($1, 'x', $2, 'driver', true) RETURNING id`,
        [`sim-d${d}-${tag}@sim.local`, `Sim chauffeur ${d + 1}`],
      );
      const vehicle = await this.db.query(
        `INSERT INTO vehicles (plate, model, max_seats) VALUES ($1, 'Simulé', 6) RETURNING id`,
        [`SIM-${tag}-${d}`],
      );
      const ride = await this.db.query(
        `INSERT INTO rides (driver_id, vehicle_id, line_id, capacity_offered, is_simulated)
         VALUES ($1, $2, $3, $4, true) RETURNING id`,
        [user.rows[0].id, vehicle.rows[0].id, params.lineId, params.capacity],
      );
      drivers.push({ userId: user.rows[0].id, rideId: ride.rows[0].id });
    }
    const clients: string[] = [];
    for (let c = 0; c < params.clients; c++) {
      const user = await this.db.query(
        `INSERT INTO users (email, password_hash, display_name, role, is_simulated)
         VALUES ($1, 'x', $2, 'client', true) RETURNING id`,
        [`sim-c${c}-${tag}@sim.local`, `Sim client ${c + 1}`],
      );
      clients.push(user.rows[0].id);
    }

    const pointAt = async (progress: number) => {
      const { rows } = await this.db.query(
        `SELECT ST_X(p) AS lon, ST_Y(p) AS lat
         FROM (SELECT ST_LineInterpolatePoint(geom, $2) AS p FROM lines WHERE id = $1) s`,
        [params.lineId, progress],
      );
      return rows[0] as { lon: number; lat: number };
    };

    const bookingOf = new Map<number, string>();
    const outcomes: Record<string, number> = {};
    const note = (k: string) => (outcomes[k] = (outcomes[k] ?? 0) + 1);
    const latencies: number[] = [];
    const startedAt = Date.now();

    const exec = async (e: SimEvent) => {
      const times = e.kind === 'position' ? 1 : e.repeat;
      for (let n = 0; n < times; n++) {
        const t0 = process.hrtime.bigint();
        try {
          if (e.kind === 'position') {
            if (e.lost) return note('position_lost');
            const p = await pointAt(e.progress);
            const r = await this.rides.position(drivers[e.driver].userId, drivers[e.driver].rideId, {
              ...p, seq: e.seq, measuredAt: new Date().toISOString(),
            });
            note(r.accepted ? 'position_ok' : 'position_ignored');
          } else if (e.kind === 'request') {
            const [pickup, dropoff] = [await pointAt(e.pickupProgress), await pointAt(e.dropoffProgress)];
            const b = await this.bookings.request(clients[e.client], {
              commandId: commandId(runId, e.key), rideId: drivers[e.driver].rideId,
              partySize: e.partySize, pickup, dropoff,
            });
            bookingOf.set(e.client, b.id);
            note(n === 0 ? 'request_ok' : 'request_replayed');
          } else {
            const id = bookingOf.get(e.client);
            if (!id) return note('decision_without_request');
            const r = await this.bookings.command(e.action, drivers[e.driver].userId, id, commandId(runId, e.key));
            note(`${e.action}_${r.state ?? 'ok'}`);
          }
        } catch (err) {
          note(`error_${(err as { message?: string }).message ?? 'unknown'}`);
        }
        latencies.push(Number(process.hrtime.bigint() - t0) / 1e6);
      }
    };

    // Les événements d'une même rafale partent ensemble ; les autres, un à un dans l'ordre de la série.
    for (let i = 0; i < events.length; ) {
      const e = events[i];
      if (e.kind === 'request' && e.burst) {
        const group = events.slice(i).filter((x) => x.kind === 'request' && x.burst === e.burst && x.t === e.t);
        await Promise.all(group.map(exec));
        i += group.length;
      } else {
        await exec(e);
        i += 1;
      }
    }

    // Démonstration : les demandes sont datées sur les jours passés pour donner un historique à la prévision.
    if (params.historyDays > 0) {
      const asked = events.filter((e) => e.kind === 'request');
      const slots = historySlot(params.seed, asked.length, params.historyDays);
      for (const [i, e] of asked.entries()) {
        await this.db.query(
          `UPDATE demand_events
           SET requested_at = (date_trunc('day', now() AT TIME ZONE $2) - make_interval(days => $3)
                               + make_interval(hours => $4, mins => $5)) AT TIME ZONE $2
           WHERE command_id = $1`,
          [commandId(runId, e.key), TIME_ZONE, slots[i].daysAgo, slots[i].hour, slots[i].minute],
        );
      }
    }

    const rideIds = drivers.map((d) => d.rideId);
    const { rows } = await this.db.query(
      `SELECT count(*)::int AS demands, coalesce(sum(de.party_size), 0)::int AS "passengersRequested",
              coalesce(sum(de.party_size) FILTER (WHERE b.state IN ('accepted','approaching','on_board','dropped')), 0)::int AS "seatsAccepted",
              coalesce(sum(de.party_size) FILTER (WHERE b.state = 'dropped'), 0)::int AS "passengersTransported",
              count(*) FILTER (WHERE b.state = 'refused')::int AS refused
       FROM demand_events de
       JOIN commands c ON c.id = de.command_id
       JOIN bookings b ON b.id = c.booking_id
       WHERE b.ride_id = ANY($1::uuid[])`,
      [rideIds],
    );
    // BF3-RG01 : jamais plus de places engagées que de places offertes, quel que soit le scénario.
    const over = await this.db.query(
      `SELECT count(*)::int AS n FROM rides r
       WHERE r.id = ANY($1::uuid[]) AND r.committed_seats + r.onboard_seats + r.walk_in_seats > r.capacity_offered`,
      [rideIds],
    );
    const results = {
      ...rows[0],
      capacityViolations: over.rows[0].n,
      outcomes,
      latencyMs: { p50: Math.round(pct([...latencies].sort((a, b) => a - b), 0.5) * 10) / 10, p95: Math.round(pct([...latencies].sort((a, b) => a - b), 0.95) * 10) / 10 },
      durationMs: Date.now() - startedAt,
    };

    const saved = await this.db.query(
      `INSERT INTO simulations (seed, scenario, params, fleet, events, events_hash, results, created_by)
       VALUES ($1, $2, $3, $4, $5, $6, $7, $8) RETURNING id, created_at AS "createdAt"`,
      [params.seed, params.scenario, params, { drivers, clients }, JSON.stringify(events), hash, results, adminId],
    );
    return { id: saved.rows[0].id, createdAt: saved.rows[0].createdAt, seed: params.seed, scenario: params.scenario, eventsHash: hash, eventCount: events.length, results };
  }

  async get(id: string) {
    const { rows } = await this.db.query(
      `SELECT id, seed::float8 AS seed, scenario, params, fleet, events, events_hash AS "eventsHash", results, created_at AS "createdAt"
       FROM simulations WHERE id = $1`,
      [id],
    );
    if (!rows[0]) throw new NotFoundException('simulation_not_found');
    return rows[0];
  }

  async list() {
    const { rows } = await this.db.query(
      `SELECT id, seed::float8 AS seed, scenario, params, events_hash AS "eventsHash", results, created_at AS "createdAt"
       FROM simulations ORDER BY created_at DESC LIMIT 50`,
    );
    return rows;
  }

  /** Rejoue une simulation : mêmes paramètres, nouvelle flotte, série d'entrées identique. */
  async replay(adminId: string, id: string) {
    const original = await this.get(id);
    const again = await this.run(adminId, simulationSchema.parse(original.params));
    return { ...again, sameEvents: again.eventsHash === original.eventsHash, replayOf: id };
  }
}
