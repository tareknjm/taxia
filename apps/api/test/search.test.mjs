import test, { after, before, beforeEach } from 'node:test';
import assert from 'node:assert/strict';
import { startApi } from './http.mjs';
import { east, LON, openTaxi, publishedLine, sendPosition } from './fixtures.mjs';

let api, admin, client, line;
before(async () => {
  api = await startApi();
  admin = await api.account('admin');
  client = await api.account('client');
});
beforeEach(async () => { line = await publishedLine(api, admin); }); // une ville neuve par test
after(() => api.close());

const at = (lat, lon = LON) => ({ lon, lat });
const search = async (over = {}) =>
  (await api.req('POST', '/rides/search', {
    token: client.token,
    body: { cityId: line.cityId, pickup: at(33.98), dropoff: at(33.96), partySize: 2, ...over },
  })).body;

test('T02 — A devant le taxi, B derrière, C hors corridor : seul A est éligible', async () => {
  const { ride } = await openTaxi(api, admin, line, { lat: 33.985 });
  const [found, ...rest] = await search({ pickup: at(33.98) });
  assert.equal(found.rideId, ride.id);
  assert.equal(rest.length, 0);
  assert.equal(found.kind, 'direct');
  assert.deepEqual(await search({ pickup: at(33.986) }), [], 'B derrière, pourtant à 110 m');
  assert.deepEqual(await search({ pickup: at(33.98, east(230)) }), [], 'C à 230 m');
  assert.equal((await search({ pickup: at(33.98, east(180)) })).length, 1, 'à 180 m, dans le corridor');
});

test('Sens inverse : une dépose située avant la montée est écartée', async () => {
  await openTaxi(api, admin, line);
  assert.deepEqual(await search({ pickup: at(33.96), dropoff: at(33.98) }), []);
});

test('BF2-US01 — quatre places déclarées : visible jusqu’à 4 personnes, pas 5', async () => {
  await openTaxi(api, admin, line, { capacity: 4 });
  assert.equal((await search({ partySize: 4 })).length, 1);
  assert.equal((await search({ partySize: 5 })).length, 0);
});

test('T03 — trajets croisés : 110 s accepté, 130 s écarté pour un plafond de 120 s', async () => {
  await openTaxi(api, admin, line);
  // détour = 2 × distance × 1,3 ÷ 25 km/h
  const metres = (s) => (s * (25 / 3.6)) / 2.6;
  const [c] = await search({ dropoff: at(33.96, east(metres(110))) });
  assert.equal(c.kind, 'crossed');
  assert.ok(Math.abs(c.detourSec - 110) <= 1, `détour ${c.detourSec}`);
  assert.deepEqual(await search({ dropoff: at(33.96, east(metres(130))) }), []);
});

test('BF2-RG03 — position absente ou périmée (plus de 20 s) : taxi invisible', async () => {
  const { driver, ride } = await openTaxi(api, admin, line);
  await api.db.query(`UPDATE rides SET last_position_at = now() - interval '21 seconds' WHERE id = $1`, [ride.id]);
  assert.deepEqual(await search(), []);
  await sendPosition(api, driver, ride.id, 2, 33.99);
  assert.equal((await search()).length, 1, 'réapparaît avec une position fraîche');
});

test('BF2-US04 — tri par temps d’arrivée, note vide pour un nouveau chauffeur', async () => {
  const far = await openTaxi(api, admin, line, { lat: 33.998 });
  const near = await openTaxi(api, admin, line, { lat: 33.982 });
  const res = await search();
  assert.deepEqual(res.map((r) => r.rideId), [near.ride.id, far.ride.id]);
  // 0,002° de latitude ≈ 222 m, soit 32 s à 25 km/h
  assert.ok(Math.abs(res[0].etaSec - 32) <= 1, `eta ${res[0].etaSec}`);
  assert.deepEqual([res[0].rating, res[0].ratingCount], [null, 0]);
});

test('Course clôturée ou chauffeur suspendu : absents de la recherche', async () => {
  const a = await openTaxi(api, admin, line);
  const b = await openTaxi(api, admin, line);
  await api.req('POST', `/rides/${a.ride.id}/close`, { token: a.driver.token });
  await api.db.query(`UPDATE users SET state = 'suspended' WHERE id = $1`, [b.driver.id]);
  assert.deepEqual(await search(), []);
});

test('La recherche ne livre qu’une position approchée et est réservée aux clients', async () => {
  const { driver, ride } = await openTaxi(api, admin, line);
  await sendPosition(api, driver, ride.id, 2, 33.98876);
  assert.deepEqual((await search())[0].position, { lon: -6.85, lat: 33.989 });
  assert.equal((await api.req('POST', '/rides/search', { token: driver.token, body: {} })).status, 403);
});
