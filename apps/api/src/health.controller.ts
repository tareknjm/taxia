import { Controller, Get } from '@nestjs/common';
import { Public } from './auth/auth.guard';
import { DbService } from './db.service';

@Public()
@Controller('health')
export class HealthController {
  constructor(private readonly db: DbService) {}

  @Get()
  async check() {
    const { rows } = await this.db.query<{ postgis: string }>('SELECT postgis_version() AS postgis');
    return { status: 'ok', postgis: rows[0].postgis };
  }
}
