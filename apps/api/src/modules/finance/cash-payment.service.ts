import { randomUUID } from "node:crypto";
import type { Pool } from "pg";
import { z } from "zod";
import { AuthorizationService } from "../access/authorization.js";
import { SellingError } from "../selling/selling.service.js";
import { calculateCashSettlement } from "./cash-settlement.js";
import { parseFinancialMinor } from "./financial-calculations.js";

type SigningKey = ConstructorParameters<typeof AuthorizationService>[1];

export const cashPaymentSchema = z.object({
  branchId: z.string().uuid(),
  orderId: z.string().uuid(),
  methodId: z.string().uuid(),
  version: z.number().int().positive().max(2147483646),
  idempotencyKey: z.string().uuid(),
  tenderedMinor: z.string().regex(/^(0|[1-9][0-9]{0,18})$/),
}).strict();

export class CashPaymentService {
  private readonly authorization: AuthorizationService;

  constructor(
    private readonly db: Pool,
    signingKey: SigningKey,
  ) {
    this.authorization = new AuthorizationService(db, signingKey);
  }

  async settle(
    token: string,
    rawInput: unknown,
    requestId?: string,
  ) {
    if (
      process.env.NODE_ENV !== "development" ||
      process.env.DB_HOST !== "127.0.0.1" ||
      process.env.DB_PORT !== "55432" ||
      process.env.DB_NAME !== "prime_and_press" ||
      process.env.ENABLE_VALIDATION_PAYMENTS !== "true"
    ) {
      throw new SellingError(
        503, "PAYMENT_DISABLED",
        "Cash settlement is restricted to validation",
      );
    }

    const input = cashPaymentSchema.parse(rawInput);

    const grant = await this.authorization.authorize(
      token, "selling.payments.settle",
    );

    const companyId = grant.scope.companyId;
    const branchId = input.branchId;
    const actor = grant.userId;

    if (
      !grant.scope.companyWide &&
      !grant.scope.branchIds.includes(branchId)
    ) {
      throw new SellingError(
        403, "BRANCH_FORBIDDEN", "Branch access denied",
      );
    }

    try {
      parseFinancialMinor(input.tenderedMinor);
    } catch {
      throw new SellingError(
        400, "INVALID_CASH_AMOUNT", "Invalid cash amount",
      );
    }

    const client = await this.db.connect();

    try {
      await client.query("BEGIN ISOLATION LEVEL SERIALIZABLE");
      await client.query("SET LOCAL lock_timeout = '5s'");
      await client.query("SET LOCAL statement_timeout = '10s'");

      const scope = [companyId, branchId, input.orderId];

      const orderResult = await client.query(
        `SELECT id,status,payment_status,version,channel,
                order_type,shift_id,currency_code,business_date,
                subtotal_minor::text,discount_minor::text,
                service_charge_minor::text,tax_minor::text,
                rounding_minor::text,total_minor::text
         FROM selling.orders
         WHERE company_id=$1 AND branch_id=$2 AND id=$3
         FOR UPDATE`,
        scope,
      );

      const order = orderResult.rows[0];

      if (!order) {
        throw new SellingError(
          404, "ORDER_NOT_FOUND", "Order not found",
        );
      }

      if (
        order.status !== "SERVED" ||
        order.payment_status !== "UNPAID" ||
        order.version !== input.version ||
        order.channel !== "POS" ||
        order.order_type !== "TAKEAWAY" ||
        !order.shift_id
      ) {
        throw new SellingError(
          409, "ORDER_NOT_SETTLEABLE",
          "Order is not eligible for cash settlement",
        );
      }

      const shiftResult = await client.query(
        `SELECT id
         FROM pos.shifts
         WHERE company_id=$1 AND branch_id=$2 AND id=$3
           AND cashier_id=$4 AND status='OPEN'
           AND currency_code=$5
         FOR UPDATE`,
        [
          companyId, branchId, order.shift_id,
          actor, order.currency_code,
        ],
      );

      if (shiftResult.rowCount !== 1) {
        throw new SellingError(
          409, "SHIFT_NOT_ELIGIBLE",
          "An eligible open cashier shift is required",
        );
      }

      const methodResult = await client.query(
        `SELECT id FROM payments.payment_methods
         WHERE company_id=$1 AND id=$2
           AND method_type='CASH'
           AND is_enabled=TRUE
           AND requires_external_confirmation=FALSE`,
        [companyId, input.methodId],
      );

      if (methodResult.rowCount !== 1) {
        throw new SellingError(
          400, "INVALID_PAYMENT_METHOD",
          "An enabled cash method is required",
        );
      }

      const existingBill = await client.query(
        `SELECT id FROM billing.bills
         WHERE company_id=$1 AND branch_id=$2 AND order_id=$3
           AND status IN ('DRAFT','FINALIZED')`,
        scope,
      );

      if (existingBill.rowCount) {
        throw new SellingError(
          409, "BILL_ALREADY_EXISTS",
          "Existing bill requires reconciliation",
        );
      }

      const linesResult = await client.query(
        `SELECT id,status,subtotal_minor::text,
                discount_minor::text,tax_minor::text,
                total_minor::text,recipe_version_id
         FROM selling.order_items
         WHERE company_id=$1 AND branch_id=$2 AND order_id=$3
         ORDER BY id
         FOR UPDATE`,
        scope,
      );

      const lines = linesResult.rows;

      if (
        !lines.length ||
        lines.length > 100 ||
        lines.some(line =>
          line.status !== "SERVED" ||
          line.discount_minor !== "0" ||
          line.tax_minor !== "0" ||
          (line.recipe_version_id !== null && process.env.ENABLE_VALIDATION_STOCK !== "true") ||
          line.total_minor !== line.subtotal_minor
        ) ||
        order.discount_minor !== "0" ||
        order.service_charge_minor !== "0" ||
        order.tax_minor !== "0" ||
        order.rounding_minor !== "0"
      ) {
        throw new SellingError(
          409, "UNSUPPORTED_BILL",
          "Order requires additional financial processing",
        );
      }

      const total = lines.reduce(
        (sum, line) => sum + BigInt(line.total_minor),
        0n,
      ).toString();

      if (
        total !== order.total_minor ||
        total !== order.subtotal_minor
      ) {
        throw new SellingError(
          409, "BILL_TOTAL_MISMATCH",
          "Order and line totals do not agree",
        );
      }

      let cash: ReturnType<typeof calculateCashSettlement>;

      try {
        cash = calculateCashSettlement({
          totalMinor: total,
          allocatedMinor: "0",
          tenderedMinor: input.tenderedMinor,
        });
      } catch {
        throw new SellingError(
          400, "INVALID_SETTLEMENT",
          "Cash amount cannot settle this bill",
        );
      }

      const billId = randomUUID();
      const attemptId = randomUUID();
      const paymentId = randomUUID();

      await client.query(
        `INSERT INTO billing.bills (
           id,company_id,branch_id,order_id,bill_number,
           currency_code,business_date,subtotal_minor,
           total_minor,created_by
         )
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$8,$9)`,
        [
          billId, companyId, branchId, input.orderId,
          "B-" + billId, order.currency_code,
          order.business_date, total, actor,
        ],
      );

      const insertedLines = await client.query(
        `INSERT INTO billing.bill_lines (
           company_id,branch_id,order_id,bill_id,
           order_item_id,name_snapshot,quantity,
           unit_price_minor,subtotal_minor,
           discount_minor,tax_minor,total_minor
         )
         SELECT company_id,branch_id,order_id,$4,
                id,item_name,quantity,unit_price_minor,
                subtotal_minor,discount_minor,tax_minor,total_minor
         FROM selling.order_items
         WHERE company_id=$1 AND branch_id=$2 AND order_id=$3
           AND status='SERVED'`,
        [...scope, billId],
      );

      if (insertedLines.rowCount !== lines.length) {
        throw new SellingError(
          409, "BILL_LINE_CONFLICT", "Bill lines changed",
        );
      }

      await client.query(
        `UPDATE billing.bills
         SET status='FINALIZED',finalized_at=now(),
             version=version+1
         WHERE company_id=$1 AND branch_id=$2 AND id=$3`,
        [companyId, branchId, billId],
      );

      await client.query(
        `INSERT INTO billing.bill_status_history (
           company_id,branch_id,bill_id,
           previous_status,new_status,actor_user_id
         )
         VALUES ($1,$2,$3,'DRAFT','FINALIZED',$4)`,
        [companyId, branchId, billId, actor],
      );

      await client.query(
        `INSERT INTO payments.payment_attempts (
           id,company_id,branch_id,bill_id,method_id,
           currency_code,amount_minor,idempotency_key
         )
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
        [
          attemptId, companyId, branchId, billId,
          input.methodId, order.currency_code,
          cash.amountMinor, input.idempotencyKey,
        ],
      );

      await client.query(
        `UPDATE payments.payment_attempts
         SET status='CONFIRMED',updated_at=now()
         WHERE company_id=$1 AND branch_id=$2 AND id=$3`,
        [companyId, branchId, attemptId],
      );

      await client.query(
        `INSERT INTO payments.payments (
           id,company_id,branch_id,attempt_id,method_id,
           currency_code,amount_minor,tendered_minor,
           change_minor,confirmation_reference,confirmed_by
         )
         VALUES ($1,$2,$3,$4,$5,$6,$7,$8,$9,$10,$11)`,
        [
          paymentId, companyId, branchId, attemptId,
          input.methodId, order.currency_code,
          cash.amountMinor, cash.tenderedMinor,
          cash.changeMinor, "CASH-" + paymentId, actor,
        ],
      );

      await client.query(
        `INSERT INTO payments.payment_allocations (
           company_id,branch_id,payment_id,bill_id,
           currency_code,amount_minor
         )
         VALUES ($1,$2,$3,$4,$5,$6)`,
        [
          companyId, branchId, paymentId, billId,
          order.currency_code, cash.amountMinor,
        ],
      );

      await client.query(
        `INSERT INTO pos.cash_movements (
           company_id,branch_id,shift_id,movement_type,
           amount_minor,payment_id,actor_user_id,idempotency_key
         )
         VALUES ($1,$2,$3,'SALE',$4,$5,$6,$7)`,
        [
          companyId, branchId, order.shift_id,
          cash.amountMinor, paymentId, actor,
          input.idempotencyKey,
        ],
      );

      const updated = await client.query(
        `UPDATE selling.orders
         SET status='COMPLETED',payment_status='PAID',
             version=version+1,updated_at=now()
         WHERE company_id=$1 AND branch_id=$2 AND id=$3
           AND version=$4
           AND status='SERVED' AND payment_status='UNPAID'
         RETURNING id,status,payment_status,version`,
        [...scope, input.version],
      );

      if (updated.rowCount !== 1) {
        throw new SellingError(
          409, "ORDER_UPDATE_CONFLICT", "Order changed",
        );
      }

      let stockMovementCount = 0;

      if (lines.some(line => line.recipe_version_id !== null)) {
        try {
          const posted = await client.query(
            `SELECT inventory.post_validation_sale_consumption(
               $1::uuid,$2::uuid,$3::uuid,$4::uuid
             ) AS movement_count`,
            [...scope, actor],
          );

          stockMovementCount =
            Number(posted.rows[0]?.movement_count);

          if (!Number.isInteger(stockMovementCount) ||
              stockMovementCount < 1) {
            throw new Error("Invalid inventory posting result");
          }
        } catch (error) {
          const code = (error as { code?: string }).code;

          if (code === "PP001") {
            throw new SellingError(
              409,
              "INSUFFICIENT_STOCK",
              "Insufficient recipe ingredient stock",
            );
          }

          if (code === "PP002") {
            throw new SellingError(
              409,
              "UNSUPPORTED_STOCK_CONFIGURATION",
              "Inventory configuration requires review",
            );
          }

          throw error;
        }
      }

      await client.query(
        `INSERT INTO selling.order_status_history (
           company_id,branch_id,order_id,previous_status,
           new_status,actor_user_id,reason
         )
         VALUES ($1,$2,$3,'SERVED','COMPLETED',$4,
                 'Cash settlement')`,
        [...scope, actor],
      );

      const result = {
        billId,
        paymentId,
        attemptId,
        order: updated.rows[0],
        currencyCode: order.currency_code,
        ...cash,
        stockMovementCount,
        validationOnly: true,
        financialPostingEnabled: false,
        externalPaymentEnabled: false,
      };

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id,actor_user_id,actor_type,
           action,resource_type,resource_id,
           request_id,result,before_data,after_data
         )
         VALUES (
           $1,$2,'STAFF','selling.payments.settle',
           'selling.orders',$3,$4,'SUCCESS',
           $5::jsonb,$6::jsonb
         )`,
        [
          companyId, actor, input.orderId,
          requestId ?? null,
          JSON.stringify({
            status: order.status,
            paymentStatus: order.payment_status,
          }),
          JSON.stringify(result),
        ],
      );

      await client.query("COMMIT");

      return result;

    } catch (error) {
      await client.query("ROLLBACK");

      const code = (error as { code?: string }).code;

      if (["40001","40P01","23505","55P03"].includes(code ?? "")) {
        throw new SellingError(
          409, "SETTLEMENT_CONFLICT",
          "Duplicate or concurrent settlement conflict",
        );
      }

      throw error;

    } finally {
      client.release();
    }
  }
}
