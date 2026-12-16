import { Injectable, OnModuleDestroy } from '@nestjs/common';
import { Pool } from 'pg';

@Injectable()
export class DbService implements OnModuleDestroy {
  readonly pool = new Pool({
    connectionString: process.env.DATABASE_URL ?? 'postgres://taxi:taxi_dev@localhost:5433/taxi',
    max: 20,
  });

  query<T extends object = any>(text: string, params: unknown[] = []) {
    return this.pool.query<T>(text, params as any[]);
  }

  async onModuleDestroy() {
    await this.pool.end();
  }
}
