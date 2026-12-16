import { Injectable } from '@nestjs/common';
import { config } from '../config';
import { DbService } from '../db.service';

export interface TaxiView {
  clientId: string;
  bookingId: string;
  ageSec: number | null;
  stale: boolean;
  [key: string]: unknown;
}

@Injectable()
export class TrackingService {
  constructor(private readonly db: DbService) {}

  /**
   * BF4-RG01 : la position exacte n'est donnée qu'aux groupes acceptés, jusqu'à la montée.
   * Le droit est relu dans la base à chaque diffusion : il n'y a pas d'abonnement à révoquer.
   */
  async views(scope: { rideId: string } | { clientId: string }): Promise<TaxiView[]> {
    const { rows } = await this.db.query(
      `SELECT b.client_id AS "clientId", b.id AS "bookingId", b.state, r.id AS "rideId",
              d.display_name AS "driverName", v.model AS "vehicleModel", v.plate,
              ST_X(r.last_position) AS lon, ST_Y(r.last_position) AS lat,
              r.last_position_at AS "measuredAt", r.last_seq::float8 AS seq,
              greatest(0, round(extract(epoch FROM now() - r.last_position_at)))::int AS "ageSec",
              COALESCE(now() - r.last_position_at > make_interval(secs => $3::float8), true) AS stale,
              round(greatest(0, b.pickup_progress - r.last_progress) * ST_Length(l.geom::geography)
                    / ($4::float8 / 3.6))::int AS "etaSec"
       FROM bookings b
       JOIN rides r ON r.id = b.ride_id
       JOIN lines l ON l.id = r.line_id
       JOIN vehicles v ON v.id = r.vehicle_id
       JOIN users d ON d.id = r.driver_id
       JOIN users c ON c.id = b.client_id AND c.state = 'active'
       WHERE b.state IN ('accepted', 'approaching')
         AND ($1::uuid IS NULL OR r.id = $1) AND ($2::uuid IS NULL OR b.client_id = $2)`,
      [
        'rideId' in scope ? scope.rideId : null,
        'clientId' in scope ? scope.clientId : null,
        config.positionTtlS,
        config.avgSpeedKmh,
      ],
    );
    return rows;
  }
}
