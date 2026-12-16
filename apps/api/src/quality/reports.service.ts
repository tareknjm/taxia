import { ConflictException, Injectable, NotFoundException } from '@nestjs/common';
import type { PoolClient } from 'pg';
import { z } from 'zod';
import { audit, DbService, isUniqueViolation } from '../db.service';

const text = z.string().trim().min(5).max(1000);
export const reportSchema = z.object({ reason: text });
export const noteSchema = z.object({ note: text });
export const closeSchema = z.object({ decision: text });
export const suspendSchema = z.object({ account: z.enum(['client', 'driver']), reason: text });
export const reinstateSchema = z.object({ reason: text });
export const reportStateSchema = z.enum(['open', 'in_review', 'closed']).default('open');

const AUTHOR_VIEW = `
  SELECT p.id, p.reference, p.booking_id AS "bookingId", b.reference AS "bookingReference", p.reason, p.state,
         p.decision, p.decided_at AS "decidedAt", p.created_at AS "createdAt"
  FROM reports p JOIN bookings b ON b.id = p.booking_id`;

const notify = (c: PoolClient, userId: string, event: string, payload: object) =>
  c.query('INSERT INTO notifications (user_id, event, payload) VALUES ($1, $2, $3)', [
    userId, event, JSON.stringify(payload),
  ]);

@Injectable()
export class ReportsService {
  constructor(private readonly db: DbService) {}

  /** BF5-US03 : signalement rattaché à une réservation du client. */
  async create(clientId: string, bookingId: string, reason: string) {
    try {
      const id = await this.db.tx(async (c) => {
        const { rows } = await c.query(
          `INSERT INTO reports (booking_id, author_id, reason)
           SELECT id, client_id, $3 FROM bookings WHERE id = $1 AND client_id = $2 RETURNING id`,
          [bookingId, clientId, reason],
        );
        if (!rows[0]) throw new NotFoundException('booking_not_found');
        await audit(c, clientId, 'report.create', rows[0].id);
        return rows[0].id as string;
      });
      return (await this.db.query(`${AUTHOR_VIEW} WHERE p.id = $1`, [id])).rows[0];
    } catch (e) {
      if (isUniqueViolation(e)) throw new ConflictException('report_already_open');
      throw e;
    }
  }

  /** Vue de l'auteur : état et décision, sans les notes internes ni le nom de l'agent. */
  async mine(clientId: string) {
    return (await this.db.query(`${AUTHOR_VIEW} WHERE p.author_id = $1 ORDER BY p.created_at DESC LIMIT 50`, [clientId]))
      .rows;
  }

  async list(state: string) {
    const { rows } = await this.db.query(
      `SELECT p.id, p.reference, b.reference AS "bookingReference", p.reason, p.state,
              a.display_name AS "agentName", p.created_at AS "createdAt"
       FROM reports p JOIN bookings b ON b.id = p.booking_id LEFT JOIN users a ON a.id = p.assigned_to
       WHERE p.state = $1 ORDER BY p.created_at LIMIT 100`,
      [state],
    );
    return rows;
  }

  /** Dossier complet du support : réservation, chronologie, actions et décisions sur les deux comptes. */
  async detail(id: string) {
    const { rows } = await this.db.query(
      `SELECT p.id, p.reference, p.reason, p.state, p.decision, p.created_at AS "createdAt",
              p.decided_at AS "decidedAt", dec.display_name AS "decidedBy",
              p.assigned_to AS "agentId", ag.display_name AS "agentName",
              json_build_object('id', b.id, 'reference', b.reference, 'state', b.state, 'partySize', b.party_size,
                'refusalReason', b.refusal_reason, 'label', l.label, 'direction', l.direction,
                'createdAt', b.created_at) AS booking,
              json_build_object('id', cl.id, 'name', cl.display_name, 'state', cl.state) AS client,
              json_build_object('id', dr.id, 'name', dr.display_name, 'state', dr.state, 'plate', v.plate) AS driver,
              (SELECT COALESCE(json_agg(json_build_object('kind', c.kind, 'by', u.display_name, 'result', c.result,
                        'at', c.created_at) ORDER BY c.created_at), '[]')
               FROM commands c JOIN users u ON u.id = c.actor_id WHERE c.booking_id = b.id) AS timeline,
              (SELECT COALESCE(json_agg(json_build_object('kind', x.kind, 'agent', u.display_name, 'note', x.note,
                        'at', x.at) ORDER BY x.id), '[]')
               FROM report_actions x JOIN users u ON u.id = x.agent_id WHERE x.report_id = p.id) AS actions,
              (SELECT COALESCE(json_agg(json_build_object('userId', d.user_id, 'decision', d.decision,
                        'reason', d.reason, 'agent', u.display_name, 'at', d.decided_at) ORDER BY d.id), '[]')
               FROM account_decisions d JOIN users u ON u.id = d.decided_by
               WHERE d.user_id IN (cl.id, dr.id)) AS "accountDecisions"
       FROM reports p
       JOIN bookings b ON b.id = p.booking_id
       JOIN rides r ON r.id = b.ride_id
       JOIN lines l ON l.id = r.line_id
       JOIN vehicles v ON v.id = r.vehicle_id
       JOIN users cl ON cl.id = b.client_id
       JOIN users dr ON dr.id = r.driver_id
       LEFT JOIN users ag ON ag.id = p.assigned_to
       LEFT JOIN users dec ON dec.id = p.decided_by
       WHERE p.id = $1`,
      [id],
    );
    if (!rows[0]) throw new NotFoundException('report_not_found');
    return rows[0];
  }

  /** Prend le dossier, ou le reprend à un autre agent ; le changement reste tracé. */
  async take(agentId: string, id: string) {
    await this.db.tx(async (c) => {
      const report = await this.lock(c, id);
      if (report.assigned_to === agentId) return;
      await c.query(`UPDATE reports SET state = 'in_review', assigned_to = $2 WHERE id = $1`, [id, agentId]);
      await this.act(c, agentId, id, 'take', null);
    });
    return this.detail(id);
  }

  async note(agentId: string, id: string, note: string) {
    await this.db.tx(async (c) => {
      await this.lockMine(c, agentId, id);
      await this.act(c, agentId, id, 'note', note);
    });
    return this.detail(id);
  }

  /** BF5-RG02 : la décision est consignée, puis le dossier est clos. */
  async close(agentId: string, id: string, decision: string) {
    await this.db.tx(async (c) => {
      const report = await this.lockMine(c, agentId, id);
      await c.query(
        `UPDATE reports SET state = 'closed', decision = $2, decided_by = $3, decided_at = now() WHERE id = $1`,
        [id, decision, agentId],
      );
      await this.act(c, agentId, id, 'close', decision);
      await notify(c, report.author_id, 'report.closed', { reportId: id, reference: report.reference, decision });
    });
    return this.detail(id);
  }

  /** Suspend une des deux parties du dossier ; le support ne peut viser aucun autre compte. */
  async suspend(agentId: string, id: string, input: z.infer<typeof suspendSchema>) {
    await this.db.tx(async (c) => {
      await this.lockMine(c, agentId, id);
      const { rows } = await c.query(
        `SELECT b.client_id AS client, r.driver_id AS driver
         FROM reports p JOIN bookings b ON b.id = p.booking_id JOIN rides r ON r.id = b.ride_id WHERE p.id = $1`,
        [id],
      );
      const userId = rows[0][input.account] as string;
      await this.setAccount(c, agentId, userId, 'suspended', input.reason, id);
      await this.act(c, agentId, id, 'suspend', `${input.account} : ${input.reason}`);
    });
    return this.detail(id);
  }

  async reinstate(agentId: string, userId: string, reason: string) {
    await this.db.tx((c) => this.setAccount(c, agentId, userId, 'reinstated', reason, null));
    return { id: userId, state: 'active' };
  }

  private async setAccount(
    c: PoolClient, agentId: string, userId: string, decision: 'suspended' | 'reinstated', reason: string,
    reportId: string | null,
  ) {
    const [from, to] = decision === 'suspended' ? ['active', 'suspended'] : ['suspended', 'active'];
    const { rowCount } = await c.query(
      `UPDATE users SET state = $3 WHERE id = $1 AND state = $2 AND role IN ('client', 'driver')`,
      [userId, from, to],
    );
    if (!rowCount) throw new ConflictException(`account_not_${from}`);
    await c.query(
      `INSERT INTO account_decisions (user_id, decision, reason, report_id, decided_by) VALUES ($1, $2, $3, $4, $5)`,
      [userId, decision, reason, reportId, agentId],
    );
    await audit(c, agentId, `account.${decision}`, userId);
    await notify(c, userId, `account.${decision}`, { reason });
  }

  private async lock(c: PoolClient, id: string) {
    const { rows } = await c.query(
      'SELECT state, assigned_to, author_id, reference FROM reports WHERE id = $1 FOR UPDATE',
      [id],
    );
    if (!rows[0]) throw new NotFoundException('report_not_found');
    if (rows[0].state === 'closed') throw new ConflictException('report_closed');
    return rows[0];
  }

  private async lockMine(c: PoolClient, agentId: string, id: string) {
    const report = await this.lock(c, id);
    if (report.assigned_to !== agentId) throw new ConflictException('report_not_assigned_to_you');
    return report;
  }

  private async act(c: PoolClient, agentId: string, id: string, kind: string, note: string | null) {
    await c.query('INSERT INTO report_actions (report_id, agent_id, kind, note) VALUES ($1, $2, $3, $4)', [
      id, agentId, kind, note,
    ]);
    await audit(c, agentId, `report.${kind}`, id);
  }
}
