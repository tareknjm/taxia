import { Injectable, OnModuleDestroy } from '@nestjs/common';
import { Pool, PoolClient } from 'pg';

export const databaseUrl = process.env.DATABASE_URL ?? 'postgres://taxi:taxi_dev@localhost:5433/taxi';

@Injectable()
export class DbService implements OnModuleDestroy {
  readonly pool = new Pool({
    connectionString: databaseUrl,
    max: 20,
  });

  query<T extends object = any>(text: string, params: unknown[] = []) {
    return this.pool.query<T>(text, params as any[]);
  }

  /** Exécute `fn` dans une transaction : tout est validé, ou rien. */
  async tx<T>(fn: (client: PoolClient) => Promise<T>): Promise<T> {
    const client = await this.pool.connect();
    try {
      await client.query('BEGIN');
      const result = await fn(client);
      await client.query('COMMIT');
      return result;
    } catch (e) {
      await client.query('ROLLBACK');
      throw e;
    } finally {
      client.release();
    }
  }

  async onModuleDestroy() {
    await this.pool.end();
  }
}

/** Journal d'audit, à appeler dans la transaction de l'action tracée. */
export function audit(client: PoolClient, actorId: string, action: string, object: string) {
  return client.query('INSERT INTO audit_log (actor_id, action, object) VALUES ($1,$2,$3)', [
    actorId,
    action,
    object,
  ]);
}

/** Code PostgreSQL 23505 : violation d'unicité. */
export const isUniqueViolation = (e: unknown) => (e as { code?: string })?.code === '23505';
