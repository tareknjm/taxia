import { Body, Controller, Get, HttpCode, Post, Put, Req } from '@nestjs/common';
import type { FastifyRequest } from 'fastify';
import { z } from 'zod';
import { config } from '../config';
import { Throttle } from '../common/throttle';
import { ZodPipe } from '../common/zod.pipe';
import { AllowSuspended, AuthUser, CurrentUser, Public } from './auth.guard';
import { AuthService, localeSchema, loginSchema, registerSchema } from './auth.service';

@Controller('auth')
export class AuthController {
  constructor(
    private readonly auth: AuthService,
    private readonly throttle: Throttle,
  ) {}

  @Public()
  @Post('register')
  async register(@Req() req: FastifyRequest, @Body(new ZodPipe(registerSchema)) body: z.infer<typeof registerSchema>) {
    // Chaque tentative compte, réussie ou non : on borne la création de comptes en série.
    const key = `register|${req.ip}`;
    this.throttle.check(key, config.registerPerHour, 3600_000);
    this.throttle.hit(key, 3600_000);
    return this.auth.register(body);
  }

  @Public()
  @HttpCode(200)
  @Post('login')
  async login(@Req() req: FastifyRequest, @Body(new ZodPipe(loginSchema)) body: z.infer<typeof loginSchema>) {
    const windowMs = config.loginWindowS * 1000;
    const byAccount = `login|${req.ip}|${body.email}`;
    const byIp = `login-ip|${req.ip}`;
    // Bloqué avant tout calcul de mot de passe : un essai de plus ne coûte rien à l'attaquant, mais rien non plus au serveur.
    this.throttle.check(byAccount, config.loginMaxFailures, windowMs);
    this.throttle.check(byIp, config.loginMaxFailuresPerIp, windowMs);
    try {
      const session = await this.auth.login(body);
      this.throttle.reset(byAccount);
      return session;
    } catch (e) {
      if ((e as { getStatus?: () => number }).getStatus?.() === 401) {
        this.throttle.hit(byAccount, windowMs);
        this.throttle.hit(byIp, windowMs);
      }
      throw e;
    }
  }

  /** Langue du compte : les notifications push sont écrites dans cette langue. */
  @AllowSuspended()
  @Put('me/locale')
  async setLocale(@CurrentUser() user: AuthUser, @Body(new ZodPipe(localeSchema)) body: z.infer<typeof localeSchema>) {
    await this.auth.setLocale(user.id, body.locale);
    return { locale: body.locale };
  }

  @AllowSuspended()
  @Get('me')
  me(@CurrentUser() user: AuthUser) {
    return user;
  }
}
