import { createHash } from 'node:crypto';
import { z } from 'zod';

/**
 * BF6-US02 : génération de la série d'entrées d'une simulation.
 * Fonction pure : mêmes paramètres (graine comprise), même série, octet pour octet.
 */
export const simulationSchema = z.object({
  /** Graine du générateur pseudo-aléatoire. Notée avec la simulation, elle suffit à la rejouer. */
  seed: z.number().int().min(0).max(2 ** 32 - 1),
  scenario: z.enum(['nominal', 'concurrent', 'network_loss']).default('nominal'),
  lineId: z.string().uuid(),
  drivers: z.number().int().min(1).max(20).default(3),
  capacity: z.number().int().min(1).max(6).default(4),
  clients: z.number().int().min(1).max(200).default(20),
  /** Part des décisions et demandes envoyées deux fois (perte du message de confirmation). */
  retransmitRate: z.number().min(0).max(1).optional(),
  /** Part des positions perdues en route. */
  positionLossRate: z.number().min(0).max(1).optional(),
  /**
   * Données de démonstration : étale les demandes simulées sur les N derniers jours, avec des pointes
   * le matin et le soir, pour que la prévision ait un historique. 0 = demandes datées d'aujourd'hui.
   */
  historyDays: z.number().int().min(0).max(60).default(0),
});
export type SimulationParams = z.infer<typeof simulationSchema>;

export type SimEvent =
  | { t: number; key: string; kind: 'position'; driver: number; seq: number; progress: number; lost: boolean }
  | {
      t: number; key: string; kind: 'request'; client: number; driver: number; partySize: number;
      pickupProgress: number; dropoffProgress: number; repeat: number; burst?: string;
    }
  | {
      t: number; key: string; kind: 'decision'; client: number; driver: number;
      action: 'accept' | 'refuse' | 'approach' | 'board' | 'drop'; repeat: number;
    };

/** Générateur mulberry32 : petit, rapide, identique sur toute machine. */
export function mulberry32(seed: number) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export const rates = (p: SimulationParams) => ({
  retransmit: p.retransmitRate ?? (p.scenario === 'network_loss' ? 0.2 : 0),
  positionLoss: p.positionLossRate ?? (p.scenario === 'network_loss' ? 0.3 : 0),
});

export function generateEvents(params: SimulationParams): SimEvent[] {
  const rnd = mulberry32(params.seed);
  const int = (lo: number, hi: number) => lo + Math.floor(rnd() * (hi - lo + 1));
  const { retransmit, positionLoss } = rates(params);
  const events: SimEvent[] = [];

  // Chaque taxi se signale au départ, puis toutes les 5 s (perdu parfois en réseau dégradé).
  for (let d = 0; d < params.drivers; d++) {
    const progress = Math.round(rnd() * 50) / 1000; // 0 à 5 % de la ligne
    events.push({ t: 0, key: `pos-${d}-1`, kind: 'position', driver: d, seq: 1, progress, lost: false });
    for (let s = 2; s <= 4; s++) {
      events.push({
        t: (s - 1) * 5000, key: `pos-${d}-${s}`, kind: 'position', driver: d, seq: s,
        progress: Math.round((progress + (s - 1) * 0.005) * 1000) / 1000, lost: rnd() < positionLoss,
      });
    }
  }

  // Demandes : un client, une demande, un taxi choisi ; en rafale ou étalées.
  const requests: Extract<SimEvent, { kind: 'request' }>[] = [];
  let clock = 1000;
  for (let c = 0; c < params.clients; c++) {
    if (params.scenario !== 'concurrent') clock += int(200, 1500);
    const pickup = Math.round((0.1 + rnd() * 0.3) * 1000) / 1000;
    const dropoff = Math.round((0.55 + rnd() * 0.4) * 1000) / 1000;
    const req: Extract<SimEvent, { kind: 'request' }> = {
      t: clock, key: `req-${c}`, kind: 'request', client: c,
      // Une rafale vise un seul taxi : c'est la course concurrente de T04 et du test de charge.
      driver: params.scenario === 'concurrent' ? 0 : int(0, params.drivers - 1),
      partySize: int(1, 3), pickupProgress: pickup, dropoffProgress: dropoff,
      repeat: rnd() < retransmit ? 2 : 1,
      ...(params.scenario === 'concurrent' ? { burst: 'b1' } : {}),
    };
    requests.push(req);
    events.push(req);
  }

  // Décisions des chauffeurs, dans l'ordre des demandes ; le groupe accepté monte puis descend.
  let decisionClock = clock + 1000;
  for (const r of requests) {
    decisionClock += int(300, 1200);
    const accepted = rnd() < 0.8;
    const decide = (action: 'accept' | 'refuse' | 'approach' | 'board' | 'drop', at: number) =>
      events.push({
        t: at, key: `dec-${r.client}-${action}`, kind: 'decision', client: r.client, driver: r.driver, action,
        repeat: rnd() < retransmit ? 2 : 1,
      });
    decide(accepted ? 'accept' : 'refuse', decisionClock);
    if (accepted && rnd() < 0.9) {
      decide('approach', decisionClock + int(500, 2000));
      decide('board', decisionClock + 2500 + int(0, 1500));
      decide('drop', decisionClock + 4500 + int(0, 2000));
    }
  }

  // Ordre stable : par temps, puis par clé.
  return events.sort((a, b) => a.t - b.t || (a.key < b.key ? -1 : a.key > b.key ? 1 : 0));
}

/** Jour et heure d'une demande de démonstration : pointes à 7-9 h et 17-19 h, tirées de la graine. */
export function historySlot(seed: number, count: number, historyDays: number) {
  const rnd = mulberry32((seed ^ 0x9e3779b9) >>> 0);
  const hours = [7, 8, 8, 9, 12, 13, 17, 18, 18, 19];
  return Array.from({ length: count }, () => ({
    daysAgo: 1 + Math.floor(rnd() * historyDays),
    hour: hours[Math.floor(rnd() * hours.length)],
    minute: Math.floor(rnd() * 60),
  }));
}

/** Empreinte de la série : deux simulations aux entrées identiques ont la même. */
export const eventsHash = (params: SimulationParams, events: SimEvent[]) =>
  createHash('sha256').update(JSON.stringify({ params, events })).digest('hex');

/** UUID déterministe : même (exécution, clé) → même identifiant de commande. */
export function commandId(runId: string, key: string): string {
  const h = createHash('sha256').update(`${runId}:${key}`).digest('hex');
  return `${h.slice(0, 8)}-${h.slice(8, 12)}-4${h.slice(13, 16)}-8${h.slice(17, 20)}-${h.slice(20, 32)}`;
}
