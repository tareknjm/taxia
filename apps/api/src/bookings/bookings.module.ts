import { Body, Controller, Get, HttpCode, Module, Param, ParseUUIDPipe, Post } from '@nestjs/common';
import { z } from 'zod';
import { AuthUser, CurrentUser, Roles } from '../auth/auth.guard';
import { ZodPipe } from '../common/zod.pipe';
import { RidesModule } from '../rides/rides.module';
import { BookingsService, commandSchema, requestSchema } from './bookings.service';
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
  @Get('current')
  current(@CurrentUser() user: AuthUser) {
    return this.bookings.current(user.id);
  }

  @Roles('driver')
  @Get('incoming')
  incoming(@CurrentUser() user: AuthUser) {
    return this.bookings.forDriver(user.id);
  }

  @Roles('client', 'driver')
  @Get(':id')
  get(@CurrentUser() user: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.bookings.get(user.id, id);
  }

  @Roles('driver')
  @HttpCode(200)
  @Post(':id/accept')
  accept(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(commandSchema)) body: CommandBody,
  ) {
    return this.bookings.command('accept', user.id, id, body.commandId);
  }

  @Roles('driver')
  @HttpCode(200)
  @Post(':id/refuse')
  refuse(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(commandSchema)) body: CommandBody,
  ) {
    return this.bookings.command('refuse', user.id, id, body.commandId);
  }

  @Roles('client')
  @HttpCode(200)
  @Post(':id/cancel')
  cancel(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(commandSchema)) body: CommandBody,
  ) {
    return this.bookings.command('cancel', user.id, id, body.commandId);
  }
}

@Module({
  imports: [RidesModule],
  controllers: [BookingsController],
  providers: [BookingsService, ExpiryService],
})
export class BookingsModule {}
