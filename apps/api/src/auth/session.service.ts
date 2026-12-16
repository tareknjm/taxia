import { ForbiddenException, Injectable, UnauthorizedException } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { DbService } from '../db.service';

export type Role = 'client' | 'driver' | 'admin' | 'support';
export interface AuthUser {
  id: string;
  email: string;
  displayName: string;
  role: Role;
}

/** Vérification d'un jeton, commune aux requêtes HTTP et aux connexions WebSocket. */
@Injectable()
export class SessionService {
  constructor(
    private readonly jwt: JwtService,
    private readonly db: DbService,
  ) {}

  async verify(token: string | undefined): Promise<{ user: AuthUser; expiresAt: Date }> {
    if (!token) throw new UnauthorizedException('session_required');
    let claims: { sub: string; exp: number };
    try {
      claims = await this.jwt.verifyAsync(token);
    } catch {
      throw new UnauthorizedException('session_expired');
    }
    // Relu à chaque fois : une suspension ou un changement de rôle s'applique immédiatement.
    const { rows } = await this.db.query<AuthUser & { state: string }>(
      'SELECT id, email, display_name AS "displayName", role, state FROM users WHERE id = $1',
      [claims.sub],
    );
    if (!rows[0]) throw new UnauthorizedException('session_expired');
    const { state, ...user } = rows[0];
    if (state !== 'active') throw new ForbiddenException('account_suspended');
    return { user, expiresAt: new Date(claims.exp * 1000) };
  }
}
