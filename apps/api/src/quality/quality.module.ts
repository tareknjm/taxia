import { Body, Controller, Get, HttpCode, Module, Param, ParseUUIDPipe, Post, Query } from '@nestjs/common';
import { z } from 'zod';
import { AllowSuspended, AuthUser, CurrentUser, Roles } from '../auth/auth.guard';
import { ZodPipe } from '../common/zod.pipe';
import {
  closeSchema,
  noteSchema,
  reinstateSchema,
  reportSchema,
  ReportsService,
  reportStateSchema,
  suspendSchema,
} from './reports.service';
import { reviewSchema, ReviewsService } from './reviews.service';

@Roles('client')
@Controller()
export class ClientQualityController {
  constructor(
    private readonly reviews: ReviewsService,
    private readonly reports: ReportsService,
  ) {}

  @Post('bookings/:id/review')
  review(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(reviewSchema)) body: z.infer<typeof reviewSchema>,
  ) {
    return this.reviews.create(user.id, id, body);
  }

  // Un compte suspendu garde le droit de signaler et de suivre ses dossiers.
  @AllowSuspended()
  @Post('bookings/:id/reports')
  report(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(reportSchema)) body: z.infer<typeof reportSchema>,
  ) {
    return this.reports.create(user.id, id, body.reason);
  }

  @AllowSuspended()
  @Get('reports/mine')
  mine(@CurrentUser() user: AuthUser) {
    return this.reports.mine(user.id);
  }
}

@Roles('support')
@Controller()
export class SupportController {
  constructor(private readonly reports: ReportsService) {}

  @Get('reports')
  list(@Query('state', new ZodPipe(reportStateSchema)) state: z.infer<typeof reportStateSchema>) {
    return this.reports.list(state);
  }

  @Get('reports/:id')
  detail(@Param('id', ParseUUIDPipe) id: string) {
    return this.reports.detail(id);
  }

  @HttpCode(200)
  @Post('reports/:id/take')
  take(@CurrentUser() user: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.reports.take(user.id, id);
  }

  @HttpCode(200)
  @Post('reports/:id/notes')
  note(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(noteSchema)) body: z.infer<typeof noteSchema>,
  ) {
    return this.reports.note(user.id, id, body.note);
  }

  @HttpCode(200)
  @Post('reports/:id/suspend')
  suspend(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(suspendSchema)) body: z.infer<typeof suspendSchema>,
  ) {
    return this.reports.suspend(user.id, id, body);
  }

  @HttpCode(200)
  @Post('reports/:id/close')
  close(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(closeSchema)) body: z.infer<typeof closeSchema>,
  ) {
    return this.reports.close(user.id, id, body.decision);
  }

  @HttpCode(200)
  @Post('accounts/:id/reinstate')
  reinstate(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(reinstateSchema)) body: z.infer<typeof reinstateSchema>,
  ) {
    return this.reports.reinstate(user.id, id, body.reason);
  }
}

@Module({
  // L'ordre compte : `reports/mine` doit être déclaré avant `reports/:id`.
  controllers: [ClientQualityController, SupportController],
  providers: [ReviewsService, ReportsService],
})
export class QualityModule {}
