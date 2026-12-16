import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { startApi } from './http.mjs';

let api;
before(async () => { api = await startApi(); });
after(() => api.close());

test('/health répond sans session', async () => {
  const r = await api.req('GET', '/health');
  assert.equal(r.status, 200);
  assert.equal(r.body.status, 'ok');
});

test('BF1-US01 — inscription, connexion, profil ; le mot de passe ne sort jamais', async () => {
  const a = await api.account('client');
  const login = await api.req('POST', '/auth/login', { body: { email: a.email.toUpperCase(), password: a.password } });
  assert.equal(login.status, 200);
  assert.deepEqual(Object.keys(login.body.user).sort(), ['displayName', 'email', 'id', 'role', 'state']);
  const me = await api.req('GET', '/auth/me', { token: login.body.token });
  assert.equal(me.body.id, a.id);
});

test('Mauvais mot de passe et compte inconnu donnent la même réponse', async () => {
  const a = await api.account('client');
  const bad = await api.req('POST', '/auth/login', { body: { email: a.email, password: 'incorrect' } });
  const unknown = await api.req('POST', '/auth/login', { body: { email: 'x' + a.email, password: 'incorrect' } });
  assert.equal(bad.status, 401);
  assert.deepEqual(bad.body, unknown.body);
});

test('BF1-US01 — session absente, falsifiée ou expirée : 401', async () => {
  const a = await api.account('client');
  const expired = await api.jwt.signAsync({ sub: a.id }, { expiresIn: -10 });
  for (const token of [undefined, a.token + 'x', expired])
    assert.equal((await api.req('GET', '/auth/me', { token })).status, 401);
});

test("L'inscription publique ne crée jamais d'administrateur", async () => {
  const r = await api.req('POST', '/auth/register', {
    body: { email: 'pirate@test.local', password: 'motdepasse', displayName: 'Pirate', role: 'admin' },
  });
  assert.equal(r.status, 400);
});

test('Adresse déjà utilisée : 409', async () => {
  const a = await api.account('client');
  const r = await api.req('POST', '/auth/register', {
    body: { email: a.email, password: 'motdepasse', displayName: 'Doublon', role: 'client' },
  });
  assert.equal(r.status, 409);
});

test('Un compte suspendu perd aussitôt ses droits, même avec un jeton valide', async () => {
  const a = await api.account('client');
  await api.db.query(`UPDATE users SET state = 'suspended' WHERE id = $1`, [a.id]);
  const r = await api.req('GET', '/cities', { token: a.token });
  assert.deepEqual([r.status, r.body.message], [403, 'account_suspended']);
  assert.equal((await api.req('GET', '/auth/me', { token: a.token })).body.state, 'suspended');
});
