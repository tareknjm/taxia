// Une seule adresse : l'API sert aussi l'application Blasa (build web).
import test from 'node:test';
import assert from 'node:assert/strict';
import { mkdtempSync, mkdirSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const Fastify = require('fastify');
const { serveWebApp } = require('../dist/web-app.js');

test('l’application est servie à la racine, l’API reste joignable, rien ne sort du build', async () => {
  const dir = mkdtempSync(join(tmpdir(), 'blasa-web-'));
  writeFileSync(join(dir, 'index.html'), '<!doctype html><title>Blasa</title>');
  mkdirSync(join(dir, 'assets'));
  writeFileSync(join(dir, 'main.dart.js'), 'console.log(1)');
  writeFileSync(join(dir, 'assets', 'logo.png'), 'png');

  const app = Fastify();
  assert.equal(serveWebApp(app, dir), true);
  app.get('/health', async () => ({ status: 'ok' }));
  app.post('/', async () => ({ posted: true }));

  const root = await app.inject({ method: 'GET', url: '/' });
  assert.equal(root.statusCode, 200);
  assert.match(root.headers['content-type'], /text\/html/);
  assert.equal(root.headers['cache-control'], 'no-cache');
  assert.match(root.body, /Blasa/);

  const js = await app.inject({ method: 'GET', url: '/main.dart.js?v=2' });
  assert.match(js.headers['content-type'], /javascript/);
  assert.equal(js.headers['cache-control'], 'no-cache', 'une application recompilée est servie tout de suite');
  assert.equal((await app.inject({ method: 'GET', url: '/assets/logo.png' })).headers['content-type'], 'image/png');

  assert.deepEqual((await app.inject({ method: 'GET', url: '/health' })).json(), { status: 'ok' });
  assert.deepEqual((await app.inject({ method: 'POST', url: '/' })).json(), { posted: true });
  assert.equal((await app.inject({ method: 'GET', url: '/../package.json' })).statusCode, 404);
  assert.equal((await app.inject({ method: 'GET', url: '/%2e%2e/%2e%2e/package.json' })).statusCode, 404);
  assert.equal((await app.inject({ method: 'GET', url: '/assets' })).statusCode, 404, 'un dossier n’est pas servi');
  await app.close();
});

test('sans build, l’API démarre seule', () => {
  const app = Fastify();
  assert.equal(serveWebApp(app, join(tmpdir(), 'absent-blasa')), false);
});
