import {
  Body,
  Controller,
  ForbiddenException,
  Get,
  HttpCode,
  Module,
  Param,
  ParseUUIDPipe,
  Post,
  Query,
} from '@nestjs/common';
import { z } from 'zod';
import { AllowSuspended, AuthUser, CurrentUser, Roles } from '../auth/auth.guard';
import { ZodPipe } from '../common/zod.pipe';
import { RidesModule } from '../rides/rides.module';
import { abandonSchema, BookingsService, commandSchema, driverActionSchema, historySchema, requestSchema } from './bookings.service';
import { ExpiryService } from './expiry.service';

type CommandBody = z.infer<typeof commandSchema>;

@Controller('bookings')
export class BookingsController {
  constructor(private readonly bookings: BookingsService) {}

  @Roles('client')
  @Post()
  request(@CurrentUser() user: AuthUser, @Body(new ZodPipe(requestSchema)) body: z.infer<typeof requestSchema>) {
    return this.bookings.request(user.id, body);
  }

  @Roles('client')
  @AllowSuspended()
  @Get()
  history(@CurrentUser() user: AuthUser, @Query(new ZodPipe(historySchema)) page: z.infer<typeof historySchema>) {
    return this.bookings.history(user.id, page);
  }

  @Roles('client')
  @AllowSuspended()
  @Get('current')
  current(@CurrentUser() user: AuthUser) {
    return this.bookings.current(user.id);
  }

  @Roles('driver')
  @AllowSuspended()
  @Get('incoming')
  incoming(@CurrentUser() user: AuthUser) {
    return this.bookings.forDriver(user.id);
  }

  @Roles('client', 'driver')
  @AllowSuspended()
  @Get(':id')
  get(@CurrentUser() user: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.bookings.get(user.id, id);
  }

  @Roles('client')
  @AllowSuspended()
  @HttpCode(200)
  @Post(':id/cancel')
  cancel(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(commandSchema)) body: CommandBody,
  ) {
    return this.bookings.command('cancel', user.id, id, body.commandId);
  }

  @Roles('driver')
  @AllowSuspended()
  @HttpCode(200)
  @Post(':id/abandon')
  abandon(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(abandonSchema)) body: z.infer<typeof abandonSchema>,
  ) {
    return this.bookings.command('abandon', user.id, id, body.commandId, body.reason);
  }

  @Roles('driver')
  @AllowSuspended()
  @HttpCode(200)
  @Post(':id/:action')
  drive(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Param('action', new ZodPipe(driverActionSchema)) action: z.infer<typeof driverActionSchema>,
    @Body(new ZodPipe(commandSchema)) body: CommandBody,
  ) {
    // Suspendu, il mêne à terme les groupes déjà acceptés mais n'en prend pas de nouveau.
    if (action === 'accept' && user.state !== 'active') throw new ForbiddenException('account_suspended');
    return this.bookings.command(action, user.id, id, body.commandId);
  }
}

@Module({
  imports: [RidesModule],
  controllers: [BookingsController],
  providers: [BookingsService, ExpiryService],
  exports: [BookingsService],
})
export class BookingsModule {}
