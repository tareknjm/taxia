import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { startApi, uid } from './http.mjs';
import { approvedDriver, dossierBody, openTaxi, publishedLine, sendPosition } from './fixtures.mjs';

let api, admin, line;
before(async () => {
  api = await startApi();
  admin = await api.account('admin');
  line = await publishedLine(api, admin);
});
after(() => api.close());

const open = (driver, capacity = 4, lineId = line.id) =>
  api.req('POST', '/rides', { token: driver.token, body: { lineId, capacity } });

test('T01 — ouverture bloquée tant que le dossier n’est pas approuvé', async () => {
  const d = await api.account('driver');
  const blocked = async (step) => {
    const r = await open(d);
    assert.deepEqual([r.status, r.body.message], [409, 'dossier_not_approved'], step);
  };
  const submit = () => api.req('POST', '/dossiers/me/submit', { token: d.token });
  const decide = (id, body) => api.req('POST', `/dossiers/${id}/decision`, { token: admin.token, body });

  await blocked('sans dossier');
  const { body } = await api.req('PUT', '/dossiers/me', { token: d.token, body: dossierBody() });
  await submit();
  await blocked('en attente');
  await decide(body.id, { decision: 'rejected', reason: 'Assurance expirée' });
  await blocked('refusé');
  await api.req('PUT', '/dossiers/me', { token: d.token, body: dossierBody() });
  await submit();
  await decide(body.id, { decision: 'approved' });
  const r = await open(d);
  assert.deepEqual([r.status, r.body.freeSeats], [201, 4]);
});

test('BF2-RG01 — une seule course ouverte par chauffeur, même en simultané', async () => {
  const d = await approvedDriver(api, admin);
  const res = await Promise.all([open(d), open(d)]);
  assert.deepEqual(res.map((r) => r.status).sort(), [201, 409]);
});

test('BF2-RG01 — un véhicule partagé ne sert qu’une course à la fois', async () => {
  const vehicle = { plate: `P-${uid()}`, model: 'Dacia Lodgy', maxSeats: 6 };
  const a = await approvedDriver(api, admin, { vehicle });
  const b = await approvedDriver(api, admin, { vehicle });
  assert.equal((await open(a)).status, 201);
  assert.equal((await open(b)).body.message, 'vehicle_already_in_use');
});

test('Capacité bornée par le véhicule et par la plage 1 à 6', async () => {
  const d = await approvedDriver(api, admin, { vehicle: { plate: `P-${uid()}`, model: 'Berline', maxSeats: 4 } });
  assert.equal((await open(d, 5)).body.message, 'capacity_exceeds_vehicle');
  assert.equal((await open(d, 0)).status, 400);
  assert.equal((await open(d, 7)).status, 400);
});

test('BF1-RG01 — une ligne non publiée est refusée', async () => {
  const d = await approvedDriver(api, admin);
  const draft = await api.req('POST', `/lines/${line.id}/reverse`, {
    token: admin.token,
    body: { direction: `Sud → Nord ${uid()}` },
  });
  assert.equal((await open(d, 4, draft.body.id)).body.message, 'line_not_published');
});

test('T07 — une position ancienne ne fait jamais reculer le taxi', async () => {
  const { driver, ride } = await openTaxi(api, admin, line, { lat: 33.99 });
  assert.equal((await sendPosition(api, driver, ride.id, 5, 33.98)).body.accepted, true);
  const current = async () => (await api.req('GET', '/rides/current', { token: driver.token })).body;
  const before = await current();
  assert.equal((await sendPosition(api, driver, ride.id, 4, 33.995)).body.accepted, false, 'seq ancien');
  assert.equal((await sendPosition(api, driver, ride.id, 5, 33.97)).body.accepted, false, 'rejeu');
  const old = new Date(Date.now() - 60_000);
  assert.equal((await sendPosition(api, driver, ride.id, 6, 33.995, old)).body.accepted, false, 'mesure ancienne');
  assert.deepEqual(await current(), before);
});

test('Seul le chauffeur de la course envoie sa position ou la clôture', async () => {
  const { ride } = await openTaxi(api, admin, line);
  const other = await approvedDriver(api, admin);
  assert.equal((await sendPosition(api, other, ride.id, 9, 33.98)).status, 404);
  assert.equal((await api.req('POST', `/rides/${ride.id}/close`, { token: other.token })).status, 404);
});

test('BF4-RG03 — clôture refusée avec une demande active, puis acceptée et rejouable', async () => {
  const { driver, ride } = await openTaxi(api, admin, line);
  const client = await api.account('client');
  const { rows } = await api.db.query(
    `INSERT INTO bookings (ride_id, client_id, party_size, pickup, dropoff, pickup_progress, dropoff_progress, expires_at)
     VALUES ($1,$2,1, ST_SetSRID(ST_MakePoint(-6.85,33.98),4326), ST_SetSRID(ST_MakePoint(-6.85,33.96),4326),
             0.4, 0.8, now() + interval '30 seconds') RETURNING id`,
    [ride.id, client.id],
  );
  const close = () => api.req('POST', `/rides/${ride.id}/close`, { token: driver.token });
  assert.equal((await close()).body.message, 'active_bookings');
  await api.db.query(`UPDATE bookings SET state = 'cancelled' WHERE id = $1`, [rows[0].id]);
  assert.equal((await close()).body.state, 'closed');
  assert.equal((await close()).body.state, 'closed');
  assert.equal((await sendPosition(api, driver, ride.id, 9, 33.98)).body.message, 'ride_closed');
});

test('Le dossier ne peut pas être modifié pendant une course ouverte', async () => {
  const { driver } = await openTaxi(api, admin, line);
  const r = await api.req('PUT', '/dossiers/me', { token: driver.token, body: dossierBody() });
  assert.deepEqual([r.status, r.body.message], [409, 'ride_open']);
});
