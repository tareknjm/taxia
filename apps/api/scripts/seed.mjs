// Prépare la base LOCALE pour essayer les applications : npm run seed (relançable sans effet double).
// Une ligne publiée, un chauffeur approuvé, une cliente, un administrateur et un agent du support.
import { createRequire } from 'node:module';

const dbUrl = process.env.DATABASE_URL ?? 'postgres://taxi:taxi_dev@localhost:5433/taxi';
if (process.env.NODE_ENV === 'production' || !['localhost', '127.0.0.1'].includes(new URL(dbUrl).hostname)) {
  console.error('Comptes de test aux mots de passe connus : uniquement sur une base locale.');
  process.exit(1);
}

// Comptes de test, valables seulement sur la base locale.
const ACCOUNTS = {
  admin: { email: 'admin@demo.test', password: 'demo-admin', displayName: 'Admin démo' },
  support: { email: 'support@demo.test', password: 'demo-support', displayName: 'Nadia' },
  driver: { email: 'chauffeur@demo.test', password: 'demo-chauffeur', displayName: 'Hassan' },
  client: { email: 'cliente@demo.test', password: 'demo-cliente', displayName: 'Salma' },
};

// PROVISOIRE : tracé approximatif, à remplacer par le relevé de terrain (S2 du planning).
const LINE = {
  label: 'Agdal – Hay Riad (provisoire)',
  direction: 'Agdal → Hay Riad',
  labelAr: 'أكدال – حي الرياض (مؤقت)',
  directionAr: 'أكدال ← حي الرياض',
  coordinates: [[-6.8490, 33.9985], [-6.8530, 33.9900], [-6.8585, 33.9800], [-6.8650, 33.9700], [-6.8720, 33.9590]],
  stops: [
    { name: 'Agdal', nameAr: 'أكدال', lon: -6.8490, lat: 33.9985 },
    { name: 'Arrêt intermédiaire', nameAr: 'محطة وسطى', lon: -6.8585, lat: 33.9800 },
    { name: 'Hay Riad', nameAr: 'حي الرياض', lon: -6.8720, lat: 33.9590 },
  ],
};

const require = createRequire(import.meta.url);
require('reflect-metadata');
const { NestFactory } = require('@nestjs/core');
const { FastifyAdapter } = require('@nestjs/platform-fastify');
const { AppModule } = require('../dist/app.module.js');
const { DbService } = require('../dist/db.service.js');

const app = await NestFactory.create(AppModule, new FastifyAdapter(), { logger: ['error'] });
await app.init();
await app.getHttpAdapter().getInstance().ready();
const db = app.get(DbService);

const call = async (method, url, token, payload) => {
  const r = await app.inject({ method, url, payload, headers: token ? { authorization: `Bearer ${token}` } : {} });
  return { status: r.statusCode, body: r.body ? r.json() : null };
};
const must = async (...args) => {
  const r = await call(...args);
  if (r.status >= 300) throw new Error(`${args[0]} ${args[1]} : ${r.status} ${JSON.stringify(r.body)}`);
  return r.body;
};

try {
  const tokens = {};
  for (const [role, { displayName, ...credentials }] of Object.entries(ACCOUNTS)) {
    const known = await call('POST', '/auth/login', null, credentials);
    if (known.status === 200) {
      tokens[role] = known.body.token;
      continue;
    }
    const internal = role === 'admin' || role === 'support';
    const created = await must('POST', '/auth/register', null, { ...credentials, displayName, role: internal ? 'client' : role });
    if (internal) await db.query('UPDATE users SET role = $2 WHERE id = $1', [created.user.id, role]);
    tokens[role] = created.token;
  }

  const cities = await must('GET', '/cities', tokens.admin);
  const rabat = cities.find((c) => c.name === 'Rabat') ?? (await must('POST', '/cities', tokens.admin, { name: 'Rabat' }));
  const lines = await must('GET', `/cities/${rabat.id}/lines`, tokens.admin);
  for (const line of [LINE]) {
    if (lines.some((l) => l.published && l.direction === line.direction)) continue;
    const there = await must('POST', '/lines', tokens.admin, { ...line, cityId: rabat.id });
    const back = await must('POST', `/lines/${there.id}/reverse`, tokens.admin, { direction: 'Hay Riad → Agdal', directionAr: 'حي الرياض ← أكدال' });
    for (const l of [there, back]) await must('POST', `/lines/${l.id}/publish`, tokens.admin);
  }

  // Lignes déjà créées avant l'arabe : on complète sans rien écraser.
  await db.query(
    `UPDATE lines SET label_ar = $1, direction_ar = CASE direction WHEN $2 THEN $3 WHEN $4 THEN $5 END
     WHERE label = $6 AND label_ar IS NULL`,
    [LINE.labelAr, 'Agdal → Hay Riad', LINE.directionAr, 'Hay Riad → Agdal', 'حي الرياض ← أكدال', LINE.label],
  );
  await db.query(
    `UPDATE line_stops s SET name_ar = CASE s.name WHEN 'Agdal' THEN 'أكدال' WHEN 'Hay Riad' THEN 'حي الرياض'
                                               WHEN 'Arrêt intermédiaire' THEN 'محطة وسطى' END
     FROM lines l WHERE l.id = s.line_id AND l.label = $1 AND s.name_ar IS NULL`,
    [LINE.label],
  );

  const dossier = await call('GET', '/dossiers/me', tokens.driver);
  if (dossier.status === 404) {
    const { id } = await must('PUT', '/dossiers/me', tokens.driver, {
      licenseNumber: 'AG-DEMO-1',
      vehicle: { plate: 'DEMO-A-1', model: 'Dacia Lodgy', maxSeats: 6 },
      documents: ['permis', 'carte_grise', 'agrement', 'assurance'].map((type) => ({ type, ref: `demo-${type}` })),
    });
    await must('POST', '/dossiers/me/submit', tokens.driver);
    await must('POST', `/dossiers/${id}/decision`, tokens.admin, { decision: 'approved' });
  }
  console.log('Base prête. Comptes de test : voir ACCOUNTS dans scripts/seed.mjs');
} catch (e) {
  console.error(e.message);
  process.exitCode = 1;
} finally {
  await app.close();
}
