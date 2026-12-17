import { Module } from '@nestjs/common';
import { AuthModule } from './auth/auth.module';
import { BookingsModule } from './bookings/bookings.module';
import { DbModule } from './db.module';
import { DossiersModule } from './dossiers/dossiers.module';
import { ForecastModule } from './forecast/forecast.module';
import { HealthController } from './health.controller';
import { LinesModule } from './lines/lines.module';
import { QualityModule } from './quality/quality.module';
import { RealtimeModule } from './realtime/realtime.module';
import { RidesModule } from './rides/rides.module';
import { SimulatorModule } from './simulator/simulator.module';
import { StatsModule } from './stats/stats.module';

@Module({
  imports: [DbModule, AuthModule, DossiersModule, LinesModule, RidesModule, BookingsModule, RealtimeModule, QualityModule, StatsModule, SimulatorModule, ForecastModule],
  controllers: [HealthController],
})
export class AppModule {}
