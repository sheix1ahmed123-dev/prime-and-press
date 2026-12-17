import { createHash } from "node:crypto";
import type { Pool, PoolClient } from "pg";

import type {
  PublicOrderInput,
} from "./public-ordering.schemas.js";

type PriceRow = {
  company_id: string;
  branch_id: string;
  currency_code: string;
  item_id: string;
  item_name: string;
  variant_id: string;
  variant_name: string;
  amount_minor: string;
};

type SubmitRow = {
  intake_id: string;
  intake_status: string;
  duplicate: boolean;
};

type StatusRow = {
  intake_id: string;
  status: string;
  selling_order_id: string | null;
  created_at: Date;
};

export class PublicOrderingError extends Error {
  constructor(
    readonly code: string,
    message: string,
    readonly status: number,
  ) {
    super(message);
  }
}

export class PublicOrderingService {
  constructor(private readonly db: Pool) {}

  async branches() {
    const result = await this.db.query(
      `SELECT
         b.id,
         b.name,
         b.currency_code
       FROM organization.branches b
       WHERE b.status = 'ACTIVE'
       ORDER BY b.name, b.id`,
    );

    return result.rows.map(row => ({
      id: String(row.id),
      name: String(row.name),
      currencyCode: String(row.currency_code),
    }));
  }

  async menu(branchId: string) {
    const branch = await this.db.query(
      `SELECT id, name, currency_code
       FROM organization.branches
       WHERE id = $1
         AND status = 'ACTIVE'
       LIMIT 1`,
      [branchId],
    );

    if (!branch.rowCount) {
      return null;
    }

    const currencyCode =
      String(branch.rows[0].currency_code);

    const result = await this.db.query(
      `SELECT
         i.id AS item_id,
         i.name AS item_name,
         i.description,
         c.id AS category_id,
         c.name AS category_name,
         v.id AS variant_id,
         v.name AS variant_name,
         p.amount_minor::text AS amount_minor
       FROM menu.item_variants v
       JOIN menu.items i
         ON i.company_id = v.company_id
        AND i.id = v.item_id
       JOIN menu.categories c
         ON c.company_id = i.company_id
        AND c.id = i.category_id
       JOIN menu.branch_prices p
         ON p.company_id = v.company_id
        AND p.variant_id = v.id
        AND p.branch_id = $1
        AND p.currency_code = $2
       JOIN menu.branch_availability a
         ON a.company_id = v.company_id
        AND a.variant_id = v.id
        AND a.branch_id = $1
       WHERE v.status = 'ACTIVE'
         AND i.status = 'ACTIVE'
         AND c.status = 'ACTIVE'
         AND a.is_available = true
         AND p.effective_from <= transaction_timestamp()
         AND (
           p.effective_to IS NULL
           OR p.effective_to > transaction_timestamp()
         )
       ORDER BY
         c.sort_order,
         c.name,
         i.name,
         v.name,
         v.id`,
      [branchId, currencyCode],
    );

    const seen = new Set<string>();

    const items = result.rows.map(row => {
      const variantId = String(row.variant_id);

      if (seen.has(variantId)) {
        throw new PublicOrderingError(
          "AMBIGUOUS_PRICE",
          "Multiple effective prices found",
          409,
        );
      }

      seen.add(variantId);

      return {
        itemId: String(row.item_id),
        name: String(row.item_name),
        description:
          row.description == null
            ? undefined
            : String(row.description),
        categoryId: String(row.category_id),
        category: String(row.category_name),
        variantId,
        variant: String(row.variant_name),
        amountMinor: String(row.amount_minor),
      };
    });

    return {
      branch: {
        id: String(branch.rows[0].id),
        name: String(branch.rows[0].name),
        currencyCode,
      },
      items,
    };
  }

  private async resolvePrices(
    client: PoolClient,
    branchId: string,
    variantIds: string[],
  ): Promise<PriceRow[]> {
    const result = await client.query<PriceRow>(
      `SELECT
         b.company_id,
         b.id AS branch_id,
         b.currency_code,
         i.id AS item_id,
         i.name AS item_name,
         v.id AS variant_id,
         v.name AS variant_name,
         p.amount_minor::text AS amount_minor
       FROM organization.branches b
       JOIN menu.item_variants v
         ON v.company_id = b.company_id
       JOIN menu.items i
         ON i.company_id = v.company_id
        AND i.id = v.item_id
       JOIN menu.categories c
         ON c.company_id = i.company_id
        AND c.id = i.category_id
       JOIN menu.branch_prices p
         ON p.company_id = b.company_id
        AND p.branch_id = b.id
        AND p.variant_id = v.id
        AND p.currency_code = b.currency_code
       JOIN menu.branch_availability a
         ON a.company_id = b.company_id
        AND a.branch_id = b.id
        AND a.variant_id = v.id
       WHERE b.id = $1
         AND b.status = 'ACTIVE'
         AND v.id = ANY($2::uuid[])
         AND v.status = 'ACTIVE'
         AND i.status = 'ACTIVE'
         AND c.status = 'ACTIVE'
         AND a.is_available = true
         AND p.effective_from <= transaction_timestamp()
         AND (
           p.effective_to IS NULL
           OR p.effective_to > transaction_timestamp()
         )
       ORDER BY v.id, p.effective_from DESC`,
      [branchId, variantIds],
    );

    const byVariant = new Map<string, PriceRow>();

    for (const row of result.rows) {
      if (byVariant.has(row.variant_id)) {
        throw new PublicOrderingError(
          "AMBIGUOUS_PRICE",
          "Multiple effective prices found",
          409,
        );
      }

      byVariant.set(row.variant_id, row);
    }

    if (byVariant.size !== variantIds.length) {
      throw new PublicOrderingError(
        "ITEM_UNAVAILABLE",
        "One or more items are no longer available",
        409,
      );
    }

    return variantIds.map(id => byVariant.get(id)!);
  }

  async resolveQr(token: string) {
    const digest = createHash("sha256")
      .update(token)
      .digest();

    const result = await this.db.query(
      `SELECT *
       FROM public_ordering.resolve_table_qr(
         $1::bytea
       )`,
      [digest],
    );

    const row = result.rows[0];

    if (!row) {
      return null;
    }

    return {
      branchId: String(row.branch_id),
      branchName: String(row.branch_name),
      currencyCode: String(row.currency_code),
      tableId: String(row.table_id),
      tableCode: String(row.table_code),
      tableName: String(row.table_name),
    };
  }
  async submit(
    input: PublicOrderInput,
    idempotencyKey: string,
  ) {
    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE",
      );

      const prices = await this.resolvePrices(
        client,
        input.branchId,
        input.items.map(item => item.variantId),
      );

      const firstPrice = prices[0];

      if (!firstPrice) {
        throw new PublicOrderingError(
          "ITEM_UNAVAILABLE",
          "No orderable items were resolved",
          409,
        );
      }

      const companyId = firstPrice.company_id;
      const currencyCode = firstPrice.currency_code;

      let subtotalMinor = 0n;

      const snapshots = input.items.map(item => {
        const price = prices.find(
          row => row.variant_id === item.variantId,
        );

        if (!price) {
          throw new PublicOrderingError(
            "ITEM_UNAVAILABLE",
            "One or more items are no longer available",
            409,
          );
        }

        const unitPriceMinor =
          BigInt(price.amount_minor);

        const lineSubtotal =
          unitPriceMinor * BigInt(item.quantity);

        subtotalMinor += lineSubtotal;

        return {
          itemId: price.item_id,
          variantId: item.variantId,
          itemName: price.item_name,
          variantName: price.variant_name,
          quantity: item.quantity,
          unitPriceMinor: unitPriceMinor.toString(),
          instructions: item.instructions ?? null,
        };
      });

      /*
       * Digest deliberately represents the CLIENT REQUEST,
       * not current server pricing.
       *
       * Therefore retrying the same customer request with the
       * same key remains idempotent even if menu price changes.
       */
      const canonicalPayload = JSON.stringify({
        branchId: input.branchId,
        orderType: input.orderType,
        qrToken:
          input.orderType === "DINE_IN"
            ? input.qrToken
            : null,
        customer: {
          name: input.customer.name,
          phone: input.customer.phone,
        },
        notes: input.notes ?? null,
        items: input.items.map(item => ({
          variantId: item.variantId,
          quantity: item.quantity,
          instructions: item.instructions ?? null,
        })),
      });

      const requestDigest = createHash("sha256")
        .update(canonicalPayload)
        .digest();

      const result = await client.query<SubmitRow>(
        `SELECT *
         FROM public_ordering.submit_order(
           $1::uuid,
           $2::varchar,
           $3::varchar,
           $4::varchar,
           $5::varchar,
           $6::bytea,
           $7::jsonb
         )`,
        [
          input.branchId,
          input.customer.name,
          input.customer.phone,
          input.notes ?? null,
          idempotencyKey,
          requestDigest,
          JSON.stringify(snapshots),
        ],
      );

      const row = result.rows[0];

      if (!row) {
        throw new PublicOrderingError(
          "ORDER_SUBMISSION_FAILED",
          "Order could not be submitted",
          500,
        );
      }

      let table:
        | {
            id: string;
            code: string;
            name: string;
          }
        | null = null;

      if (input.orderType === "DINE_IN") {
        const qrToken = input.qrToken;

        if (!qrToken) {
          throw new PublicOrderingError(
            "TABLE_QR_REQUIRED",
            "Scan a valid table QR code for dine-in",
            400,
          );
        }

        const qrDigest = createHash("sha256")
          .update(qrToken)
          .digest();

        const dineIn = await client.query(
          `SELECT *
           FROM public_ordering.attach_dine_in_context(
             $1::uuid,
             $2::varchar,
             $3::bytea
           )`,
          [
            row.intake_id,
            idempotencyKey,
            qrDigest,
          ],
        );

        const tableRow = dineIn.rows[0];

        if (!tableRow) {
          throw new PublicOrderingError(
            "TABLE_QR_INVALID",
            "Table QR code is invalid or unavailable",
            409,
          );
        }

        table = {
          id: String(tableRow.table_id),
          code: String(tableRow.table_code),
          name: String(tableRow.table_name),
        };
      }

      await client.query("COMMIT");

      return {
        submissionId: String(row.intake_id),
        status: String(row.intake_status),
        subtotalMinor: subtotalMinor.toString(),
        currencyCode,
        orderType: input.orderType,
        table,
        duplicate: Boolean(row.duplicate),
      };
    } catch (error: unknown) {
      await client.query("ROLLBACK").catch(() => undefined);

      const dbError = error as {
        code?: string;
        message?: string;
      };

      if (
        dbError.code === "23505" &&
        dbError.message?.includes("Idempotency")
      ) {
        throw new PublicOrderingError(
          "IDEMPOTENCY_CONFLICT",
          "Idempotency key already used for another request",
          409,
        );
      }

      throw error;
    } finally {
      client.release();
    }
  }

  async status(
    submissionId: string,
    idempotencyKey: string,
  ) {
    const result = await this.db.query<StatusRow>(
      `SELECT *
       FROM public_ordering.order_status(
         $1::uuid,
         $2::varchar
       )`,
      [
        submissionId,
        idempotencyKey,
      ],
    );

    const row = result.rows[0];

    if (!row) {
      return null;
    }

    return {
      submissionId: String(row.intake_id),
      status: String(row.status),
      orderId:
        row.selling_order_id == null
          ? null
          : String(row.selling_order_id),
      createdAt: row.created_at,
    };
  }
}
