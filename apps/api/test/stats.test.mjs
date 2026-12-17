// BF6-US01, BF6-RG01, BF6-RG02 et T10 : statistiques de demande, isolation du simulé.
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { startApi } from './http.mjs';
import { LON, openTaxi, publishedLine } from './fixtures.mjs';

let api, admin, line;
before(async () => {
  api = await startApi();
  admin = await api.account('admin');
  line = await publishedLine(api, admin);
});
after(() => api.close());

const request = (client, ride, partySize, commandId = randomUUID()) =>
  api.req('POST', '/bookings', {
    token: client.token,
    body: {
      commandId, rideId: ride.id, partySize,
      pickup: { lon: LON, lat: 33.98 }, dropoff: { lon: LON, lat: 33.96 },
    },
  });
const act = (who, action, id) => api.req('POST', `/bookings/${id}/${action}`, { token: who.token, body: { commandId: randomUUID() } });
const stats = (query = '') => api.req('GET', `/stats/demand?lineId=${line.id}${query}`, { token: admin.token });

test('T10 — demandes de 1, 2 et 3 places, la dernière retransmise : 3 demandes, 6 passagers demandés', async () => {
  const { driver, ride } = await openTaxi(api, admin, line, { capacity: 6 });
  const clients = [await api.account('client'), await api.account('client'), await api.account('client')];
  const created = [];
  created.push(await request(clients[0], ride, 1));
  created.push(await request(clients[1], ride, 2));
  const retransmitted = randomUUID();
  created.push(await request(clients[2], ride, 3, retransmitted));
  const again = await request(clients[2], ride, 3, retransmitted);
  assert.deepEqual(created.map((r) => r.status), [201, 201, 201]);
  assert.equal(again.body.id, created[2].body.id, 'la retransmission renvoie la même demande');

  const s = await stats();
  assert.equal(s.status, 200);
  assert.deepEqual(s.body.total, { requests: 3, passengersRequested: 6, seatsAccepted: 0, passengersTransported: 0 });

  // Le chauffeur accepte les deux premières ; seule la première est transportée.
  await act(driver, 'accept', created[0].body.id);
  await act(driver, 'accept', created[1].body.id);
  for (const step of ['approach', 'board', 'drop']) await act(driver, step, created[0].body.id);
  const after = await stats();
  assert.deepEqual(after.body.total, { requests: 3, passengersRequested: 6, seatsAccepted: 3, passengersTransported: 1 });
  assert.equal(after.body.rows.length, 1, 'un seul créneau horaire');
  assert.equal(after.body.rows[0].lineId, line.id);
  assert.equal(after.body.timeZone, 'Africa/Casablanca');
});

test('BF6-RG02 — le simulé est isolé : ni demandé, ni compté avec le réel', async () => {
  const simLine = await publishedLine(api, admin);
  const real = await openTaxi(api, admin, simLine, { capacity: 4 });
  const sim = await openTaxi(api, admin, simLine, { capacity: 4 });
  await api.db.query('UPDATE rides SET is_simulated = true WHERE id = $1', [sim.ride.id]);
  const realClient = await api.account('client');
  const simClient = await api.account('client');
  await api.db.query('UPDATE users SET is_simulated = true WHERE id = $1', [simClient.id]);

  assert.equal((await request(realClient, sim.ride, 1)).status, 409, 'un vrai client ne réserve pas une course simulée');
  assert.equal((await request(simClient, real.ride, 1)).status, 409, 'un client simulé ne réserve pas une vraie course');
  assert.equal((await request(realClient, real.ride, 2)).status, 201);
  assert.equal((await request(simClient, sim.ride, 3)).status, 201);

  const q = (source) => api.req('GET', `/stats/demand?lineId=${simLine.id}&source=${source}`, { token: admin.token });
  assert.equal((await q('real')).body.total.passengersRequested, 2);
  assert.equal((await q('simulated')).body.total.passengersRequested, 3);
  assert.equal((await q('all')).body.total.passengersRequested, 5);
  const byDefault = await api.req('GET', `/stats/demand?lineId=${simLine.id}`, { token: admin.token });
  assert.equal(byDefault.body.source, 'real');
  assert.equal(byDefault.body.total.passengersRequested, 2);

  // La recherche d'un vrai client ne montre jamais le simulé.
  const search = await api.req('POST', '/rides/search', {
    token: realClient.token,
    body: { cityId: simLine.cityId, pickup: { lon: LON, lat: 33.98 }, dropoff: { lon: LON, lat: 33.96 }, partySize: 1 },
  });
  assert.ok(search.body.every((t) => t.rideId !== sim.ride.id));
});

test('BF6-US01 — filtres ville, ligne et période ; réservé à l’administrateur', async () => {
  const empty = await api.req('GET', `/stats/demand?lineId=${line.id}&from=2020-01-01T00:00:00Z&to=2020-01-02T00:00:00Z`, { token: admin.token });
  assert.deepEqual(empty.body.rows, []);
  assert.equal(empty.body.total.requests, 0);
  const cityOnly = await api.req('GET', `/stats/demand?cityId=${line.cityId}`, { token: admin.token });
  assert.equal(cityOnly.status, 200);
  assert.ok(cityOnly.body.total.requests >= 3);

  const client = await api.account('client');
  assert.equal((await api.req('GET', '/stats/demand', { token: client.token })).status, 403);
  assert.equal((await api.req('GET', '/stats/demand')).status, 401);
  assert.equal((await api.req('GET', '/stats/demand?source=autre', { token: admin.token })).status, 400);
});
