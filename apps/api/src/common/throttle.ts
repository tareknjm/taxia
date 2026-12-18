import { HttpException, HttpStatus, Injectable } from '@nestjs/common';

/**
 * Fenêtre glissante en mémoire : au plus `max` événements par clé sur `windowMs`.
 * Suffisant pour une instance ; à partager (Redis) si l'API passe sur plusieurs instances.
 */
@Injectable()
export class Throttle {
  private readonly hits = new Map<string, number[]>();

  private recent(key: string, windowMs: number, now: number) {
    const list = (this.hits.get(key) ?? []).filter((t) => now - t < windowMs);
    if (list.length) this.hits.set(key, list);
    else this.hits.delete(key);
    return list;
  }

  /** Lève 429 si la clé a déjà atteint sa limite. Ne compte rien. */
  check(key: string, max: number, windowMs: number, now = Date.now()) {
    const list = this.recent(key, windowMs, now);
    if (list.length >= max) {
      const retryAfterS = Math.max(1, Math.ceil((list[0] + windowMs - now) / 1000));
      throw new HttpException({ message: 'too_many_attempts', retryAfterS }, HttpStatus.TOO_MANY_REQUESTS);
    }
  }

  hit(key: string, windowMs: number, now = Date.now()) {
    this.hits.set(key, [...this.recent(key, windowMs, now), now]);
  }

  reset(key: string) {
    this.hits.delete(key);
  }

  /** Nettoyage périodique : une clé inactive ne garde pas de mémoire. */
  sweep(windowMs: number, now = Date.now()) {
    for (const key of [...this.hits.keys()]) this.recent(key, windowMs, now);
  }
}
