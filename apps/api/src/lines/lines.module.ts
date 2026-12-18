import { Body, Controller, Get, HttpCode, Module, Param, ParseIntPipe, ParseUUIDPipe, Post } from '@nestjs/common';
import { z } from 'zod';
import { AuthUser, CurrentUser, Roles } from '../auth/auth.guard';
import { ZodPipe } from '../common/zod.pipe';
import { citySchema, lineSchema, LinesService, reverseSchema } from './lines.service';

/** Seul l'administrateur voit les versions non publiées. */
const seesDrafts = (user: AuthUser) => user.role === 'admin';

@Controller()
export class LinesController {
  constructor(private readonly lines: LinesService) {}

  @Get('cities')
  cities() {
    return this.lines.cities();
  }

  @Roles('admin')
  @Post('cities')
  createCity(@CurrentUser() user: AuthUser, @Body(new ZodPipe(citySchema)) body: z.infer<typeof citySchema>) {
    return this.lines.createCity(user.id, body.name);
  }

  @Get('cities/:id/lines')
  byCity(@CurrentUser() user: AuthUser, @Param('id', ParseIntPipe) id: number) {
    return this.lines.listByCity(id, seesDrafts(user));
  }

  @Get('lines/:id')
  get(@CurrentUser() user: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.lines.get(id, seesDrafts(user));
  }

  @Roles('admin')
  @Post('lines')
  create(@CurrentUser() user: AuthUser, @Body(new ZodPipe(lineSchema)) body: z.infer<typeof lineSchema>) {
    return this.lines.create(user.id, body);
  }

  @Roles('admin')
  @Post('lines/:id/reverse')
  reverse(
    @CurrentUser() user: AuthUser,
    @Param('id', ParseUUIDPipe) id: string,
    @Body(new ZodPipe(reverseSchema)) body: z.infer<typeof reverseSchema>,
  ) {
    return this.lines.reverse(user.id, id, body.direction, body.directionAr);
  }

  @Roles('admin')
  @HttpCode(200)
  @Post('lines/:id/publish')
  publish(@CurrentUser() user: AuthUser, @Param('id', ParseUUIDPipe) id: string) {
    return this.lines.publish(user.id, id);
  }
}

@Module({ controllers: [LinesController], providers: [LinesService] })
export class LinesModule {}
