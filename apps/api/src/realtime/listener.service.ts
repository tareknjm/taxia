import { Injectable, Logger, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { EventEmitter } from 'node:events';
import { Client } from 'pg';
import { databaseUrl } from '../db.service';

export interface NotificationMessage {
  id: string;
  userId: string;
  event: string;
  payload: Record<string, unknown>;
  createdAt: string;
}

/**
 * Connexion dédiée à LISTEN, rétablie automatiquement. Un message manqué pendant une coupure est
 * rattrapé : la position suivante arrive en 5 s, les notifications non remises sont reprises.
 */
@Injectable()
export class ListenerService implements OnModuleInit, OnModuleDestroy {
  readonly events = new EventEmitter<{ ride_position: [string]; notification: [NotificationMessage] }>();
  private readonly log = new Logger(ListenerService.name);
  private client?: Client;
  private retry?: NodeJS.Timeout;
  private stopped = false;

  async onModuleInit() {
    await this.connect();
  }

  async onModuleDestroy() {
    this.stopped = true;
    clearTimeout(this.retry);
    await this.client?.end().catch(() => undefined);
  }

  private async connect() {
    const client = new Client({
      connectionString: databaseUrl,
      keepAlive: true,
      application_name: `taxi-listen-${process.pid}`,
    });
    let lost = false;
    const onLost = (reason: string) => {
      if (lost || this.stopped) return;
      lost = true;
      this.log.warn(`écoute interrompue (${reason}), nouvel essai dans 1 s`);
      client.end().catch(() => undefined);
      this.retry = setTimeout(() => void this.connect(), 1000);
    };
    client.on('error', (e) => onLost(e.message));
    client.on('end', () => onLost('connexion fermée'));
    client.on('notification', ({ channel, payload }) => {
      if (channel === 'ride_position') this.events.emit('ride_position', payload!);
      else this.events.emit('notification', JSON.parse(payload!));
    });
    this.client = client;
    try {
      await client.connect();
      await client.query('LISTEN ride_position; LISTEN notification');
    } catch (e) {
      onLost((e as Error).message);
    }
  }
}
