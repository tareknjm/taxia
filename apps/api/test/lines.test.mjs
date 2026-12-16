import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { startApi, uid } from './http.mjs';

let api, admin, client, cityId;
before(async () => {
  api = await startApi();
  admin = await api.account('admin');
  client = await api.account('client');
  cityId = (await api.req('POST', '/cities', { token: admin.token, body: { name: `Ville ${uid()}` } })).body.id;
});
after(() => api.close());

// Tracé fictif, uniquement pour les tests : les vraies lignes viendront du relevé terrain.
const line = (over = {}) => ({
  cityId,
  label: `L-${uid()}`,
  direction: 'A → C',
  coordinates: [[-6.85, 34.0], [-6.86, 33.98], [-6.88, 33.96]],
  stops: [
    { name: 'A', lon: -6.85, lat: 34.0 },
    { name: 'B', lon: -6.86, lat: 33.98 },
    { name: 'C', lon: -6.88, lat: 33.96 },
  ],
  ...over,
});
const post = (url, body, token = admin.token) => api.req('POST', url, { token, body });
const visible = async () => (await api.req('GET', `/cities/${cityId}/lines`, { token: client.token })).body.map((l) => l.id);

test("BF1-US04 — une ligne n'apparaît aux clients qu'après publication", async () => {
  const { status, body } = await post('/lines', line());
  assert.equal(status, 201);
  assert.ok(!(await visible()).includes(body.id));
  assert.equal((await api.req('GET', `/lines/${body.id}`, { token: client.token })).status, 404);
  await post(`/lines/${body.id}/publish`);
  assert.ok((await visible()).includes(body.id));
});

test("BF1-US04 — inverser le sens inverse l'ordre des arrêts", async () => {
  const { body } = await post('/lines', line());
  const r = await post(`/lines/${body.id}/reverse`, { direction: 'C → A' });
  assert.equal(r.status, 201);
  assert.deepEqual(r.body.stops.map((s) => s.name), ['C', 'B', 'A']);
  const p = r.body.stops.map((s) => s.progress);
  assert.ok(p[0] < p[1] && p[1] < p[2]);
});

test("BF1-RG02 — corriger une ligne crée une version, l'ancienne reste intacte", async () => {
  const input = line();
  const v1 = (await post('/lines', input)).body;
  await post(`/lines/${v1.id}/publish`);
  const v2 = (await post('/lines', { ...input, stops: [input.stops[0], input.stops[2]] })).body;
  assert.equal(v2.version, 2);
  await post(`/lines/${v2.id}/publish`);
  const ids = await visible();
  assert.ok(ids.includes(v2.id) && !ids.includes(v1.id));
  const old = await api.req('GET', `/lines/${v1.id}`, { token: admin.token });
  assert.equal(old.body.stops.length, 3);
});

test('Arrêts dans le désordre ou hors du tracé : refusés, rien n’est enregistré', async () => {
  const base = line();
  const [a, b, c] = base.stops;
  const disorder = await post('/lines', { ...base, stops: [a, c, b] });
  assert.deepEqual([disorder.status, disorder.body.error], [422, 'stop_out_of_order']);
  const off = await post('/lines', { ...base, stops: [a, { name: 'Loin', lon: -6.9, lat: 34.05 }, c] });
  assert.deepEqual([off.status, off.body.error], [422, 'stop_off_line']);
  const { rows } = await api.db.query('SELECT 1 FROM lines WHERE label = $1', [base.label]);
  assert.equal(rows.length, 0);
});

test("Seul l'administrateur crée et publie", async () => {
  const { body } = await post('/lines', line());
  assert.equal((await post('/lines', line(), client.token)).status, 403);
  assert.equal((await post(`/lines/${body.id}/publish`, undefined, client.token)).status, 403);
});
