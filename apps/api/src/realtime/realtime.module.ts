import { Controller, Get, Module, NotFoundException } from '@nestjs/common';
import { AllowSuspended, AuthUser, CurrentUser, Roles } from '../auth/auth.guard';
import { AuthModule } from '../auth/auth.module';
import { BookingsModule } from '../bookings/bookings.module';
import { RidesModule } from '../rides/rides.module';
import { ListenerService } from './listener.service';
import { NoPushProvider, PushProvider, PushService } from './push.service';
import { RealtimeGateway } from './realtime.gateway';
import { TrackingService } from './tracking.service';

@Controller('tracking')
export class TrackingController {
  constructor(private readonly tracking: TrackingService) {}

  /** Même contenu que l'événement `taxi`, pour une application sans WebSocket ouvert. */
  @Roles('client')
  @AllowSuspended()
  @Get()
  async current(@CurrentUser() user: AuthUser) {
    const [view] = await this.tracking.views({ clientId: user.id });
    if (!view) throw new NotFoundException('no_tracked_taxi');
    const { clientId: _clientId, ...taxi } = view;
    return taxi;
  }
}

@Module({
  imports: [AuthModule, RidesModule, BookingsModule],
  controllers: [TrackingController],
  providers: [
    ListenerService,
    TrackingService,
    PushService,
    RealtimeGateway,
    { provide: PushProvider, useClass: NoPushProvider },
  ],
})
export class RealtimeModule {}
