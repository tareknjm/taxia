// Applique db/migrations/*.sql dans l'ordre, une fois chacune (table schema_migrations).
import { readdir, readFile } from 'node:fs/promises';
import { fileURLToPath } from 'node:url';
import path from 'node:path';
import pg from 'pg';

const dir = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../../db/migrations');
const url = process.env.DATABASE_URL ?? 'postgres://taxi:taxi_dev@localhost:5433/taxi';

const client = new pg.Client({ connectionString: url });
await client.connect();
await client.query(`CREATE TABLE IF NOT EXISTS schema_migrations (
  name text PRIMARY KEY, applied_at timestamptz NOT NULL DEFAULT now())`);

const done = new Set((await client.query('SELECT name FROM schema_migrations')).rows.map((r) => r.name));
const files = (await readdir(dir)).filter((f) => f.endsWith('.sql')).sort();

for (const f of files) {
  if (done.has(f)) continue;
  const sql = await readFile(path.join(dir, f), 'utf8');
  try {
    await client.query('BEGIN');
    await client.query(sql);
    await client.query('INSERT INTO schema_migrations (name) VALUES ($1)', [f]);
    await client.query('COMMIT');
    console.log('appliquée  ', f);
  } catch (e) {
    await client.query('ROLLBACK');
    console.error('ÉCHEC      ', f, '-', e.message);
    process.exitCode = 1;
    break;
  }
}
await client.end();
