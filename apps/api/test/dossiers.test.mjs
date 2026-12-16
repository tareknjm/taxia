import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { startApi, uid } from './http.mjs';

let api, admin;
before(async () => {
  api = await startApi();
  admin = await api.account('admin');
});
after(() => api.close());

const ALL = ['permis', 'carte_grise', 'agrement', 'assurance'];
const dossier = (types = ALL) => ({
  licenseNumber: `AG-${uid()}`,
  vehicle: { plate: `P-${uid()}`, model: 'Dacia Lodgy', maxSeats: 6 },
  documents: types.map((type) => ({ type, ref: `test/${type}.pdf` })),
});
const save = (token, body) => api.req('PUT', '/dossiers/me', { token, body });
const submit = (token) => api.req('POST', '/dossiers/me/submit', { token });
const decide = (id, body, token = admin.token) => api.req('POST', `/dossiers/${id}/decision`, { token, body });

test('BF1-US02 — un dossier incomplet indique les pièces manquantes', async () => {
  const d = await api.account('driver');
  await save(d.token, dossier(['permis', 'agrement']));
  const r = await submit(d.token);
  assert.equal(r.status, 422);
  assert.deepEqual(r.body.missing, ['carte_grise', 'assurance']);
});

test('T01 — refus motivé, correction, approbation : les deux décisions restent datées et signées', async () => {
  const d = await api.account('driver');
  const { body: saved } = await save(d.token, dossier());
  assert.equal((await submit(d.token)).body.state, 'submitted');
  assert.equal((await save(d.token, dossier())).status, 409, 'figé pendant la revue');

  assert.equal((await decide(saved.id, { decision: 'rejected' })).status, 400, 'motif obligatoire');
  await decide(saved.id, { decision: 'rejected', reason: 'Assurance illisible' });
  const refused = await api.req('GET', '/dossiers/me', { token: d.token });
  assert.equal(refused.body.state, 'rejected');
  assert.equal(refused.body.decisionReason, 'Assurance illisible');

  assert.equal((await save(d.token, dossier())).body.state, 'draft');
  await submit(d.token);
  const { body: ok } = await decide(saved.id, { decision: 'approved' });
  assert.equal(ok.state, 'approved');
  assert.deepEqual(ok.history.map((h) => h.decision), ['rejected', 'approved']);
  assert.ok(ok.history.every((h) => h.decidedBy === admin.id && h.decidedAt));
});

test('Deux décisions simultanées : une seule est enregistrée', async () => {
  const d = await api.account('driver');
  const { body } = await save(d.token, dossier());
  await submit(d.token);
  const res = await Promise.all([
    decide(body.id, { decision: 'approved' }),
    decide(body.id, { decision: 'rejected', reason: 'Pièce expirée' }),
  ]);
  assert.deepEqual(res.map((r) => r.status).sort(), [200, 409]);
});

test('Modifier un dossier approuvé impose une nouvelle validation', async () => {
  const d = await api.account('driver');
  const { body } = await save(d.token, dossier());
  await submit(d.token);
  await decide(body.id, { decision: 'approved' });
  assert.equal((await save(d.token, dossier())).body.state, 'draft');
});

test('BF1-RG03 — droits : ni client, ni chauffeur ne liste ou ne décide', async () => {
  const driver = await api.account('driver');
  const client = await api.account('client');
  const { body } = await save(driver.token, dossier());
  for (const token of [driver.token, client.token]) {
    assert.equal((await api.req('GET', '/dossiers', { token })).status, 403);
    assert.equal((await decide(body.id, { decision: 'approved' }, token)).status, 403);
  }
  assert.equal((await api.req('GET', '/dossiers/me', { token: client.token })).status, 403);
});
