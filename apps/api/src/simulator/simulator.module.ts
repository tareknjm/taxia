import { Body, Controller, Get, HttpCode, Module, Param, ParseUUIDPipe, Post } from '@nestjs/common';
import { z } from 'zod';
import { AuthUser, CurrentUser, Roles } from '../auth/auth.guard';
import { BookingsModule } from '../bookings/bookings.module';
import { ZodPipe } from '../common/zod.pipe';
import { RidesModule } from '../rides/rides.module';
import { simulationSchema } from './engine';
import { SimulatorService } from './simulator.service';

@Roles('admin')
@Controller('simulations')
export class SimulatorController {
  constructor(private readonly simulator: SimulatorService) {}

  @Post()
  run(@CurrentUser() user: AuthUser, @Body(new ZodPipe(simulationSchema)) body: z.infer<typeof simulationSchema>) {
    return this.simulator.run(user.id, body);
  }

  @Get()
  list() {
    return this.simulator.list();
  }

  @Get(':id')
  get(@Param('id', ParseUUIDPipe) id: string) {
    return this.simulator.get(id);
  }

  @HttpCode(201)
  @Post(':id/replay')
  replay(@CurrentUser() user: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.simulator.replay(user.id, id);
  }
}

@Module({
  imports: [BookingsModule, RidesModule],
  controllers: [SimulatorController],
  providers: [SimulatorService],
})
export class SimulatorModule {}
