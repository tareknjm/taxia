import { Logger, OnModuleDestroy, OnModuleInit } from '@nestjs/common';

/** Tâche répétée : jamais deux passages à la fois, une erreur n'arrête pas la suite. */
export abstract class Periodic implements OnModuleInit, OnModuleDestroy {
  protected readonly log = new Logger(this.constructor.name);
  private timer?: NodeJS.Timeout;
  private running: Promise<unknown> = Promise.resolve();
  private stopped = false;

  protected constructor(private readonly intervalMs: number) {}

  protected abstract tick(): Promise<unknown>;

  onModuleInit() {
    this.schedule();
  }

  async onModuleDestroy() {
    this.stopped = true;
    clearTimeout(this.timer);
    await this.running;
  }

  private schedule() {
    this.timer = setTimeout(() => {
      this.running = this.tick()
        .catch((e) => this.log.error(e.message))
        .finally(() => {
          if (!this.stopped) this.schedule();
        });
    }, this.intervalMs);
  }
}
