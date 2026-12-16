import {
  ConflictException,
  Injectable,
  NotFoundException,
  UnprocessableEntityException,
} from '@nestjs/common';
import { z } from 'zod';
import { audit, DbService } from '../db.service';

export const REQUIRED_DOCUMENTS = ['permis', 'carte_grise', 'agrement', 'assurance'] as const;

export const dossierSchema = z.object({
  licenseNumber: z.string().trim().min(3).max(40),
  vehicle: z.object({
    plate: z.string().trim().toUpperCase().min(3).max(20),
    model: z.string().trim().min(2).max(60),
    maxSeats: z.number().int().min(1).max(6),
  }),
  documents: z
    .array(z.object({ type: z.enum(REQUIRED_DOCUMENTS), ref: z.string().trim().min(1).max(300) }))
    .max(REQUIRED_DOCUMENTS.length)
    .refine((d) => new Set(d.map((x) => x.type)).size === d.length, 'pièce en double')
    .default([]),
});

export const decisionSchema = z.discriminatedUnion('decision', [
  z.object({ decision: z.literal('approved') }),
  z.object({ decision: z.literal('rejected'), reason: z.string().trim().min(5).max(500) }),
]);

export const stateSchema = z.enum(['draft', 'submitted', 'approved', 'rejected']).default('submitted');

const SELECT = `
  SELECT d.id, d.driver_id AS "driverId", u.display_name AS "driverName", d.state,
         d.license_number AS "licenseNumber", d.documents, d.decision_reason AS "decisionReason",
         d.decided_at AS "decidedAt",
         json_build_object('plate', v.plate, 'model', v.model, 'maxSeats', v.max_seats) AS vehicle,
         COALESCE((SELECT json_agg(json_build_object('decision', h.decision, 'reason', h.reason,
                     'decidedBy', h.decided_by, 'decidedAt', h.decided_at) ORDER BY h.id)
                   FROM dossier_decisions h WHERE h.dossier_id = d.id), '[]') AS history
  FROM driver_dossiers d JOIN users u ON u.id = d.driver_id JOIN vehicles v ON v.id = d.vehicle_id`;

@Injectable()
export class DossiersService {
  constructor(private readonly db: DbService) {}

  async mine(driverId: string) {
    const { rows } = await this.db.query(`${SELECT} WHERE d.driver_id = $1`, [driverId]);
    if (!rows[0]) throw new NotFoundException('dossier_not_found');
    return rows[0];
  }

  async list(state: string) {
    return (await this.db.query(`${SELECT} WHERE d.state = $1 ORDER BY d.created_at LIMIT 100`, [state])).rows;
  }

  /** Crée ou corrige le dossier. Toute correction repasse en brouillon, donc par une nouvelle validation. */
  async save(driverId: string, input: z.infer<typeof dossierSchema>) {
    await this.db.tx(async (c) => {
      // Le verrou exclut une ouverture de course simultanée, qui exige un dossier approuvé.
      await c.query('SELECT 1 FROM driver_dossiers WHERE driver_id = $1 FOR UPDATE', [driverId]);
      const open = await c.query(`SELECT 1 FROM rides WHERE driver_id = $1 AND state = 'open'`, [driverId]);
      if (open.rowCount) throw new ConflictException('ride_open');

      // Un véhicule peut être partagé par plusieurs chauffeurs : on rattache l'existant sans le modifier.
      await c.query(
        'INSERT INTO vehicles (plate, model, max_seats) VALUES ($1,$2,$3) ON CONFLICT (plate) DO NOTHING',
        [input.vehicle.plate, input.vehicle.model, input.vehicle.maxSeats],
      );
      const vehicle = await c.query('SELECT id FROM vehicles WHERE plate = $1', [input.vehicle.plate]);
      const saved = await c.query(
        `INSERT INTO driver_dossiers (driver_id, vehicle_id, license_number, documents)
         VALUES ($1,$2,$3,$4)
         ON CONFLICT (driver_id) DO UPDATE
           SET vehicle_id = EXCLUDED.vehicle_id, license_number = EXCLUDED.license_number,
               documents = EXCLUDED.documents, state = 'draft'
           WHERE driver_dossiers.state <> 'submitted'
         RETURNING id`,
        [driverId, vehicle.rows[0].id, input.licenseNumber, JSON.stringify(input.documents)],
      );
      if (!saved.rows[0]) throw new ConflictException('dossier_under_review');
      await audit(c, driverId, 'dossier.save', saved.rows[0].id);
    });
    return this.mine(driverId);
  }

  async submit(driverId: string) {
    await this.db.tx(async (c) => {
      const { rows } = await c.query(
        'SELECT id, state, documents FROM driver_dossiers WHERE driver_id = $1 FOR UPDATE',
        [driverId],
      );
      const d = rows[0];
      if (!d) throw new NotFoundException('dossier_not_found');
      if (d.state !== 'draft') throw new ConflictException(`dossier_${d.state}`);
      const present = new Set(d.documents.map((x: { type: string }) => x.type));
      const missing = REQUIRED_DOCUMENTS.filter((t) => !present.has(t));
      if (missing.length) throw new UnprocessableEntityException({ error: 'missing_documents', missing });
      await c.query(`UPDATE driver_dossiers SET state = 'submitted' WHERE id = $1`, [d.id]);
      await audit(c, driverId, 'dossier.submit', d.id);
    });
    return this.mine(driverId);
  }

  async decide(adminId: string, dossierId: string, input: z.infer<typeof decisionSchema>) {
    const reason = input.decision === 'rejected' ? input.reason : null;
    await this.db.tx(async (c) => {
      // La garde sur l'état ne laisse passer qu'une seule de deux décisions simultanées.
      const { rowCount } = await c.query(
        `UPDATE driver_dossiers SET state = $2, decision_reason = $3, decided_by = $4, decided_at = now()
         WHERE id = $1 AND state = 'submitted'`,
        [dossierId, input.decision, reason, adminId],
      );
      if (!rowCount) {
        const found = await c.query('SELECT 1 FROM driver_dossiers WHERE id = $1', [dossierId]);
        if (!found.rowCount) throw new NotFoundException('dossier_not_found');
        throw new ConflictException('dossier_not_submitted');
      }
      await c.query(
        'INSERT INTO dossier_decisions (dossier_id, decision, reason, decided_by) VALUES ($1,$2,$3,$4)',
        [dossierId, input.decision, reason, adminId],
      );
      await audit(c, adminId, `dossier.${input.decision}`, dossierId);
    });
    return (await this.db.query(`${SELECT} WHERE d.id = $1`, [dossierId])).rows[0];
  }
}
