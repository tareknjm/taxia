import { Injectable } from '@nestjs/common';
import { Periodic } from '../common/periodic';
import { DbService } from '../db.service';
import { Locale, pushText } from './push-text';

export interface PushMessage {
  id: string;
  userId: string;
  event: string;
  payload: Record<string, unknown>;
  /** Langue du compte et texte déjà écrit, prêts pour Firebase. */
  locale: Locale;
  title: string;
  body: string;
}

/** Point de branchement de Firebase : renvoie `true` si le service a pris le message en charge. */
export abstract class PushProvider {
  abstract send(message: PushMessage): Promise<boolean>;
}

/** En attendant le projet Firebase et les applications mobiles : aucun appareil à joindre. */
@Injectable()
export class NoPushProvider extends PushProvider {
  async send() {
    return false;
  }
}

/**
 * Envoie en push ce que l'application ouverte n'a pas accusé. Cette reprise ne touche que la table
 * `notifications` : une panne du push ne modifie jamais une réservation ni une place (T11).
 */
@Injectable()
export class PushService extends Periodic {
  constructor(
    private readonly db: DbService,
    private readonly provider: PushProvider,
  ) {
    super(1000);
  }

  protected async tick() {
    // La tentative est comptée avant l'envoi : deux instances ne prennent jamais le même message.
    const { rows } = await this.db.query<Omit<PushMessage, 'title' | 'body'>>(
      `UPDATE notifications
       SET attempts = attempts + 1, next_attempt_at = now() + interval '5 seconds' * power(2, attempts)
       WHERE id IN (SELECT id FROM notifications
                    WHERE NOT delivered AND attempts < 5 AND next_attempt_at <= now()
                      -- BF6-RG02 : un compte simulé n'a pas d'appareil, il ne mobilise pas la file d'envoi.
                      AND NOT EXISTS (SELECT 1 FROM users u WHERE u.id = notifications.user_id AND u.is_simulated)
                    ORDER BY next_attempt_at LIMIT 100 FOR UPDATE SKIP LOCKED)
       RETURNING id, user_id AS "userId", event, payload,
                 (SELECT locale FROM users WHERE id = notifications.user_id) AS locale`,
    );
    await Promise.all(
      rows.map(async (row) => {
        const message: PushMessage = { ...row, ...pushText(row.event, row.payload, row.locale) };
        try {
          if (await this.provider.send(message)) await this.markDelivered([message.id]);
        } catch (e) {
          this.log.warn(`push ${message.id} : ${(e as Error).message}`);
        }
      }),
    );
  }

  async markDelivered(ids: string[]) {
    if (ids.length) await this.db.query('UPDATE notifications SET delivered = true WHERE id = ANY($1)', [ids]);
  }

  /** Notifications récentes que l'utilisateur n'a pas encore reçues. */
  async missed(userId: string) {
    const { rows } = await this.db.query(
      `SELECT id, event, payload, created_at AS "createdAt" FROM notifications
       WHERE user_id = $1 AND NOT delivered AND created_at > now() - interval '10 minutes'
       ORDER BY created_at LIMIT 50`,
      [userId],
    );
    return rows;
  }
}
