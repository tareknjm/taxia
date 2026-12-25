// Règles intra-ville : passagers de la rue, client absent, départ à la station, demi-tour (docs/TRAJETS.md).
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { startApi, uid } from './http.mjs';
import { LON, openTaxi, publishedLine, sendPosition } from './fixtures.mjs';

let api, admin;
before(async () => {
  api = await startApi();
  admin = await api.account('admin');
});
after(() => api.close());

const at = (lat) => ({ lon: LON, lat });
const setup = async (opts) => {
  const line = await publishedLine(api, admin); // une ville neuve par test
  return { line, client: await api.account('client'), ...(await openTaxi(api, admin, line, opts)) };
};
const request = (client, ride, partySize = 2, over = {}) =>
  api.req('POST', '/bookings', {
    token: client.token,
    body: { commandId: randomUUID(), rideId: ride.id, partySize, pickup: at(33.98), dropoff: at(33.96), ...over },
  });
const act = (who, action, id, body = {}) =>
  api.req('POST', `/bookings/${id}/${action}`, { token: who.token, body: { commandId: randomUUID(), ...body } });
const read = async (who, id) => (await api.req('GET', `/bookings/${id}`, { token: who.token })).body;
const current = async (driver) => (await api.req('GET', '/rides/current', { token: driver.token })).body;
const walkIns = (driver, ride, count) =>
  api.req('PUT', `/rides/${ride.id}/walk-ins`, { token: driver.token, body: { count } });
const turnBack = (driver, ride) => api.req('POST', `/rides/${ride.id}/turn-back`, { token: driver.token });
const search = async (client, line, over = {}) =>
  (await api.req('POST', '/rides/search', {
    token: client.token,
    body: { cityId: line.cityId, pickup: at(33.98), dropoff: at(33.96), partySize: 1, ...over },
  })).body;
const events = async (user, id) =>
  (await api.db.query(`SELECT event FROM notifications WHERE user_id = $1 AND payload->>'bookingId' = $2 ORDER BY created_at`, [user.id, id]))
    .rows.map((r) => r.event);
const accepted = async (opts) => {
  const s = await setup(opts);
  const { id } = (await request(s.client, s.ride)).body;
  assert.equal((await act(s.driver, 'accept', id)).status, 200);
  return { ...s, id };
};
const waited = (id, s) =>
  api.db.query(`UPDATE bookings SET arrived_at = now() - make_interval(secs => $2) WHERE id = $1`, [id, s]);

// ───────────── Passagers de la rue ─────────────
test('Rue — les places prises sans l’app ne sont plus proposées, puis le redeviennent', async () => {
  const { driver, ride, client, line } = await setup({ capacity: 4 });
  const r = await walkIns(driver, ride, 3);
  assert.deepEqual([r.status, r.body.walkInSeats, r.body.freeSeats], [200, 3, 1]);
  assert.deepEqual(await search(client, line, { partySize: 2 }), []);
  assert.equal((await search(client, line))[0].freeSeats, 1);
  assert.equal((await request(client, ride, 2)).body.message, 'ride_not_available');
  assert.equal((await walkIns(driver, ride, 3)).body.walkInSeats, 3, 'même valeur renvoyée : sans effet');
  await walkIns(driver, ride, 0);
  assert.equal((await search(client, line, { partySize: 4 })).length, 1);
});

test('Rue — jamais plus que les places restantes, ni par un autre chauffeur, ni après la clôture', async () => {
  const { driver, ride } = await accepted({ capacity: 4 }); // 2 places engagées
  assert.equal((await walkIns(driver, ride, 3)).body.message, 'places_indisponibles');
  assert.equal((await walkIns(driver, ride, 2)).body.freeSeats, 0);
  assert.equal((await walkIns(driver, ride, -1)).status, 400);
  const other = await setup();
  assert.equal((await walkIns(other.driver, ride, 1)).status, 404);
  await api.req('POST', `/rides/${other.ride.id}/close`, { token: other.driver.token });
  assert.equal((await walkIns(other.driver, other.ride, 1)).body.message, 'ride_closed');
});

test('Rue — montée dans la rue et acceptation simultanées : jamais de dépassement', async () => {
  for (let i = 0; i < 5; i++) {
    const { driver, ride, client } = await setup({ capacity: 2 });
    const { id } = (await request(client, ride)).body;
    const res = await Promise.all([act(driver, 'accept', id), walkIns(driver, ride, 1)]);
    assert.equal(res.filter((r) => r.status === 200).length, 1);
    const c = await current(driver);
    assert.ok(c.committedSeats + c.onboardSeats + c.walkInSeats <= c.capacity);
  }
});

// ───────────── Client absent, annulation du chauffeur ─────────────
test('Absent — refusé avant l’arrivée du taxi, puis avant la fin de l’attente, puis places rendues', async () => {
  const { driver, ride, client, id } = await accepted(); // taxi à 1,1 km de la montée
  assert.equal((await act(driver, 'no_show', id)).body.message, 'taxi_not_arrived');
  const moved = await sendPosition(api, driver, ride.id, 2, 33.9805);
  assert.equal(moved.body.bookingsChanged, true);
  const b = await read(client, id);
  assert.ok(b.waitLeft >= 118 && b.waitLeft <= 120, `${b.waitLeft} s`);
  assert.equal((await act(driver, 'no_show', id)).body.message, 'wait_not_over');
  await waited(id, 121);
  assert.equal((await read(driver, id)).waitLeft, 0);
  assert.equal((await act(driver, 'no_show', id)).body.state, 'no_show');
  const c = await current(driver);
  assert.deepEqual([c.committedSeats, c.freeSeats], [0, 4]);
  assert.deepEqual(await events(client, id), ['booking.accepted', 'booking.arrived', 'booking.no_show']);
  assert.equal((await request(client, ride, 1, { pickup: at(33.975) })).status, 201, 'il peut redemander');
});

test('Absent — l’arrivée est annoncée une fois ; repartir loin remet l’attente à zéro', async () => {
  const { driver, ride, client, id } = await accepted();
  await act(driver, 'approach', id);
  await sendPosition(api, driver, ride.id, 2, 33.9805); // 55 m
  assert.equal((await sendPosition(api, driver, ride.id, 3, 33.9801)).body.bookingsChanged, false);
  await sendPosition(api, driver, ride.id, 4, 33.9788); // 133 m après : encore sur place
  assert.notEqual((await read(client, id)).waitLeft, null);
  assert.deepEqual((await events(client, id)).filter((e) => e === 'booking.arrived').length, 1);
  await waited(id, 300);
  await sendPosition(api, driver, ride.id, 5, 33.977); // 333 m après : il n'attend plus
  assert.equal((await read(client, id)).waitLeft, null);
  assert.equal((await act(driver, 'no_show', id)).body.message, 'taxi_not_arrived');
});

test('Absent — ni pour un groupe à bord, ni par le client ou un autre chauffeur', async () => {
  const { driver, ride, client, id } = await accepted();
  await sendPosition(api, driver, ride.id, 2, 33.98);
  await waited(id, 121);
  assert.equal((await act(client, 'no_show', id)).status, 403);
  assert.equal((await act((await setup()).driver, 'no_show', id)).status, 404);
  await act(driver, 'approach', id);
  await act(driver, 'board', id);
  assert.equal((await act(driver, 'no_show', id)).body.message, 'state_on_board');
});

test('Absent et montée simultanés : une seule issue, places exactes', async () => {
  const { driver, ride, id } = await accepted();
  await act(driver, 'approach', id);
  await sendPosition(api, driver, ride.id, 2, 33.98);
  await waited(id, 121);
  const res = await Promise.all([act(driver, 'board', id), act(driver, 'no_show', id)]);
  assert.deepEqual(res.map((r) => r.status).sort(), [200, 409]);
  const c = await current(driver);
  assert.deepEqual([c.committedSeats, c.onboardSeats], [0, (await read(driver, id)).state === 'on_board' ? 2 : 0]);
});

test('Annulation du chauffeur — motif obligatoire, montré au client ; la course peut être clôturée', async () => {
  const { driver, ride, client, id } = await accepted();
  assert.equal((await act(driver, 'abandon', id)).status, 400, 'sans motif');
  assert.equal((await act(driver, 'abandon', id, { reason: 'autre chose' })).status, 400);
  const commandId = randomUUID();
  const abandon = () => act(driver, 'abandon', id, { commandId, reason: 'chauffeur_panne' });
  assert.equal((await abandon()).body.state, 'cancelled');
  assert.equal((await abandon()).body.state, 'cancelled', 'rejeu');
  const b = await read(client, id);
  assert.deepEqual([b.state, b.refusalReason], ['cancelled', 'chauffeur_panne']);
  assert.deepEqual(await events(client, id), ['booking.accepted', 'booking.cancelled']);
  assert.deepEqual(await events(driver, id), ['booking.pending']);
  assert.equal((await current(driver)).freeSeats, 4);
  assert.equal((await api.req('POST', `/rides/${ride.id}/close`, { token: driver.token })).body.state, 'closed');
});

// ───────────── Départ à la station ─────────────
test('Station — client et taxi au départ de la ligne : le taxi est proposé et réservable', async () => {
  const { ride, client, line } = await setup({ lat: 34.0 });
  const [found] = await search(client, line, { pickup: at(34.0) });
  assert.deepEqual([found?.rideId, found?.etaSec], [ride.id, 0]);
  assert.equal((await request(client, ride, 1, { pickup: at(34.0) })).status, 201);
});

test('Station — tolérance de 50 m derrière le taxi, pas davantage', async () => {
  const { client, line } = await setup({ lat: 33.985 });
  assert.equal((await search(client, line, { pickup: at(33.9853) })).length, 1, '33 m derrière');
  assert.deepEqual(await search(client, line, { pickup: at(33.9856) }), [], '67 m derrière');
  assert.deepEqual(await search(client, line, { pickup: at(33.9853), dropoff: at(33.9851) }), [], 'dépose déjà dépassée');
});

// ───────────── Demi-tour ─────────────
const withReturn = async (line, publish = true) => {
  const r = await api.req('POST', `/lines/${line.id}/reverse`, { token: admin.token, body: { direction: `Sud → Nord ${uid()}` } });
  if (publish) await api.req('POST', `/lines/${r.body.id}/publish`, { token: admin.token });
  return r.body;
};

test('Demi-tour — même capacité sur la ligne inverse, passagers de la rue descendus, double appui sans effet', async () => {
  const { driver, ride, line } = await setup({ capacity: 5, lat: 33.95 });
  assert.equal((await current(driver)).returnDirection, null);
  assert.equal((await turnBack(driver, ride)).body.message, 'no_return_line');
  const draft = await withReturn(line, false);
  assert.equal((await turnBack(driver, ride)).body.message, 'no_return_line', 'brouillon');
  assert.equal((await current(driver)).id, ride.id, 'la course en cours est intacte');
  await api.req('POST', `/lines/${draft.id}/publish`, { token: admin.token });
  assert.equal((await current(driver)).returnDirection, draft.direction);
  await walkIns(driver, ride, 2);

  const res = await Promise.all([turnBack(driver, ride), turnBack(driver, ride)]);
  assert.deepEqual(res.map((r) => r.status), [200, 200]);
  assert.equal(res[0].body.id, res[1].body.id);
  const back = res[0].body;
  assert.deepEqual([back.lineId, back.capacity, back.freeSeats, back.walkInSeats], [draft.id, 5, 5, 0]);
  assert.equal(back.returnDirection, line.direction, 'et on peut repartir encore');
  assert.equal((await turnBack(driver, back)).body.lineId, line.id);
  assert.equal((await turnBack(driver, ride)).body.message, 'ride_closed', 'une vieille course ne rouvre rien');
});

test('Demi-tour — refusé tant qu’un groupe est engagé ou si le compte est suspendu : rien ne change', async () => {
  const { driver, ride, line, id } = await accepted();
  await withReturn(line);
  assert.equal((await turnBack(driver, ride)).body.message, 'active_bookings');
  await act(driver, 'abandon', id, { reason: 'chauffeur_autre' });
  await api.db.query(`UPDATE users SET state = 'suspended' WHERE id = $1`, [driver.id]);
  assert.equal((await turnBack(driver, ride)).status, 403);
  assert.deepEqual([(await current(driver)).id, (await current(driver)).state], [ride.id, 'open']);
});

test('Demi-tour — une ligne du même nom dont les bouts ne correspondent pas n’est pas un retour', async () => {
  const { driver, ride, line } = await setup();
  const other = await api.req('POST', '/lines', {
    token: admin.token,
    body: {
      cityId: line.cityId, label: line.label, direction: 'Centre → Nord',
      coordinates: [[LON, 33.97], [LON, 34.0]],
      stops: [{ name: 'Centre', lon: LON, lat: 33.97 }, { name: 'Nord', lon: LON, lat: 34.0 }],
    },
  });
  await api.req('POST', `/lines/${other.body.id}/publish`, { token: admin.token });
  assert.equal((await turnBack(driver, ride)).body.message, 'no_return_line');
});
