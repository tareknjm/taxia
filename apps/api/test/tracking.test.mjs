// BF4 : approche, montée, dépose, suivi en direct, reconnexion et reprise des notifications.
import test, { after, afterEach, before } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { setTimeout as sleep } from 'node:timers/promises';
import { io } from 'socket.io-client';
import { startApi } from './http.mjs';
import { LON, openTaxi, publishedLine, sendPosition } from './fixtures.mjs';

let api, admin, line, url;
const sockets = new Set();
before(async () => {
  api = await startApi();
  url = await api.listen();
  admin = await api.account('admin');
  line = await publishedLine(api, admin);
});
afterEach(() => { for (const s of sockets) s.close(); sockets.clear(); });
after(() => api.close());

/** Application simulée : garde tout ce qu'elle reçoit et accuse réception. */
function connect(user) {
  const socket = io(url, { auth: { token: user.token }, transports: ['websocket'], reconnection: false });
  sockets.add(socket);
  const got = { sync: [], taxi: [], notification: [], error: null };
  for (const name of ['sync', 'taxi', 'notification'])
    socket.on(name, (message, ack) => { got[name].push(message); ack?.(); });
  socket.on('connect_error', (e) => { got.error = e.message; });
  return { socket, got };
}
async function until(condition, what, ms = 5000) {
  const end = Date.now() + ms;
  for (;;) {
    const value = await condition();
    if (value) return value;
    assert.ok(Date.now() < end, `délai dépassé : ${what}`);
    await sleep(20);
  }
}
const act = (who, action, id, commandId = randomUUID()) =>
  api.req('POST', `/bookings/${id}/${action}`, { token: who.token, body: { commandId } });
const seats = async (driver) => {
  const { body } = await api.req('GET', '/rides/current', { token: driver.token });
  return [body.committedSeats, body.onboardSeats, body.freeSeats];
};
async function booked(taxi, partySize = 2) {
  const client = await api.account('client');
  const r = await api.req('POST', '/bookings', {
    token: client.token,
    body: {
      commandId: randomUUID(), rideId: taxi.ride.id, partySize,
      pickup: { lon: LON, lat: 33.98 }, dropoff: { lon: LON, lat: 33.96 },
    },
  });
  assert.equal(r.status, 201);
  return { client, id: r.body.id };
}

test('BF4-US02 à US04 — approche, montée et dépose : soldes exacts à chaque étape', async () => {
  const taxi = await openTaxi(api, admin, line);
  const { id } = await booked(taxi);
  const step = async (action) => [(await act(taxi.driver, action, id)).body.state, ...(await seats(taxi.driver))];
  assert.deepEqual(await step('accept'), ['accepted', 2, 0, 2]);
  assert.equal((await act(taxi.driver, 'board', id)).body.message, 'state_accepted', 'pas de montée sans approche');
  assert.deepEqual(await step('approach'), ['approaching', 2, 0, 2]);
  assert.deepEqual(await step('board'), ['on_board', 0, 2, 2], 'le solde libre ne bouge pas');
  assert.deepEqual(await step('drop'), ['dropped', 0, 0, 4]);
});

test('T08 — dépose renvoyée par l’API : deux sièges libérés une seule fois', async () => {
  const taxi = await openTaxi(api, admin, line);
  const { id } = await booked(taxi);
  for (const a of ['accept', 'approach', 'board']) await act(taxi.driver, a, id);
  const commandId = randomUUID();
  const first = await act(taxi.driver, 'drop', id, commandId);
  assert.deepEqual(await act(taxi.driver, 'drop', id, commandId), first);
  assert.deepEqual(await seats(taxi.driver), [0, 0, 4]);
});

test('T06 — annulation et montée simultanées depuis En approche', async () => {
  const taxi = await openTaxi(api, admin, line);
  const { client, id } = await booked(taxi);
  for (const a of ['accept', 'approach']) await act(taxi.driver, a, id);
  const [cancel, board] = await Promise.all([act(client, 'cancel', id), act(taxi.driver, 'board', id)]);
  assert.deepEqual([cancel.status, board.status].sort(), [200, 409]);
  assert.deepEqual(await seats(taxi.driver), board.status === 200 ? [0, 2, 2] : [0, 0, 4]);
});

test('Une connexion sans session valide est refusée', async () => {
  for (const [token, message] of [[undefined, 'session_required'], ['faux', 'session_expired']]) {
    const { got } = connect({ token });
    assert.equal(await until(() => got.error, 'refus'), message);
  }
});

test('BF4-RG01 — position exacte après acceptation, jusqu’à la montée, pour ce client seulement', async () => {
  const taxi = await openTaxi(api, admin, line);
  const { client, id } = await booked(taxi);
  const pending = await booked(taxi, 1);
  const outsider = await api.account('client');
  const [a, b, c] = [connect(client), connect(pending.client), connect(outsider)];
  await until(() => a.got.sync[0] && b.got.sync[0] && c.got.sync[0], 'sync');
  assert.equal(a.got.sync[0].taxi, null, 'rien avant acceptation');

  await act(taxi.driver, 'accept', id);
  await until(() => a.got.notification.some((n) => n.event === 'booking.accepted'), 'acceptation');
  await sendPosition(api, taxi.driver, taxi.ride.id, 2, 33.98876);
  const seen = await until(() => a.got.taxi.at(-1), 'position');
  assert.deepEqual([seen.lat, seen.seq, seen.stale], [33.98876, 2, false]);
  assert.ok(seen.etaSec > 0 && seen.plate);

  await act(taxi.driver, 'approach', id);
  await act(taxi.driver, 'board', id);
  const before = a.got.taxi.length;
  await sendPosition(api, taxi.driver, taxi.ride.id, 3, 33.979);
  await sleep(400);
  assert.equal(a.got.taxi.length, before, 'suivi coupé à la montée');
  assert.equal((await api.req('GET', '/tracking', { token: client.token })).status, 404);
  assert.equal(b.got.taxi.length + c.got.taxi.length, 0, 'ni le client en attente, ni un tiers');
});

test('T07 — coupure puis reconnexion : dernière position datée, aucun recul', async () => {
  const taxi = await openTaxi(api, admin, line);
  const { client, id } = await booked(taxi);
  await act(taxi.driver, 'accept', id);
  const first = connect(client);
  await until(() => first.got.sync[0], 'sync');
  first.socket.close();

  await sendPosition(api, taxi.driver, taxi.ride.id, 5, 33.985);
  await sendPosition(api, taxi.driver, taxi.ride.id, 4, 33.988); // arrivée en retard
  await act(taxi.driver, 'approach', id);

  const again = connect(client);
  const sync = await until(() => again.got.sync[0], 'resynchronisation');
  assert.deepEqual([sync.booking.state, sync.taxi.seq, sync.taxi.lat], ['approaching', 5, 33.985]);
  assert.ok(sync.taxi.measuredAt && sync.taxi.ageSec <= 2);
  assert.ok(sync.missed.some((n) => n.event === 'booking.approaching'), 'notification manquée');
});

test('BF4-US01 — une position ancienne est signalée avec son âge', async () => {
  const taxi = await openTaxi(api, admin, line);
  const { client, id } = await booked(taxi);
  await act(taxi.driver, 'accept', id);
  await api.db.query(`UPDATE rides SET last_position_at = now() - interval '45 seconds' WHERE id = $1`, [taxi.ride.id]);
  const { body } = await api.req('GET', '/tracking', { token: client.token });
  assert.equal(body.stale, true);
  assert.ok(Math.abs(body.ageSec - 45) <= 1);
});

test('Le chauffeur connecté reçoit la demande aussitôt, et son état à la connexion', async () => {
  const taxi = await openTaxi(api, admin, line);
  const d = connect(taxi.driver);
  const sync = await until(() => d.got.sync[0], 'sync');
  assert.deepEqual([sync.ride.id, sync.bookings], [taxi.ride.id, []]);
  const { id } = await booked(taxi);
  const n = await until(() => d.got.notification[0], 'demande');
  assert.deepEqual([n.event, n.payload.bookingId, n.payload.partySize], ['booking.pending', id, 2]);
  const delivered = async () =>
    (await api.db.query('SELECT delivered FROM notifications WHERE id = $1', [n.id])).rows[0].delivered;
  await until(delivered, 'accusé de réception enregistré');
});

test('T11 — push en panne : la décision persiste, la reprise n’engage aucun siège de plus', async () => {
  const taxi = await openTaxi(api, admin, line);
  const { client, id } = await booked(taxi);
  api.push.send = async () => { throw new Error('service coupé'); };
  await act(taxi.driver, 'accept', id);
  const row = async () =>
    (await api.db.query(
      `SELECT attempts, delivered FROM notifications WHERE user_id = $1 AND event = 'booking.accepted'`, [client.id])).rows[0];
  await until(async () => (await row()).attempts >= 1, 'première tentative', 8000);
  assert.equal((await row()).delivered, false);

  const { got } = connect(client);
  const sync = await until(() => got.sync[0], 'sync');
  assert.equal(sync.booking.state, 'accepted');
  assert.ok(sync.missed.some((n) => n.event === 'booking.accepted'));
  await until(async () => (await row()).delivered, 'remise par la reconnexion');
  assert.deepEqual(await seats(taxi.driver), [2, 0, 2]);
});

test('La connexion d’écoute coupée se rétablit seule', async () => {
  const taxi = await openTaxi(api, admin, line);
  const { client, id } = await booked(taxi);
  await act(taxi.driver, 'accept', id);
  const { got } = connect(client);
  await until(() => got.sync[0], 'sync');
  const { rows } = await api.db.query(
    'SELECT pg_terminate_backend(pid) AS ok FROM pg_stat_activity WHERE application_name = $1', [`taxi-listen-${process.pid}`]);
  assert.deepEqual(rows, [{ ok: true }]);
  let seq = 1;
  await until(async () => {
    await sendPosition(api, taxi.driver, taxi.ride.id, ++seq, 33.989);
    await sleep(100);
    return got.taxi.length;
  }, 'positions de nouveau diffusées');
});

test('Latence — 95 % des positions reçues en moins de 3 s (réseau local)', async () => {
  const taxi = await openTaxi(api, admin, line);
  const { client, id } = await booked(taxi);
  await act(taxi.driver, 'accept', id);
  const { socket, got } = connect(client);
  await until(() => got.sync[0], 'sync');
  const delays = [];
  socket.on('taxi', (t) => delays.push(Date.now() - new Date(t.measuredAt)));
  for (let i = 0; i < 100; i++) await sendPosition(api, taxi.driver, taxi.ride.id, i + 2, 33.99 - i * 1e-5);
  await until(() => got.taxi.at(-1)?.seq === 101, 'dernière position');
  delays.sort((x, y) => x - y);
  const p95 = delays[Math.floor(delays.length * 0.95)];
  console.log(`latence p95 = ${p95} ms sur ${delays.length} messages`);
  assert.ok(p95 < 3000);
});

test('T12 — parcours complet avec la note, puis clôture et taxi invisible', async () => {
  const taxi = await openTaxi(api, admin, line);
  const { client, id } = await booked(taxi);
  for (const a of ['accept', 'approach', 'board', 'drop']) assert.equal((await act(taxi.driver, a, id)).status, 200);
  assert.deepEqual(await seats(taxi.driver), [0, 0, 4]);
  const review = await api.req('POST', `/bookings/${id}/review`, { token: client.token, body: { rating: 5 } });
  assert.equal(review.status, 201);
  const closed = await api.req('POST', `/rides/${taxi.ride.id}/close`, { token: taxi.driver.token });
  assert.equal(closed.body.state, 'closed');
  assert.equal((await api.req('GET', `/bookings/${id}`, { token: client.token })).body.state, 'dropped');
  const found = await api.req('POST', '/rides/search', {
    token: client.token,
    body: { cityId: line.cityId, pickup: { lon: LON, lat: 33.98 }, dropoff: { lon: LON, lat: 33.96 }, partySize: 1 },
  });
  assert.ok(!found.body.some((r) => r.rideId === taxi.ride.id));
});
