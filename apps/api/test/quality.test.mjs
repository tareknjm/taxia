// BF5 : historique, avis, signalements, suspension.
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { startApi } from './http.mjs';
import { LON, openTaxi, publishedLine, sendPosition } from './fixtures.mjs';

let api, admin, support, line;
before(async () => {
  api = await startApi();
  admin = await api.account('admin');
  support = await api.account('support');
  line = await publishedLine(api, admin);
});
after(() => api.close());

const get = (who, url) => api.req('GET', url, { token: who.token });
const post = (who, url, body = {}) => api.req('POST', url, { token: who.token, body });
const act = (who, action, id) => post(who, `/bookings/${id}/${action}`, { commandId: randomUUID() });
const request = (client, taxi, partySize = 1) =>
  post(client, '/bookings', {
    commandId: randomUUID(), rideId: taxi.ride.id, partySize,
    pickup: { lon: LON, lat: 33.98 }, dropoff: { lon: LON, lat: 33.96 },
  });
async function trip(taxi, client, actions = ['accept', 'approach', 'board', 'drop']) {
  const { body } = await request(client, taxi);
  for (const a of actions) assert.equal((await act(taxi.driver, a, body.id)).status, 200, a);
  return body.id;
}
const search = async (client) =>
  (await post(client, '/rides/search', {
    cityId: line.cityId, pickup: { lon: LON, lat: 33.98 }, dropoff: { lon: LON, lat: 33.96 }, partySize: 1,
  })).body;

test('BF5-US01 — historique : ligne, groupe et issue, page par page, pour son titulaire seulement', async () => {
  const taxi = await openTaxi(api, admin, line);
  const [client, other] = [await api.account('client'), await api.account('client')];
  const refused = await trip(taxi, client, ['refuse']);
  const done = await trip(taxi, client);
  const last = await trip(taxi, client, ['refuse']);
  const page1 = (await get(client, '/bookings?limit=2')).body;
  assert.deepEqual(page1.items.map((b) => [b.id, b.state]), [[last, 'refused'], [done, 'dropped']]);
  assert.deepEqual([page1.items[0].direction, page1.items[0].partySize], [line.direction, 1]);
  const page2 = (await get(client, `/bookings?limit=2&before=${page1.next}`)).body;
  assert.deepEqual([page2.items.map((b) => b.id), page2.next], [[refused], null]);
  assert.deepEqual((await get(other, '/bookings')).body.items, []);
  assert.equal((await get(other, `/bookings/${done}`)).status, 404);
});

test('T09 — avis : bloqué sur trajet refusé, unique après la dépose, réservé au client concerné', async () => {
  const taxi = await openTaxi(api, admin, line);
  const [client, other] = [await api.account('client'), await api.account('client')];
  const refused = await trip(taxi, client, ['refuse']);
  const review = (who, id, rating = 4) => post(who, `/bookings/${id}/review`, { rating });
  assert.equal((await review(client, refused)).body.message, 'trip_not_completed');
  const done = await trip(taxi, client);
  assert.equal((await review(other, done)).status, 404);
  assert.equal((await review(client, done, 6)).status, 400);
  const twice = await Promise.all([review(client, done), review(client, done)]);
  assert.deepEqual(twice.map((r) => r.status).sort(), [201, 409]);
  assert.equal((await get(client, `/bookings/${done}`)).body.reviewed, true);
});

test('BF5-RG03 — la note est la moyenne des avis, visible dans la recherche', async () => {
  const taxi = await openTaxi(api, admin, line);
  const mine = async (c) => (await search(c)).find((r) => r.rideId === taxi.ride.id);
  const first = await api.account('client');
  assert.equal((await mine(first)).rating, null);
  for (const [client, rating] of [[first, 5], [await api.account('client'), 4], [await api.account('client'), 4]])
    await post(client, `/bookings/${await trip(taxi, client)}/review`, { rating });
  const seen = await mine(first);
  assert.deepEqual([seen.rating, seen.ratingCount], [4.3, 3]);
});

test('T09 — signalement : référence, instruction tracée, décision datée et signée', async () => {
  const taxi = await openTaxi(api, admin, line);
  const [client, other] = [await api.account('client'), await api.account('client')];
  const id = await trip(taxi, client);
  const report = (who) => post(who, `/bookings/${id}/reports`, { reason: 'Conduite dangereuse sur la voie rapide' });
  assert.equal((await report(other)).status, 404);
  const r = (await report(client)).body;
  assert.match(r.reference, /^SIG-\d{6,}$/);
  assert.equal(r.state, 'open');
  assert.equal((await report(client)).body.message, 'report_already_open');

  const decision = { decision: 'Avertissement adressé au chauffeur' };
  assert.equal((await post(support, `/reports/${r.id}/close`, decision)).body.message, 'report_not_assigned_to_you');
  await post(support, `/reports/${r.id}/take`);
  await post(support, `/reports/${r.id}/notes`, { note: 'Chauffeur appelé, reconnaît les faits' });
  const { body: closed } = await post(support, `/reports/${r.id}/close`, decision);
  assert.deepEqual(closed.actions.map((a) => a.kind), ['take', 'note', 'close']);
  assert.ok(closed.actions.every((a) => a.agent && a.at) && closed.decidedBy && closed.decidedAt);
  assert.deepEqual(closed.timeline.map((t) => t.kind), ['request', 'accept', 'approach', 'board', 'drop']);
  assert.equal((await post(support, `/reports/${r.id}/notes`, { note: 'Après clôture' })).body.message, 'report_closed');

  const [seen] = (await get(client, '/reports/mine')).body;
  assert.deepEqual([seen.state, seen.decision], ['closed', decision.decision]);
  assert.ok(!('agentName' in seen) && !('actions' in seen), 'notes internes non transmises');
});

test('BF5-RG01 — seul le support lit les dossiers', async () => {
  const taxi = await openTaxi(api, admin, line);
  const client = await api.account('client');
  const id = await trip(taxi, client);
  const { body } = await post(client, `/bookings/${id}/reports`, { reason: 'Objet oublié à bord' });
  for (const who of [client, taxi.driver, admin]) {
    assert.equal((await get(who, '/reports')).status, 403);
    assert.equal((await get(who, `/reports/${body.id}`)).status, 403);
  }
});

test('Reprise d’un dossier par un autre agent : le premier perd la main, tout reste tracé', async () => {
  const taxi = await openTaxi(api, admin, line);
  const client = await api.account('client');
  const { body } = await post(client, `/bookings/${await trip(taxi, client)}/reports`, { reason: 'Prix contesté' });
  const second = await api.account('support');
  await post(support, `/reports/${body.id}/take`);
  await post(second, `/reports/${body.id}/take`);
  assert.equal((await post(support, `/reports/${body.id}/notes`, { note: 'Trop tard' })).status, 409);
  assert.equal((await get(second, `/reports/${body.id}`)).body.actions.length, 2);
});

test('BF5-US04 — chauffeur suspendu : plus de nouvelle activité, mais il dépose ses passagers', async () => {
  const taxi = await openTaxi(api, admin, line);
  const clients = { aboard: await api.account('client'), waiting: await api.account('client'), newcomer: await api.account('client') };
  const id = await trip(taxi, clients.aboard, ['accept', 'approach', 'board']);
  const pending = (await request(clients.waiting, taxi)).body.id;
  const { body: report } = await post(clients.aboard, `/bookings/${id}/reports`, { reason: 'Comportement agressif' });
  await post(support, `/reports/${report.id}/take`);
  const r = await post(support, `/reports/${report.id}/suspend`, { account: 'driver', reason: 'Faits confirmés par deux passagers' });
  assert.equal(r.body.driver.state, 'suspended');
  const [d] = r.body.accountDecisions;
  assert.ok(d.decision === 'suspended' && d.reason && d.agent && d.at);

  assert.equal((await act(taxi.driver, 'accept', pending)).body.message, 'account_suspended');
  assert.ok(!(await search(clients.newcomer)).some((t) => t.rideId === taxi.ride.id), 'invisible');
  assert.equal((await request(clients.newcomer, taxi)).body.message, 'ride_not_available');

  assert.equal((await sendPosition(api, taxi.driver, taxi.ride.id, 2, 33.97)).status, 200);
  assert.equal((await act(taxi.driver, 'refuse', pending)).status, 200);
  assert.equal((await act(taxi.driver, 'drop', id)).body.state, 'dropped');
  assert.equal((await post(taxi.driver, `/rides/${taxi.ride.id}/close`)).body.state, 'closed');
  const reopened = await post(taxi.driver, '/rides', { lineId: line.id, capacity: 4 });
  assert.deepEqual([reopened.status, reopened.body.message], [403, 'account_suspended']);

  const login = await api.req('POST', '/auth/login', { body: { email: taxi.driver.email, password: taxi.driver.password } });
  assert.equal(login.body.user.state, 'suspended', 'il peut se reconnecter et voir sa situation');
  assert.equal((await post(support, `/accounts/${taxi.driver.id}/reinstate`, { reason: 'Recours accepté' })).status, 200);
  assert.equal((await post(taxi.driver, '/rides', { lineId: line.id, capacity: 4 })).status, 201);
});

test('Client suspendu : il suit et annule sa réservation, sans pouvoir en refaire une', async () => {
  const taxi = await openTaxi(api, admin, line);
  const client = await api.account('client');
  const id = await trip(taxi, client, ['accept']);
  const { body: report } = await post(client, `/bookings/${id}/reports`, { reason: 'Signalement abusif' });
  await post(support, `/reports/${report.id}/take`);
  await post(support, `/reports/${report.id}/suspend`, { account: 'client', reason: 'Signalements abusifs répétés' });
  assert.equal((await get(client, '/tracking')).status, 200);
  assert.equal((await act(client, 'cancel', id)).status, 200);
  assert.equal((await request(client, taxi)).body.message, 'account_suspended');
});

test('Le support ne peut réactiver ni suspendre un compte interne', async () => {
  const r = await post(support, `/accounts/${admin.id}/reinstate`, { reason: 'Tentative' });
  assert.equal(r.status, 409);
});
