import { Logger, NotFoundException } from '@nestjs/common';
import { OnGatewayConnection, OnGatewayInit, WebSocketGateway, WebSocketServer } from '@nestjs/websockets';
import type { Server, Socket } from 'socket.io';
import { SessionService } from '../auth/session.service';
import { BookingsService } from '../bookings/bookings.service';
import { RidesService } from '../rides/rides.service';
import { ListenerService, NotificationMessage } from './listener.service';
import { PushService } from './push.service';
import { TaxiView, TrackingService } from './tracking.service';

const ACK_TIMEOUT_MS = 5000;
const room = (userId: string) => `user:${userId}`;

const orNull = <T>(p: Promise<T>) =>
  p.catch((e) => {
    if (e instanceof NotFoundException) return null;
    throw e;
  });
const taxiMessage = ({ clientId: _clientId, ...view }: TaxiView) => view;

/**
 * Du serveur vers l'application : `sync`, `taxi`, `notification`. Les commandes passent par HTTP.
 * Chaque utilisateur n'a qu'un salon, le sien, que le serveur choisit à partir du jeton.
 */
@WebSocketGateway({ maxHttpBufferSize: 10_000 })
export class RealtimeGateway implements OnGatewayInit, OnGatewayConnection {
  @WebSocketServer() private server!: Server;
  private readonly log = new Logger(RealtimeGateway.name);

  constructor(
    private readonly sessions: SessionService,
    private readonly listener: ListenerService,
    private readonly tracking: TrackingService,
    private readonly bookings: BookingsService,
    private readonly rides: RidesService,
    private readonly push: PushService,
  ) {}

  afterInit(server: Server) {
    server.use((socket, next) => {
      this.sessions.verify(socket.handshake.auth?.token).then(
        (session) => {
          socket.data = session;
          next();
        },
        (e) => next(new Error(e.status ? e.message : 'server_error')),
      );
    });
    this.listener.events.on('ride_position', (rideId) => this.guard(this.broadcastTaxi(rideId)));
    this.listener.events.on('notification', (n) => this.notify(n));
  }

  handleConnection(socket: Socket) {
    const { user, expiresAt } = socket.data as Awaited<ReturnType<SessionService['verify']>>;
    const expiry = setTimeout(() => socket.disconnect(true), expiresAt.getTime() - Date.now());
    socket.on('disconnect', () => clearTimeout(expiry));
    // Rejoindre avant de lire l'état : aucun événement ne se perd entre les deux.
    void socket.join(room(user.id));
    this.guard(this.sync(socket, user.id, user.role));
  }

  /** BF4-RG02 : l'état complet à chaque (re)connexion, avec les notifications manquées. */
  private async sync(socket: Socket, userId: string, role: string) {
    const missed = await this.push.missed(userId);
    const state =
      role === 'driver'
        ? { ride: await orNull(this.rides.current(userId)), bookings: await this.bookings.forDriver(userId) }
        : role === 'client'
          ? {
              booking: await orNull(this.bookings.current(userId)),
              taxi: (await this.tracking.views({ clientId: userId })).map(taxiMessage)[0] ?? null,
            }
          : {};
    socket.timeout(ACK_TIMEOUT_MS).emit('sync', { ...state, missed }, (err: Error | null) => {
      if (!err) this.guard(this.push.markDelivered(missed.map((n) => n.id)));
    });
  }

  private async broadcastTaxi(rideId: string) {
    if (!this.server.sockets.sockets.size) return;
    for (const view of await this.tracking.views({ rideId }))
      this.server.to(room(view.clientId)).emit('taxi', taxiMessage(view));
  }

  /** Remise considérée comme faite dès qu'un appareil de l'utilisateur a accusé réception. */
  private notify({ userId, ...message }: NotificationMessage) {
    this.server
      .to(room(userId))
      .timeout(ACK_TIMEOUT_MS)
      .emit('notification', message, (_err: Error | null, acks?: unknown[]) => {
        if (acks?.length) this.guard(this.push.markDelivered([message.id]));
      });
  }

  private guard(p: Promise<unknown>) {
    p.catch((e) => this.log.error(e.message));
  }
}
