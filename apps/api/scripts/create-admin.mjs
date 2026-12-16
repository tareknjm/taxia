// Crée un compte interne (admin par défaut). À lancer après `npm run build`.
//   ADMIN_EMAIL, ADMIN_PASSWORD (8 caractères min.), ADMIN_ROLE = admin | support
import { createRequire } from 'node:module';
import pg from 'pg';

const { hashPassword } = createRequire(import.meta.url)('../dist/auth/password.js');
const { ADMIN_EMAIL, ADMIN_PASSWORD, ADMIN_ROLE = 'admin' } = process.env;
if (!ADMIN_EMAIL || (ADMIN_PASSWORD ?? '').length < 8 || !['admin', 'support'].includes(ADMIN_ROLE)) {
  console.error('Définir ADMIN_EMAIL, ADMIN_PASSWORD (8 caractères min.) et ADMIN_ROLE (admin ou support).');
  process.exit(1);
}

const client = new pg.Client({
  connectionString: process.env.DATABASE_URL ?? 'postgres://taxi:taxi_dev@localhost:5433/taxi',
});
await client.connect();
try {
  await client.query(
    `INSERT INTO users (email, password_hash, display_name, role) VALUES ($1,$2,$3,$4)`,
    [ADMIN_EMAIL.trim().toLowerCase(), await hashPassword(ADMIN_PASSWORD), 'Compte interne', ADMIN_ROLE],
  );
  console.log(`Compte ${ADMIN_ROLE} créé.`);
} catch (e) {
  console.error(e.code === '23505' ? 'Cette adresse existe déjà.' : e.message);
  process.exitCode = 1;
} finally {
  await client.end();
}
