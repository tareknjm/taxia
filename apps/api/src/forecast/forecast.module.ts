import { Body, Controller, Get, HttpCode, Module, Post, Query } from '@nestjs/common';
import { z } from 'zod';
import { Roles } from '../auth/auth.guard';
import { ZodPipe } from '../common/zod.pipe';
import { computeSchema, ForecastService, tableSchema } from './forecast.service';

@Roles('admin')
@Controller('forecasts')
export class ForecastController {
  constructor(private readonly forecasts: ForecastService) {}

  @HttpCode(200)
  @Post('compute')
  compute(@Body(new ZodPipe(computeSchema)) body: z.infer<typeof computeSchema>) {
    return this.forecasts.compute(body);
  }

  @Get()
  table(@Query(new ZodPipe(tableSchema)) q: z.infer<typeof tableSchema>) {
    return this.forecasts.table(q);
  }
}

/** Créneaux conseillés : lisibles par les chauffeurs, y compris suspendus (simple consultation). */
@Roles('driver')
@Controller('hotspots')
export class HotspotsController {
  constructor(private readonly forecasts: ForecastService) {}

  @Get()
  list() {
    return this.forecasts.hotspots();
  }
}

@Module({ controllers: [ForecastController, HotspotsController], providers: [ForecastService] })
export class ForecastModule {}
