import { Controller, Get } from '@nestjs/common';
import { DbService } from './db.service';

@Controller('health')
export class HealthController {
  constructor(private readonly db: DbService) {}

  @Get()
  async check() {
    const { rows } = await this.db.query<{ postgis: string }>('SELECT postgis_version() AS postgis');
    return { status: 'ok', postgis: rows[0].postgis };
  }
}
