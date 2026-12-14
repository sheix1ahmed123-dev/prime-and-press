import type { Pool } from "pg";
import { AuthorizationService } from "../access/authorization.js";
import { SellingError } from "./selling.service.js";
import {
  kitchenProgressSchema,
  validKitchenTransition,
} from "./kitchen-dispatch.schemas.js";
import { aggregateKitchenStatus } from "./kitchen-status.js";

export class KitchenPreparationService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey:
      ConstructorParameters<typeof AuthorizationService>[1],
  ) {}

  async execute(
    token: string,
    raw: unknown,
    requestId?: string,
  ) {
    const input = kitchenProgressSchema.parse(raw);
    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE",
      );

      const auth = await new AuthorizationService(
        client as unknown as Pool,
        this.signingKey,
      ).authorize(
        token,
        input.status === "SERVED"
          ? "selling.orders.serve"
          : "selling.kitchen.prepare",
      );

      const companyId = auth.scope.companyId;
      const branchId = input.branchId;
      const actor = auth.userId;

      if (!auth.scope.companyWide &&
          !auth.scope.branchIds.includes(branchId)) {
        throw new SellingError(
          403, "BRANCH_ACCESS_DENIED",
          "Branch access denied",
        );
      }

      const reference = await client.query(
        `SELECT order_id
         FROM kitchen.tickets
         WHERE company_id = $1
           AND branch_id = $2 AND id = $3`,
        [companyId, branchId, input.ticketId],
      );

      if (!reference.rowCount) {
        throw new SellingError(
          404, "TICKET_NOT_FOUND",
          "Kitchen ticket not found",
        );
      }

      const orderId = reference.rows[0].order_id;

      // Lock order first to serialize station updates.

      const orderResult = await client.query(
        `SELECT id,status,payment_status,version
         FROM selling.orders
         WHERE company_id = $1
           AND branch_id = $2 AND id = $3
         FOR UPDATE`,
        [companyId, branchId, orderId],
      );

      const order = orderResult.rows[0];

      if (!order ||
          !["CONFIRMED","IN_PROGRESS","READY"]
            .includes(order.status) ||
          order.payment_status !== "UNPAID") {
        throw new SellingError(
          409, "ORDER_STATE_CONFLICT",
          "Order is not eligible for preparation",
        );
      }

      const ticketResult = await client.query(
        `SELECT id,status,version
         FROM kitchen.tickets
         WHERE company_id = $1
           AND branch_id = $2
           AND id = $3 AND order_id = $4
         FOR UPDATE`,
        [
          companyId, branchId,
          input.ticketId, orderId,
        ],
      );

      const ticket = ticketResult.rows[0];

      if (!ticket ||
          Number(ticket.version) !== input.version ||
          !validKitchenTransition(
            ticket.status,input.status,
          )) {
        throw new SellingError(
          409, "TICKET_STATE_CONFLICT",
          "Ticket changed or transition is invalid",
        );
      }

      const previousItemStatus =
        ticket.status === "QUEUED"
          ? "SENT"
          : ticket.status;

      const linesResult = await client.query(
        `SELECT
           t.id,
           t.order_item_id,
           t.status AS ticket_status,
           i.status AS item_status
         FROM kitchen.ticket_items t
         JOIN selling.order_items i
           ON i.company_id = t.company_id
          AND i.branch_id = t.branch_id
          AND i.id = t.order_item_id
          AND i.order_id = t.order_id
         WHERE t.company_id = $1
           AND t.branch_id = $2
           AND t.ticket_id = $3
           AND t.order_id = $4
         ORDER BY t.id
         FOR UPDATE OF t,i`,
        [
          companyId, branchId,
          input.ticketId, orderId,
        ],
      );

      const lines = linesResult.rows;

      if (!lines.length || lines.length > 100 ||
          lines.some(line =>
            line.ticket_status !== ticket.status ||
            line.item_status !== previousItemStatus
          )) {
        throw new SellingError(
          409, "TICKET_ITEMS_CONFLICT",
          "Ticket item states are inconsistent",
        );
      }

      const itemIds = lines.map(
        line => line.order_item_id,
      );

      if (new Set(itemIds).size !== itemIds.length) {
        throw new SellingError(
          409, "DUPLICATE_TICKET_ITEMS",
          "Duplicate order item assignment",
        );
      }

      const updatedTicketItems = await client.query(
        `UPDATE kitchen.ticket_items
         SET status = $5,
             version = version + 1
         WHERE company_id = $1
           AND branch_id = $2
           AND ticket_id = $3
           AND order_id = $4`,
        [
          companyId, branchId,
          input.ticketId, orderId,
          input.status,
        ],
      );

      const updatedOrderItems = await client.query(
        `UPDATE selling.order_items
         SET status = $5,
             version = version + 1
         WHERE company_id = $1
           AND branch_id = $2
           AND order_id = $3
           AND id = ANY($4::uuid[])
           AND status = $6`,
        [
          companyId, branchId, orderId,
          itemIds, input.status,
          previousItemStatus,
        ],
      );

      if (updatedTicketItems.rowCount !== lines.length ||
          updatedOrderItems.rowCount !== lines.length) {
        throw new SellingError(
          409, "ITEM_UPDATE_CONFLICT",
          "Item state changed",
        );
      }

      const updatedTicket = await client.query(
        `UPDATE kitchen.tickets
         SET status = $5,
             version = version + 1,
             updated_at = now()
         WHERE company_id = $1
           AND branch_id = $2
           AND id = $3 AND version = $4
         RETURNING id,status,version`,
        [
          companyId, branchId,
          input.ticketId, input.version,
          input.status,
        ],
      );

      if (!updatedTicket.rowCount) {
        throw new SellingError(
          409, "TICKET_UPDATE_CONFLICT",
          "Ticket update conflict",
        );
      }

      // Preserve append-only status history.

      await client.query(
        `INSERT INTO kitchen.ticket_status_history (
           company_id,branch_id,ticket_id,
           previous_status,new_status,actor_user_id
         )
         VALUES ($1,$2,$3,$4,$5,$6)`,
        [
          companyId, branchId, input.ticketId,
          ticket.status, input.status, actor,
        ],
      );

      await client.query(
        `INSERT INTO selling.order_item_status_history (
           company_id,branch_id,order_item_id,
           previous_status,new_status,
           actor_user_id,reason
         )
         SELECT $1,$2,id,$3,$4,$5,'Kitchen progress'
         FROM unnest($6::uuid[]) AS id`,
        [
          companyId, branchId,
          previousItemStatus, input.status,
          actor, itemIds,
        ],
      );

      // Aggregate all stations, not just current station.

      const allTickets = await client.query(
        `SELECT status
         FROM kitchen.tickets
         WHERE company_id = $1
           AND branch_id = $2 AND order_id = $3
         ORDER BY id
         LIMIT 101`,
        [companyId, branchId, orderId],
      );

      if (allTickets.rows.length > 100) {
        throw new SellingError(
          409, "TICKET_LIMIT_EXCEEDED",
          "Order ticket limit exceeded",
        );
      }

      const nextOrderStatus = aggregateKitchenStatus(
        allTickets.rows.map(row => row.status),
      );

      if (nextOrderStatus !== order.status) {
        const updated = await client.query(
          `UPDATE selling.orders
           SET status = $4,
               version = version + 1,
               updated_at = now()
           WHERE company_id = $1
             AND branch_id = $2 AND id = $3
             AND version = $5`,
          [
            companyId, branchId, orderId,
            nextOrderStatus, order.version,
          ],
        );

        if (!updated.rowCount) {
          throw new SellingError(
            409, "ORDER_UPDATE_CONFLICT",
            "Order update conflict",
          );
        }

        await client.query(
          `INSERT INTO selling.order_status_history (
             company_id,branch_id,order_id,
             previous_status,new_status,
             actor_user_id,reason
           )
           VALUES (
             $1,$2,$3,$4,$5,$6,'Kitchen progress'
           )`,
          [
            companyId, branchId, orderId,
            order.status, nextOrderStatus, actor,
          ],
        );
      }

      const result = {
        ticket: updatedTicket.rows[0],
        orderId,
        orderStatus: nextOrderStatus,
        updatedItems: lines.length,
        settlementEnabled: false,
      };

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id,actor_user_id,actor_type,
           action,resource_type,resource_id,
           request_id,result,before_data,after_data
         )
         VALUES (
           $1,$2,'STAFF','selling.kitchen.progress',
           'kitchen.tickets',$3,$4,'SUCCESS',
           $5::jsonb,$6::jsonb
         )`,
        [
          companyId, actor,
          input.ticketId, requestId ?? null,
          JSON.stringify({
            ticketStatus: ticket.status,
            orderStatus: order.status,
          }),
          JSON.stringify(result),
        ],
      );

      await client.query("COMMIT");

      return result;

    } catch (error) {
      await client.query("ROLLBACK");

      const code = (error as { code?: string }).code;

      if (["40001","40P01","23505"].includes(code ?? "")) {
        throw new SellingError(
          409, "PREPARATION_CONFLICT",
          "Concurrent preparation conflict",
        );
      }

      throw error;
    } finally {
      client.release();
    }
  }
}