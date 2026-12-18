// Sécurité : accès par rôle sur toutes les routes, limitation des tentatives, en-têtes.
import test, { after, before } from 'node:test';
import assert from 'node:assert/strict';
import { createRequire } from 'node:module';
import { startApi, uid } from './http.mjs';

const require = createRequire(import.meta.url);
const { ModulesContainer, Reflector } = require('@nestjs/core');
const Fastify = require('fastify');
const { Throttle } = require('../dist/common/throttle.js');
const { securityHeaders } = require('../dist/security.js');

let api;
before(async () => { api = await startApi(); });
after(() => api.close());

/** Toutes les routes déclarées, avec leurs rôles et leur caractère public, lues dans les métadonnées. */
function routes() {
  const reflector = api.app.get(Reflector);
  const found = [];
  const wrappers = [...api.app.get(ModulesContainer).values()].flatMap((m) => [...m.controllers.values()]);
  for (const wrapper of wrappers) {
    const { instance, metatype } = wrapper;
    if (!instance) continue;
    const base = Reflect.getMetadata('path', metatype) ?? '/';
    const proto = Object.getPrototypeOf(instance);
    for (const name of Object.getOwnPropertyNames(proto)) {
      const handler = proto[name];
      if (typeof handler !== 'function' || name === 'constructor') continue;
      const verb = Reflect.getMetadata('method', handler);
      if (verb === undefined) continue;
      const sub = Reflect.getMetadata('path', handler) ?? '/';
      const method = ['GET', 'POST', 'PUT', 'DELETE', 'PATCH'][verb];
      const path = ('/' + [base, sub].join('/')).replace(/\/+/g, '/').replace(/\/$/, '') || '/';
      const targets = [handler, metatype];
      found.push({
        method,
        path,
        pub: !!reflector.getAllAndOverride('auth:public', targets),
        roles: reflector.getAllAndOverride('auth:roles', targets) ?? null,
        label: `${metatype.name}.${name}`,
      });
    }
  }
  return found;
}
const fill = (p) => p.replace(/:[a-zA-Z]+/g, '00000000-0000-4000-8000-000000000000');

test('toutes les routes : sans jeton, 401, sauf la liste blanche des routes publiques', async () => {
  const all = routes();
  assert.ok(all.length >= 40, `routes découvertes : ${all.length}`);
  const open = all.filter((r) => r.pub).map((r) => `${r.method} ${r.path}`).sort();
  assert.deepEqual(open, ['GET /health', 'POST /auth/login', 'POST /auth/register']);
  for (const r of all.filter((x) => !x.pub)) {
    const res = await api.req(r.method, fill(r.path), { body: r.method === 'GET' ? undefined : {} });
    assert.equal(res.status, 401, `${r.method} ${r.path} (${r.label}) doit exiger une session`);
  }
});

test('toutes les routes réservées à un rôle refusent les trois autres rôles (403)', async () => {
  const accounts = {};
  for (const role of ['client', 'driver', 'admin', 'support']) accounts[role] = await api.account(role);
  let checked = 0;
  for (const r of routes().filter((x) => !x.pub && x.roles)) {
    for (const [role, account] of Object.entries(accounts)) {
      if (r.roles.includes(role)) continue;
      const res = await api.req(r.method, fill(r.path), { token: account.token, body: r.method === 'GET' ? undefined : {} });
      assert.equal(res.status, 403, `${role} ne doit pas atteindre ${r.method} ${r.path} (${r.label})`);
      assert.equal(res.body.message, 'role_forbidden');
      checked++;
    }
  }
  assert.ok(checked > 100, `${checked} refus vérifiés`);
});

test('les routes sans rôle déclaré sont exactement la liste connue (consultation commune)', () => {
  const noRole = routes().filter((r) => !r.pub && !r.roles).map((r) => `${r.method} ${r.path}`).sort();
  assert.deepEqual(noRole, ['GET /auth/me', 'GET /cities', 'GET /cities/:id/lines', 'GET /lines/:id', 'PUT /auth/me/locale']);
});

test('un compte suspendu est refusé partout, sauf là où il termine ce qui est engagé', async () => {
  const client = await api.account('client');
  await api.db.query(`UPDATE users SET state = 'suspended' WHERE id = $1`, [client.id]);
  const search = await api.req('POST', '/rides/search', { token: client.token, body: {} });
  assert.equal(search.status, 403);
  assert.equal(search.body.message, 'account_suspended');
  assert.equal((await api.req('GET', '/auth/me', { token: client.token })).status, 200);
});

test('connexion : 5 échecs bloquent ce compte depuis cette adresse, un autre compte reste libre', async () => {
  const victim = await api.account('client');
  const attempt = (email, password) => api.req('POST', '/auth/login', { body: { email, password } });
  for (let i = 0; i < 5; i++) assert.equal((await attempt(victim.email, 'mauvais-' + i)).status, 401);
  const blocked = await attempt(victim.email, 'mauvais-6');
  assert.equal(blocked.status, 429);
  assert.equal(blocked.body.message, 'too_many_attempts');
  assert.ok(blocked.body.retryAfterS > 0);
  // Même le bon mot de passe est refusé pendant le blocage : on ne laisse pas deviner.
  assert.equal((await attempt(victim.email, victim.password)).status, 429);
  const other = await api.account('client');
  assert.equal((await attempt(other.email, other.password)).status, 200);
});

test('connexion : une réussite remet le compteur à zéro', async () => {
  const user = await api.account('client');
  const attempt = (password) => api.req('POST', '/auth/login', { body: { email: user.email, password } });
  for (let round = 0; round < 3; round++) {
    for (let i = 0; i < 4; i++) assert.equal((await attempt('faux')).status, 401);
    assert.equal((await attempt(user.password)).status, 200);
  }
});

test('Throttle : fenêtre glissante, délai restant, remise à zéro, nettoyage', () => {
  const t = new Throttle();
  const W = 1000;
  for (let i = 0; i < 3; i++) t.hit('k', W, 0);
  assert.throws(() => t.check('k', 3, W, 500), (e) => e.getStatus() === 429 && e.getResponse().retryAfterS === 1);
  assert.doesNotThrow(() => t.check('k', 3, W, 1001), 'la fenêtre a glissé');
  t.hit('k', W, 2000);
  t.reset('k');
  assert.doesNotThrow(() => t.check('k', 1, W, 2001));
  t.hit('old', W, 0);
  t.sweep(W, 5000);
  assert.equal(t.hits.size, 0);
});

test('en-têtes de sécurité sur toutes les réponses', async () => {
  const app = Fastify();
  securityHeaders(app);
  app.get('/x', async () => 'ok');
  const res = await app.inject({ method: 'GET', url: '/x' });
  assert.equal(res.headers['x-content-type-options'], 'nosniff');
  assert.equal(res.headers['x-frame-options'], 'DENY');
  assert.equal(res.headers['referrer-policy'], 'strict-origin-when-cross-origin');
  assert.match(res.headers['permissions-policy'], /geolocation=\(self\)/);
  await app.close();
});

test('inscription : la création de comptes en série est bornée par adresse', async () => {
  const email = () => `serie-${uid()}@test.local`;
  const throttle = api.app.get(Throttle, { strict: false });
  const keys = [...throttle.hits.keys()].filter((k) => k.startsWith('register|'));
  assert.ok(keys.length > 0, 'les inscriptions sont comptées');
  const key = keys[0];
  throttle.reset(key);
  // On abaisse la limite par le compteur lui-même : 20 inscriptions déjà faites dans l'heure.
  for (let i = 0; i < 20; i++) throttle.hit(key, 3600_000);
  const { config } = require('../dist/config.js');
  const before = config.registerPerHour;
  config.registerPerHour = 20;
  try {
    const r = await api.req('POST', '/auth/register', { body: { email: email(), password: 'motdepasse-1', displayName: 'Serie', role: 'client' } });
    assert.equal(r.status, 429);
  } finally {
    config.registerPerHour = before;
    throttle.reset(key);
  }
});

test('production : une configuration de démonstration est refusée au démarrage', () => {
  const { productionProblems } = require('../dist/production.js');
  const good = {
    NODE_ENV: 'production',
    JWT_SECRET: 'x7Qm2vL9pR4tY8wZ1cF6hJ3kN5bD0gA2',
    DATABASE_URL: 'postgres://taxi:Zr8-longue-phrase-unique@db.interne:5432/taxi',
  };
  assert.deepEqual(productionProblems(good), []);
  assert.deepEqual(productionProblems({}), [], 'hors production, rien n’est exigé');
  assert.ok(productionProblems({ ...good, JWT_SECRET: 'court' }).length >= 1);
  assert.ok(productionProblems({ ...good, JWT_SECRET: 'dev-only-secret-dev-only-secret-xxxxxx' }).length >= 1);
  assert.ok(productionProblems({ ...good, DATABASE_URL: 'postgres://taxi:taxi_dev@localhost:5433/taxi' }).length >= 1);
  assert.ok(productionProblems({ ...good, DATABASE_URL: '' }).length >= 1);
  assert.ok(productionProblems({ ...good, CORS_ORIGINS: 'https://a.ma, *' }).length >= 1);
});
