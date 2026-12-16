import { Injectable, Logger, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { DbService } from '../db.service';

const INTERVAL_MS = 1000;

/**
 * Clôt les demandes sans réponse (BF3-US04). Un retard ou un arrêt du balayage reste sans danger :
 * la lecture et l'acceptation vérifient elles-mêmes l'échéance.
 */
@Injectable()
export class ExpiryService implements OnModuleInit, OnModuleDestroy {
  private readonly log = new Logger(ExpiryService.name);
  private timer?: NodeJS.Timeout;
  private running: Promise<unknown> = Promise.resolve();
  private stopped = false;

  constructor(private readonly db: DbService) {}

  onModuleInit() {
    this.schedule();
  }

  async onModuleDestroy() {
    this.stopped = true;
    clearTimeout(this.timer);
    await this.running;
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

  private schedule() {
    this.timer = setTimeout(() => {
      this.running = this.sweep()
        .catch((e) => this.log.error(`balayage des demandes : ${e.message}`))
        .finally(() => {
          if (!this.stopped) this.schedule();
        });
    }, INTERVAL_MS);
  }
}
