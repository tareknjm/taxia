// BF3 par l'API : demande, décision, annulation, expiration.
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { setTimeout as sleep } from 'node:timers/promises';
import { startApi } from './http.mjs';
import { LON, openTaxi, publishedLine, sendPosition } from './fixtures.mjs';

let api, admin, line;
before(async () => {
  api = await startApi();
  admin = await api.account('admin');
  line = await publishedLine(api, admin);
});
after(() => api.close());

const request = (client, ride, partySize = 2, over = {}) =>
  api.req('POST', '/bookings', {
    token: client.token,
    body: {
      commandId: randomUUID(), rideId: ride.id, partySize,
      pickup: { lon: LON, lat: 33.98 }, dropoff: { lon: LON, lat: 33.96 }, ...over,
    },
  });
const act = (who, action, id, commandId = randomUUID()) =>
  api.req('POST', `/bookings/${id}/${action}`, { token: who.token, body: { commandId } });
const read = (who, id) => api.req('GET', `/bookings/${id}`, { token: who.token });
const seats = async (driver) => {
  const { body } = await api.req('GET', '/rides/current', { token: driver.token });
  return [body.committedSeats, body.onboardSeats, body.freeSeats];
};
const expire = (id) =>
  api.db.query(`UPDATE bookings SET expires_at = now() - interval '1 second' WHERE id = $1`, [id]);
const events = async (user, id) =>
  (await api.db.query(`SELECT event FROM notifications WHERE user_id = $1 AND payload->>'bookingId' = $2 ORDER BY created_at`, [user.id, id]))
    .rows.map((r) => r.event);

test('BF3-US01 — référence et échéance de 30 s ; aucune place engagée avant la décision', async () => {
  const { driver, ride } = await openTaxi(api, admin, line);
  const client = await api.account('client');
  const r = await request(client, ride);
  assert.equal(r.status, 201);
  assert.match(r.body.reference, /^GT-\d{6,}$/);
  assert.equal(r.body.state, 'pending');
  assert.ok(r.body.secondsLeft >= 28 && r.body.secondsLeft <= 30, `${r.body.secondsLeft} s`);
  assert.deepEqual(await seats(driver), [0, 0, 4]);
  const incoming = await api.req('GET', '/bookings/incoming', { token: driver.token });
  assert.deepEqual(incoming.body.map((b) => [b.id, b.partySize, b.pickup.lat]), [[r.body.id, 2, 33.98]]);
});

test('BF3-US01 — double appui simultané : une seule demande, comptée une fois', async () => {
  const { ride } = await openTaxi(api, admin, line);
  const client = await api.account('client');
  const commandId = randomUUID();
  const res = await Promise.all([1, 2, 3].map(() => request(client, ride, 2, { commandId })));
  assert.deepEqual(res.map((r) => r.status), [201, 201, 201]);
  assert.equal(new Set(res.map((r) => r.body.reference)).size, 1);
  const { rows } = await api.db.query(
    `SELECT (SELECT count(*)::int FROM bookings WHERE client_id = $1) AS bookings,
            (SELECT count(*)::int FROM demand_events WHERE command_id = $2) AS demands`, [client.id, commandId]);
  assert.deepEqual(rows[0], { bookings: 1, demands: 1 });
});

test('Un client n’a qu’une réservation en cours, même par deux demandes simultanées', async () => {
  const { ride } = await openTaxi(api, admin, line);
  const other = await openTaxi(api, admin, line);
  const client = await api.account('client');
  const res = await Promise.all([request(client, ride), request(client, other.ride)]);
  assert.deepEqual(res.map((r) => r.status).sort(), [201, 409]);
  assert.equal(res.find((r) => r.status === 409).body.message, 'active_booking_exists');
});

test('T04 — deux groupes de 2 pour les 2 dernières places, acceptés en même temps', async () => {
  const { driver, ride } = await openTaxi(api, admin, line, { capacity: 2 });
  const clients = [await api.account('client'), await api.account('client')];
  const ids = [];
  for (const c of clients) ids.push((await request(c, ride)).body.id);
  const res = await Promise.all(ids.map((id) => act(driver, 'accept', id)));
  assert.deepEqual(res.map((r) => r.status).sort(), [200, 409]);
  const loser = res.findIndex((r) => r.status === 409);
  assert.equal(res[loser].body.message, 'places_indisponibles');
  const b = (await read(clients[loser], ids[loser])).body;
  assert.deepEqual([b.state, b.refusalReason], ['refused', 'places_indisponibles']);
  assert.deepEqual(await seats(driver), [2, 0, 0]);
});

test('T05 — acceptation tardive rejetée, même réponse au rejeu, aucune place engagée', async () => {
  const { driver, ride } = await openTaxi(api, admin, line);
  const client = await api.account('client');
  const { id } = (await request(client, ride)).body;
  await expire(id);
  const commandId = randomUUID();
  const first = await act(driver, 'accept', id, commandId);
  assert.deepEqual([first.status, first.body.message], [409, 'expired']);
  assert.deepEqual(await act(driver, 'accept', id, commandId), first);
  assert.deepEqual(await seats(driver), [0, 0, 4]);
});

test('BF3-US04 — sans réponse, la demande expire seule et les deux parties sont prévenues', async () => {
  const { driver, ride } = await openTaxi(api, admin, line);
  const client = await api.account('client');
  const { id } = (await request(client, ride)).body;
  await expire(id);
  assert.equal((await read(client, id)).body.state, 'expired', 'visible avant même le balayage');
  const stored = async () => (await api.db.query('SELECT state FROM bookings WHERE id = $1', [id])).rows[0].state;
  for (let i = 0; i < 50 && (await stored()) !== 'expired'; i++) await sleep(100);
  assert.equal(await stored(), 'expired');
  assert.deepEqual(await events(client, id), ['booking.expired']);
  assert.deepEqual(await events(driver, id), ['booking.pending', 'booking.expired']);
  assert.equal((await request(client, ride)).status, 201, 'le client peut redemander');
});

test('BF3-US02 — le chauffeur refuse : le client voit le motif et peut redemander', async () => {
  const { driver, ride } = await openTaxi(api, admin, line);
  const client = await api.account('client');
  const { id } = (await request(client, ride)).body;
  assert.equal((await act(driver, 'refuse', id)).body.state, 'refused');
  assert.equal((await read(client, id)).body.refusalReason, 'refus_chauffeur');
  assert.equal((await act(driver, 'accept', id)).body.message, 'state_refused');
  assert.equal((await request(client, ride)).status, 201);
});

test('BF3-US03 — annulation : places libérées une seule fois, chauffeur informé', async () => {
  const { driver, ride } = await openTaxi(api, admin, line);
  const client = await api.account('client');
  const { id } = (await request(client, ride)).body;
  await act(driver, 'accept', id);
  assert.deepEqual(await seats(driver), [2, 0, 2]);
  const commandId = randomUUID();
  const res = await Promise.all([1, 2].map(() => act(client, 'cancel', id, commandId)));
  assert.deepEqual(res.map((r) => r.status), [200, 200]);
  assert.equal((await act(client, 'cancel', id)).body.message, 'state_cancelled');
  assert.deepEqual(await seats(driver), [0, 0, 4]);
  assert.deepEqual(await events(driver, id), ['booking.pending', 'booking.cancelled']);
});

test('Acceptation et annulation simultanées : le solde reste exact', async () => {
  const { driver, ride } = await openTaxi(api, admin, line);
  const client = await api.account('client');
  const { id } = (await request(client, ride)).body;
  await Promise.all([act(driver, 'accept', id), act(client, 'cancel', id)]);
  // L'annulation est admise avant comme après l'acceptation : elle l'emporte toujours.
  assert.equal((await read(client, id)).body.state, 'cancelled');
  assert.deepEqual(await seats(driver), [0, 0, 4]);
});

test('Les filtres de la recherche sont revérifiés à la demande', async () => {
  const { driver, ride } = await openTaxi(api, admin, line, { capacity: 2 });
  const client = await api.account('client');
  const refused = async (r, why) =>
    assert.deepEqual([r.status, r.body.message], [409, 'ride_not_available'], why);
  await refused(await request(client, ride, 3), 'trop de passagers');
  await sendPosition(api, driver, ride.id, 2, 33.975);
  await refused(await request(client, ride), 'taxi déjà passé');
  await api.req('POST', `/rides/${ride.id}/close`, { token: driver.token });
  await refused(await request(client, ride), 'course clôturée');
  await refused(await request(client, { id: randomUUID() }), 'course inconnue');
});

test('Droits : ni lecture, ni décision, ni annulation sur la réservation d’autrui', async () => {
  const { driver, ride } = await openTaxi(api, admin, line);
  const other = await openTaxi(api, admin, line);
  const [client, stranger] = [await api.account('client'), await api.account('client')];
  const { id } = (await request(client, ride)).body;
  assert.equal((await read(stranger, id)).status, 404);
  assert.equal((await read(other.driver, id)).status, 404);
  assert.equal((await act(other.driver, 'accept', id)).status, 404);
  assert.equal((await act(stranger, 'cancel', id)).status, 404);
  assert.equal((await act(client, 'accept', id)).status, 403, 'un client ne décide pas');
  assert.equal((await read(driver, id)).body.state, 'pending');
});

test('Un identifiant de commande ne peut pas resservir pour autre chose', async () => {
  const { driver, ride } = await openTaxi(api, admin, line);
  const [a, b] = [await api.account('client'), await api.account('client')];
  const first = (await request(a, ride, 1)).body;
  const second = (await request(b, ride, 1)).body;
  const commandId = randomUUID();
  assert.equal((await act(driver, 'accept', first.id, commandId)).status, 200);
  assert.equal((await act(driver, 'accept', second.id, commandId)).body.message, 'command_reused');
  assert.equal((await read(b, second.id)).body.state, 'pending');
});
