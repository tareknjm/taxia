import { Controller, Get, Module, Query } from '@nestjs/common';
import { z } from 'zod';
import { Roles } from '../auth/auth.guard';
import { ZodPipe } from '../common/zod.pipe';
import { statsSchema, StatsService } from './stats.service';

@Roles('admin')
@Controller('stats')
export class StatsController {
  constructor(private readonly stats: StatsService) {}

  @Get('demand')
  demand(@Query(new ZodPipe(statsSchema)) q: z.infer<typeof statsSchema>) {
    return this.stats.demand(q);
  }
}

@Module({ controllers: [StatsController], providers: [StatsService], exports: [StatsService] })
export class StatsModule {}
