import {
  ConflictException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { z } from 'zod';
import { DbService, isUniqueViolation } from '../db.service';
import { AuthUser } from './auth.guard';
import { hashPassword, verifyPassword } from './password';

const email = z.string().trim().toLowerCase().email().max(254);

// Les rôles admin et support ne s'obtiennent jamais par inscription publique.
export const registerSchema = z.object({
  email,
  password: z.string().min(8).max(128),
  displayName: z.string().trim().min(2).max(80),
  role: z.enum(['client', 'driver']),
});
export const localeSchema = z.object({ locale: z.enum(['fr', 'ar']) });
export const loginSchema = z.object({ email, password: z.string().min(1).max(128) });

@Injectable()
export class AuthService {
  // Empreinte factice : même temps de réponse que l'adresse existe ou non.
  private readonly dummyHash = hashPassword('compte-inexistant');

  constructor(
    private readonly db: DbService,
    private readonly jwt: JwtService,
  ) {}

  async register(input: z.infer<typeof registerSchema>) {
    const hash = await hashPassword(input.password);
    try {
      const { rows } = await this.db.query<AuthUser>(
        `INSERT INTO users (email, password_hash, display_name, role) VALUES ($1,$2,$3,$4)
         RETURNING id, email, display_name AS "displayName", role, state`,
        [input.email, hash, input.displayName, input.role],
      );
      return this.session(rows[0]);
    } catch (e) {
      if (isUniqueViolation(e)) throw new ConflictException('email_taken');
      throw e;
    }
  }

  async login(input: z.infer<typeof loginSchema>) {
    const { rows } = await this.db.query<AuthUser & { hash: string }>(
      `SELECT id, email, display_name AS "displayName", role, password_hash AS hash, state
       FROM users WHERE email = $1`,
      [input.email],
    );
    const ok = await verifyPassword(input.password, rows[0]?.hash ?? (await this.dummyHash));
    if (!rows[0] || !ok) throw new UnauthorizedException('bad_credentials');
    const { hash: _hash, ...user } = rows[0];
    // Un compte suspendu se connecte : l'application lui montre sa situation et sa course en cours.
    return this.session(user);
  }

  async setLocale(userId: string, locale: 'fr' | 'ar') {
    await this.db.query('UPDATE users SET locale = $2 WHERE id = $1', [userId, locale]);
  }

  private async session(user: AuthUser) {
    return { token: await this.jwt.signAsync({ sub: user.id }), user };
  }
}
