// BF6-US02 : simulateur reproductible, demandes concurrentes, pertes réseau, isolation.
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { startApi } from './http.mjs';
import { publishedLine } from './fixtures.mjs';

const require = createRequire(import.meta.url);
const { generateEvents, eventsHash } = require('../dist/simulator/engine.js');

let api, admin, line;
before(async () => {
  api = await startApi();
  admin = await api.account('admin');
  line = await publishedLine(api, admin);
});
after(() => api.close());

const run = (body) => api.req('POST', '/simulations', { token: admin.token, body: { lineId: line.id, ...body } });

test('BF6-US02 — même graine et mêmes paramètres : même série d’entrées, octet pour octet', () => {
  const p = { seed: 42, scenario: 'network_loss', lineId: line.id, drivers: 3, capacity: 4, clients: 30 };
  const a = generateEvents(p);
  const b = generateEvents({ ...p });
  assert.deepEqual(a, b);
  assert.equal(eventsHash(p, a), eventsHash(p, b));
  assert.ok(a.length > 60);
  assert.notEqual(eventsHash(p, generateEvents({ ...p, seed: 43 })), eventsHash(p, a), 'une autre graine donne une autre série');
  assert.notEqual(eventsHash({ ...p, clients: 31 }, generateEvents({ ...p, clients: 31 })), eventsHash(p, a));
  assert.ok(a.some((e) => e.kind === 'request' && e.repeat === 2), 'des demandes sont retransmises');
  assert.ok(a.some((e) => e.kind === 'position' && e.lost), 'des positions sont perdues');
});

test('BF6-US02 — rejouer une simulation reproduit la série et les résultats', async () => {
  const first = await run({ seed: 7, scenario: 'nominal', clients: 12, drivers: 2 });
  assert.equal(first.status, 201);
  const replay = await api.req('POST', `/simulations/${first.body.id}/replay`, { token: admin.token });
  assert.equal(replay.status, 201);
  assert.equal(replay.body.sameEvents, true);
  assert.equal(replay.body.eventsHash, first.body.eventsHash);
  assert.notEqual(replay.body.id, first.body.id);
  for (const k of ['demands', 'passengersRequested', 'seatsAccepted', 'passengersTransported', 'refused'])
    assert.equal(replay.body.results[k], first.body.results[k], k);
  const stored = await api.req('GET', `/simulations/${first.body.id}`, { token: admin.token });
  assert.equal(stored.body.seed, 7);
  assert.equal(stored.body.events.length, first.body.eventCount);
});

test('BF6-US02 — 50 demandes concurrentes sur six places : zéro dépassement de capacité', async () => {
  const r = await run({ seed: 2026, scenario: 'concurrent', clients: 50, drivers: 1, capacity: 6 });
  assert.equal(r.status, 201);
  assert.equal(r.body.results.demands, 50);
  assert.equal(r.body.results.outcomes.request_ok, 50);
  assert.equal(r.body.results.capacityViolations, 0);
  assert.ok(r.body.results.latencyMs.p95 >= 0);
  // Plus de groupes acceptés que de places à un instant donné serait impossible : la base le refuse.
  const { rows } = await api.db.query(
    `SELECT max(committed_seats + onboard_seats) AS used, max(capacity_offered) AS cap FROM rides WHERE id = ANY($1)`,
    [(await api.req('GET', `/simulations/${r.body.id}`, { token: admin.token })).body.fleet.drivers.map((d) => d.rideId)],
  );
  assert.ok(Number(rows[0].used) <= Number(rows[0].cap));
});

test('BF6-RG01 — pertes réseau : une demande retransmise reste une seule demande', async () => {
  const params = { seed: 99, scenario: 'network_loss', clients: 30, drivers: 3 };
  const retransmitted = generateEvents({ lineId: line.id, drivers: 3, capacity: 4, ...params })
    .filter((e) => e.kind === 'request' && e.repeat === 2).length;
  assert.ok(retransmitted > 0);
  const r = await run(params);
  assert.equal(r.status, 201);
  assert.equal(r.body.results.demands, 30, 'une demande logique est comptée une fois');
  assert.equal(r.body.results.outcomes.request_replayed, retransmitted);
  assert.equal(r.body.results.outcomes.position_lost > 0, true);
});

test('BF6-RG02 — le simulé n’apparaît pas dans les statistiques réelles, mais dans les siennes', async () => {
  const cleanLine = await publishedLine(api, admin);
  const r = await api.req('POST', '/simulations', {
    token: admin.token,
    body: { lineId: cleanLine.id, seed: 5, clients: 10, drivers: 2 },
  });
  assert.equal(r.status, 201);
  const stats = (source) => api.req('GET', `/stats/demand?lineId=${cleanLine.id}&source=${source}`, { token: admin.token });
  assert.equal((await stats('real')).body.total.requests, 0);
  assert.equal((await stats('simulated')).body.total.requests, 10);
  assert.equal((await stats('simulated')).body.total.passengersRequested, r.body.results.passengersRequested);
  // Aucun compte simulé ne peut se connecter.
  const login = await api.req('POST', '/auth/login', { body: { email: 'sim-d0-xxxx@sim.local', password: 'x' } });
  assert.notEqual(login.status, 200);
});

test('BF6-US02 — accès et validation', async () => {
  const client = await api.account('client');
  assert.equal((await api.req('POST', '/simulations', { token: client.token, body: { lineId: line.id, seed: 1 } })).status, 403);
  assert.equal((await run({ seed: -1 })).status, 400);
  assert.equal((await run({ seed: 1, clients: 1000 })).status, 400);
  assert.equal((await api.req('POST', '/simulations', { token: admin.token, body: { lineId: '00000000-0000-4000-8000-000000000000', seed: 1 } })).status, 404);
  assert.equal((await api.req('GET', '/simulations', { token: admin.token })).status, 200);
});
