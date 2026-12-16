import { Body, Controller, Get, HttpCode, Module, Param, ParseUUIDPipe, Post, Put, Query } from '@nestjs/common';
import { z } from 'zod';
import { AuthUser, CurrentUser, Roles } from '../auth/auth.guard';
import { ZodPipe } from '../common/zod.pipe';
import { decisionSchema, dossierSchema, DossiersService, stateSchema } from './dossiers.service';

@Controller('dossiers')
export class DossiersController {
  constructor(private readonly dossiers: DossiersService) {}

  @Roles('driver')
  @Get('me')
  mine(@CurrentUser() user: AuthUser) {
    return this.dossiers.mine(user.id);
  }

  @Roles('driver')
  @Put('me')
  save(
    @CurrentUser() user: AuthUser,
    @Body(new ZodPipe(dossierSchema)) body: z.infer<typeof dossierSchema>,
  ) {
    return this.dossiers.save(user.id, body);
  }

  @Roles('driver')
  @HttpCode(200)
  @Post('me/submit')
  submit(@CurrentUser() user: AuthUser) {
    return this.dossiers.submit(user.id);
  }

  @Roles('admin')
  @Get()
  list(@Query('state', new ZodPipe(stateSchema)) state: z.infer<typeof stateSchema>) {
    return this.dossiers.list(state);
  }

  @Roles('admin')
  @HttpCode(200)
  @Post(':id/decision')
  decide(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(decisionSchema)) body: z.infer<typeof decisionSchema>,
  ) {
    return this.dossiers.decide(user.id, id, body);
  }
}

@Module({ controllers: [DossiersController], providers: [DossiersService] })
export class DossiersModule {}
