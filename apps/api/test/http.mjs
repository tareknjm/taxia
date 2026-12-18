// Démarre l'API compilée en mémoire et fournit un client HTTP de test.
import { createRequire } from 'node:module';
import { randomUUID } from 'node:crypto';

const require = createRequire(import.meta.url);
require('reflect-metadata');
const { NestFactory } = require('@nestjs/core');
const { JwtService } = require('@nestjs/jwt');
const { FastifyAdapter } = require('@nestjs/platform-fastify');
const { AppModule } = require('../dist/app.module.js');
const { DbService } = require('../dist/db.service.js');
const { PushProvider } = require('../dist/realtime/push.service.js');

export const uid = () => randomUUID().slice(0, 8);

export async function startApi() {
  const app = await NestFactory.create(AppModule, new FastifyAdapter(), { logger: ['error'] });
  await app.init();
  await app.getHttpAdapter().getInstance().ready();
  const db = app.get(DbService);

  const req = async (method, url, { token, body } = {}) => {
    const r = await app.inject({
      method,
      url,
      payload: body,
      headers: token ? { authorization: `Bearer ${token}` } : {},
    });
    return { status: r.statusCode, body: r.body ? r.json() : null };
  };

  /** Inscrit un compte ; les rôles internes sont promus directement en base. */
  const account = async (role) => {
    const internal = role === 'admin' || role === 'support';
    const credentials = { email: `${role}-${uid()}@test.local`, password: randomUUID() };
    const r = await req('POST', '/auth/register', {
      body: { ...credentials, displayName: `Test ${role}`, role: internal ? 'client' : role },
    });
    if (internal) await db.query('UPDATE users SET role = $2 WHERE id = $1', [r.body.user.id, role]);
    return { ...credentials, id: r.body.user.id, token: r.body.token };
  };

  /** Ouvre un vrai port, pour les WebSockets. */
  const listen = async () => {
    await app.listen(0, '127.0.0.1');
    return app.getUrl();
  };

  return { app, req, account, db, listen, push: app.get(PushProvider, { strict: false }), jwt: app.get(JwtService, { strict: false }), close: () => app.close() };
}
