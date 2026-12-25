import { Body, Controller, Get, HttpCode, Module, Param, ParseUUIDPipe, Post, Put } from '@nestjs/common';
import { z } from 'zod';
import { AllowSuspended, AuthUser, CurrentUser, Roles } from '../auth/auth.guard';
import { ZodPipe } from '../common/zod.pipe';
import { openRideSchema, positionSchema, RidesService, walkInsSchema } from './rides.service';
import { searchSchema, SearchService } from './search.service';

@Controller('rides')
export class RidesController {
  constructor(
    private readonly rides: RidesService,
    private readonly searches: SearchService,
  ) {}

  @Roles('driver')
  @Post()
  open(@CurrentUser() user: AuthUser, @Body(new ZodPipe(openRideSchema)) body: z.infer<typeof openRideSchema>) {
    return this.rides.open(user.id, body);
  }

  @Roles('driver')
  @AllowSuspended()
  @Get('current')
  current(@CurrentUser() user: AuthUser) {
    return this.rides.current(user.id);
  }

  // POST et non GET : les points de départ et d'arrivée ne doivent pas finir dans les journaux d'URL.
  @Roles('client')
  @HttpCode(200)
  @Post('search')
  search(@Body(new ZodPipe(searchSchema)) body: z.infer<typeof searchSchema>) {
    return this.searches.search(body);
  }

  @Roles('driver')
  @AllowSuspended()
  @HttpCode(200)
  @Post(':id/position')
  position(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(positionSchema)) body: z.infer<typeof positionSchema>,
  ) {
    return this.rides.position(user.id, id, body);
  }

  @Roles('driver')
  @AllowSuspended()
  @HttpCode(200)
  @Post(':id/close')
  close(@CurrentUser() user: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.rides.close(user.id, id);
  }

  // Repartir ouvre une nouvelle course : refusé à un compte suspendu, contrairement à la clôture.
  @Roles('driver')
  @HttpCode(200)
  @Post(':id/turn-back')
  turnBack(@CurrentUser() user: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.rides.turnBack(user.id, id);
  }

  @Roles('driver')
  @AllowSuspended()
  @Put(':id/walk-ins')
  walkIns(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(walkInsSchema)) body: z.infer<typeof walkInsSchema>,
  ) {
    return this.rides.walkIns(user.id, id, body.count);
  }
}

@Module({ controllers: [RidesController], providers: [RidesService, SearchService], exports: [RidesService, SearchService] })
export class RidesModule {}
