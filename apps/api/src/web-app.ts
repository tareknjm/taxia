import { createReadStream, existsSync, statSync } from 'node:fs';
import { extname, join, normalize, resolve, sep } from 'node:path';
import type { FastifyInstance } from 'fastify';

const TYPES: Record<string, string> = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.wasm': 'application/wasm',
  '.css': 'text/css; charset=utf-8',
  '.png': 'image/png',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff2': 'font/woff2',
  '.bin': 'application/octet-stream',
  '.frag': 'text/plain; charset=utf-8',
  '.txt': 'text/plain; charset=utf-8',
};

/**
 * L'API sert aussi l'application Blasa (build web) : une seule adresse, un seul lancement.
 * Seuls `/` et les fichiers réellement présents dans le build sont servis ; tout le reste va à l'API.
 */
export function serveWebApp(fastify: FastifyInstance, dir = process.env.WEB_DIR ?? resolve(__dirname, '../../blasa_app/build/web')) {
  const root = resolve(dir);
  if (!existsSync(join(root, 'index.html'))) return false;

  fastify.addHook('onRequest', (req, reply, done) => {
    if (req.method !== 'GET' && req.method !== 'HEAD') return done();
    const path = decodeURIComponent(req.url.split('?')[0]);
    const file = normalize(join(root, path === '/' ? 'index.html' : path));
    // Aucun chemin ne sort du dossier du build.
    if (!file.startsWith(root + sep)) return done();
    let isFile = false;
    try {
      isFile = statSync(file).isFile();
    } catch {
      return done();
    }
    if (!isFile) return done();
    reply
      .header('content-type', TYPES[extname(file)] ?? 'application/octet-stream')
      // La page d'entrée change à chaque build : jamais en cache. Le reste peut l'être un peu.
      .header('cache-control', file.endsWith('index.html') || file.endsWith('flutter_bootstrap.js') ? 'no-cache' : 'public, max-age=300')
      .send(createReadStream(file));
  });
  return true;
}
