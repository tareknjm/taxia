import { Injectable } from '@nestjs/common';
import { Periodic } from '../common/periodic';
import { DbService } from '../db.service';

/**
 * Clôt les demandes sans réponse (BF3-US04). Un retard ou un arrêt du balayage reste sans danger :
 * la lecture et l'acceptation vérifient elles-mêmes l'échéance.
 */
@Injectable()
export class ExpiryService extends Periodic {
  constructor(private readonly db: DbService) {
    super(1000);
  }

  protected tick() {
    return this.sweep();
  }

  /** SKIP LOCKED : une demande en cours de décision est laissée à cette décision. */
  async sweep(clientId: string | null = null): Promise<number> {
    const { rowCount } = await this.db.query(
      `UPDATE bookings SET state = 'expired', version = version + 1
       WHERE id IN (SELECT id FROM bookings
                    WHERE state = 'pending' AND expires_at <= now() AND ($1::uuid IS NULL OR client_id = $1)
                    ORDER BY id LIMIT 500 FOR UPDATE SKIP LOCKED)`,
      [clientId],
    );
    return rowCount ?? 0;
  }
}
