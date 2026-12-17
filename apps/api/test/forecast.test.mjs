// BF6-US03, BF6-US04, BF6-RG03 : prévision de la demande et créneaux conseillés.
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { startApi } from './http.mjs';
import { publishedLine } from './fixtures.mjs';

let api, admin, driver;
before(async () => {
  api = await startApi();
  admin = await api.account('admin');
  driver = await api.account('driver');
});
after(() => api.close());

const simulate = async (line, over = {}) =>
  (await api.req('POST', '/simulations', { token: admin.token, body: { lineId: line.id, seed: 11, clients: 60, drivers: 3, historyDays: 28, ...over } }));
const compute = (body) => api.req('POST', '/forecasts/compute', { token: admin.token, body });
const hotspots = () => api.req('GET', '/hotspots', { token: driver.token });

test('BF6-US04 / RG03 — sans prévision exploitable : « indisponible », et la réservation n’en dépend pas', async () => {
  const none = await hotspots();
  assert.equal(none.status, 200);
  // D'autres tests peuvent avoir calculé des prévisions : on vide pour ce cas.
  await api.db.query('DELETE FROM forecasts');
  assert.deepEqual((await hotspots()).body, { available: false });
  // Le calcul en panne ne bloque rien : on casse la table, la réservation et le suivi restent servis.
  await api.db.query('ALTER TABLE forecasts RENAME TO forecasts_off');
  try {
    assert.deepEqual((await hotspots()).body, { available: false });
    assert.equal((await api.req('GET', '/rides/current', { token: driver.token })).status, 404, 'les autres routes répondent');
  } finally {
    await api.db.query('ALTER TABLE forecasts_off RENAME TO forecasts');
  }
});

test('BF6-US03 — trop peu de demandes : la ligne est signalée, aucune prévision inventée', async () => {
  const line = await publishedLine(api, admin);
  const r = await compute({ lineId: line.id, source: 'all' });
  assert.equal(r.status, 200);
  assert.equal(r.body.linesComputed, 0);
  assert.deepEqual(r.body.skipped.map((s) => [s.lineId, s.reason, s.observations]), [[line.id, 'not_enough_data', 0]]);
  const table = await api.req('GET', `/forecasts?lineId=${line.id}&source=all`, { token: admin.token });
  assert.equal(table.body.available, false);
  assert.deepEqual(table.body.rows, []);
});

test('BF6-US03 — historique simulé : la prévision est calculée, et le tableau distingue observé et prévu', async () => {
  const line = await publishedLine(api, admin);
  const sim = await simulate(line);
  assert.equal(sim.status, 201);

  // Le réel est vide : sans source simulée, rien à prévoir.
  assert.equal((await compute({ lineId: line.id, source: 'real' })).body.linesComputed, 0);

  const c = await compute({ lineId: line.id, source: 'simulated', horizonHours: 24 });
  assert.equal(c.body.linesComputed, 1);
  assert.equal(c.body.modelVersion, 'baseline-dow-hour-v1');

  const t = await api.req('GET', `/forecasts?lineId=${line.id}&source=simulated&from=${new Date(Date.now() - 30 * 86400000).toISOString()}&to=${new Date(Date.now() + 2 * 86400000).toISOString()}`, { token: admin.token });
  assert.equal(t.status, 200);
  assert.equal(t.body.available, true);
  assert.equal(t.body.origin, 'simulated', 'l’origine simulée est dite');
  const past = t.body.rows.filter((r) => r.observed !== null && r.forecast === null);
  const future = t.body.rows.filter((r) => r.forecast !== null && r.observed === null);
  assert.ok(past.length > 5, 'des créneaux observés');
  assert.ok(future.length >= 20, 'des créneaux prévus');
  assert.ok(future.every((r) => r.forecastOrigin === 'simulated'));
  // Les pointes simulées sont à 7-9 h et 17-19 h : la prévision y est plus haute qu'à 3 h.
  const sum = (hours) => future.filter((r) => hours.includes(r.hour)).reduce((s, r) => s + r.forecast, 0);
  assert.ok(sum([7, 8, 9, 17, 18, 19]) > sum([0, 1, 2, 3, 4, 5]));
  // Rien de réel ne s'y est mêlé.
  const real = await api.req('GET', `/forecasts?lineId=${line.id}&source=real`, { token: admin.token });
  assert.deepEqual(real.body.rows.filter((r) => r.observed !== null), []);
});

test('BF6-US04 — un chauffeur lit les créneaux conseillés, avec leur origine', async () => {
  await api.db.query('DELETE FROM forecasts');
  const line = await publishedLine(api, admin);
  await simulate(line, { seed: 21, clients: 120 });
  await compute({ source: 'simulated', horizonHours: 24 });
  // Les créneaux proposés sont ceux des 4 heures à venir : on force une pointe sur l'heure suivante.
  await api.db.query(
    `UPDATE forecasts SET expected_pax = 9.5 WHERE line_id = $1 AND slot_start = date_trunc('hour', now()) + interval '1 hour'`, [line.id]);
  const h = await hotspots();
  assert.equal(h.body.available, true);
  assert.equal(h.body.origin, 'simulated');
  assert.ok(h.body.slots.length >= 1 && h.body.slots.length <= 5);
  assert.equal(h.body.slots[0].expectedPax, 9.5);
  assert.equal(h.body.slots[0].lineId, line.id);
  assert.deepEqual(h.body.slots.map((s) => s.expectedPax), [...h.body.slots.map((s) => s.expectedPax)].sort((a, b) => b - a));
  // Une prévision trop ancienne n'est plus proposée.
  await api.db.query(`UPDATE forecasts SET computed_at = now() - interval '48 hours'`);
  assert.deepEqual((await hotspots()).body, { available: false });
});

test('BF6-US03 — accès : prévision réservée à l’administrateur, créneaux aux chauffeurs', async () => {
  const client = await api.account('client');
  assert.equal((await api.req('GET', '/forecasts', { token: client.token })).status, 403);
  assert.equal((await api.req('POST', '/forecasts/compute', { token: driver.token, body: {} })).status, 403);
  assert.equal((await api.req('GET', '/hotspots', { token: client.token })).status, 403);
  assert.equal((await api.req('GET', '/hotspots')).status, 401);
  assert.equal((await compute({ horizonHours: 500 })).status, 400);
});
