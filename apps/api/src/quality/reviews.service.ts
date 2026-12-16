import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import { z } from 'zod';
import { DbService, isUniqueViolation } from '../db.service';

export const reviewSchema = z.object({
  rating: z.number().int().min(1).max(5),
  comment: z.string().trim().min(1).max(500).optional(),
});

@Injectable()
export class ReviewsService {
  constructor(private readonly db: DbService) {}

  /** BF5-US02 : un seul avis, par le client concerné, après un trajet terminé. */
  async create(clientId: string, bookingId: string, input: z.infer<typeof reviewSchema>) {
    try {
      const { rows } = await this.db.query(
        `INSERT INTO reviews (booking_id, author_id, driver_id, rating, comment)
         SELECT b.id, b.client_id, r.driver_id, $3, $4
         FROM bookings b JOIN rides r ON r.id = b.ride_id
         WHERE b.id = $1 AND b.client_id = $2 AND b.state = 'dropped'
         RETURNING id, rating, comment, created_at AS "createdAt"`,
        [bookingId, clientId, input.rating, input.comment ?? null],
      );
      if (rows[0]) return rows[0];
    } catch (e) {
      if (isUniqueViolation(e)) throw new ConflictException('already_reviewed');
      throw e;
    }
    const own = await this.db.query('SELECT 1 FROM bookings WHERE id = $1 AND client_id = $2', [bookingId, clientId]);
    if (!own.rowCount) throw new NotFoundException('booking_not_found');
    throw new ConflictException('trip_not_completed');
  }
}
