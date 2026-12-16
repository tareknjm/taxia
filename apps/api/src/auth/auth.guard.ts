import {
  CanActivate,
  createParamDecorator,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { AuthUser, Role, SessionService } from './session.service';

export type { AuthUser, Role } from './session.service';

const PUBLIC = 'auth:public';
const ROLES = 'auth:roles';
const ALLOW_SUSPENDED = 'auth:allow-suspended';

/** Route accessible sans session. Toute autre route exige un jeton. */
export const Public = () => SetMetadata(PUBLIC, true);
export const Roles = (...roles: Role[]) => SetMetadata(ROLES, roles);
/**
 * Ouvre la route à un compte suspendu : il termine ce qui est engagé (déposer un groupe, annuler)
 * mais ne commence rien de nouveau (BF5-US04). Par défaut, une route lui est fermée.
 */
export const AllowSuspended = () => SetMetadata(ALLOW_SUSPENDED, true);
export const CurrentUser = createParamDecorator(
  (_: unknown, ctx: ExecutionContext): AuthUser => ctx.switchToHttp().getRequest().user,
);

@Injectable()
export class AuthGuard implements CanActivate {
  constructor(
    private readonly reflector: Reflector,
    private readonly sessions: SessionService,
  ) {}

  async canActivate(ctx: ExecutionContext): Promise<boolean> {
    const targets = [ctx.getHandler(), ctx.getClass()];
    if (this.reflector.getAllAndOverride<boolean>(PUBLIC, targets)) return true;

    const req = ctx.switchToHttp().getRequest();
    const [scheme, token] = (req.headers.authorization ?? '').split(' ');
    const { user } = await this.sessions.verify(scheme === 'Bearer' ? token : undefined);

    const roles = this.reflector.getAllAndOverride<Role[]>(ROLES, targets);
    if (roles && !roles.includes(user.role)) throw new ForbiddenException('role_forbidden');

    if (user.state !== 'active' && !this.reflector.getAllAndOverride<boolean>(ALLOW_SUSPENDED, targets))
      throw new ForbiddenException('account_suspended');

    req.user = user;
    return true;
  }
}
