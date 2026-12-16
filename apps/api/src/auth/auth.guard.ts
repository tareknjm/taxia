import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  SetMetadata,
  UnauthorizedException,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { JwtService } from '@nestjs/jwt';
import { DbService } from '../db.service';

export type Role = 'client' | 'driver' | 'admin' | 'support';
export interface AuthUser {
  id: string;
  email: string;
  displayName: string;
  role: Role;
}

const PUBLIC = 'auth:public';
const ROLES = 'auth:roles';

/** Route accessible sans session. Toute autre route exige un jeton. */
export const Public = () => SetMetadata(PUBLIC, true);
export const Roles = (...roles: Role[]) => SetMetadata(ROLES, roles);
export const CurrentUser = createParamDecorator(
  (_: unknown, ctx: ExecutionContext): AuthUser => ctx.switchToHttp().getRequest().user,
);

@Injectable()
export class AuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly jwt: JwtService,
    private readonly db: DbService,
  ) {}

  async canActivate(ctx: ExecutionContext): Promise<boolean> {
    const targets = [ctx.getHandler(), ctx.getClass()];
    if (this.reflector.getAllAndOverride<boolean>(PUBLIC, targets)) return true;

    const req = ctx.switchToHttp().getRequest();
    const [scheme, token] = (req.headers.authorization ?? '').split(' ');
    if (scheme !== 'Bearer' || !token) throw new UnauthorizedException('session_required');

    let sub: string;
    try {
      ({ sub } = await this.jwt.verifyAsync<{ sub: string }>(token));
    } catch {
      throw new UnauthorizedException('session_expired');
    }

    // Relu à chaque requête : une suspension ou un changement de rôle s'applique immédiatement.
    const { rows } = await this.db.query<AuthUser & { state: string }>(
      'SELECT id, email, display_name AS "displayName", role, state FROM users WHERE id = $1',
      [sub],
    );
    if (!rows[0]) throw new UnauthorizedException('session_expired');
    const { state, ...user } = rows[0];
    if (state !== 'active') throw new ForbiddenException('account_suspended');

    const roles = this.reflector.getAllAndOverride<Role[]>(ROLES, targets);
    if (roles && !roles.includes(user.role)) throw new ForbiddenException('role_forbidden');

    req.user = user;
    return true;
  }
}
