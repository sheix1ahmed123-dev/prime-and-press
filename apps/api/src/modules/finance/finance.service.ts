import type { Pool } from "pg";
import { z } from "zod";
import { AuthorizationService } from "../access/authorization.js";
import { SellingError } from "../selling/selling.service.js";

const metricFields =
  "id,business_date,currency_code,source_watermark,calculated_at,is_complete";

const definitions = {
  accounts: {
    table: "finance.accounts",
    permission: "finance.accounts.read",
    fields: "id,parent_id,code,name,account_type,normal_side,is_postable,status,version::text",
    branchScoped: false,
    dated: false,
    order: "code,id",
  },
  "fiscal-years": {
    table: "finance.fiscal_years",
    permission: "finance.periods.read",
    fields: "id,name,starts_on,ends_on,status,version::text",
    branchScoped: false,
    dated: false,
    order: "starts_on DESC,id",
  },
  periods: {
    table: "finance.financial_periods",
    permission: "finance.periods.read",
    fields: "id,fiscal_year_id,name,starts_on,ends_on,status,version::text",
    branchScoped: false,
    dated: false,
    order: "starts_on DESC,id",
  },
  journals: {
    table: "finance.journal_entries",
    permission: "finance.journals.read",
    fields: "id,period_id,journal_number,business_date,currency_code,description,status,posted_at,version::text",
    branchScoped: true,
    dated: true,
    order: "business_date DESC,id",
  },
  sales: {
    table: "analytics.daily_sales_metrics",
    permission: "analytics.metrics.read",
    fields: metricFields + ",order_count::text,gross_sales_minor::text,discount_minor::text,tax_minor::text,net_sales_minor::text,refund_minor::text",
    branchScoped: true,
    dated: true,
    order: "business_date DESC,id",
  },
  products: {
    table: "analytics.product_sales_metrics",
    permission: "analytics.metrics.read",
    fields: metricFields + ",variant_id,sold_quantity::text,sales_minor::text,cost_minor::text",
    branchScoped: true,
    dated: true,
    order: "business_date DESC,id",
  },
  payments: {
    table: "analytics.payment_metrics",
    permission: "analytics.metrics.read",
    fields: metricFields + ",payment_method_id,payment_count::text,confirmed_minor::text,refund_minor::text",
    branchScoped: true,
    dated: true,
    order: "business_date DESC,id",
  },
  inventory: {
    table: "analytics.inventory_metrics",
    permission: "analytics.metrics.read",
    fields: metricFields + ",ingredient_id,received_quantity::text,consumed_quantity::text,wasted_quantity::text,consumption_cost_minor::text",
    branchScoped: true,
    dated: true,
    order: "business_date DESC,id",
  },
  staff: {
    table: "analytics.staff_metrics",
    permission: "analytics.metrics.read",
    fields: metricFields + ",user_id,served_order_count::text,worked_seconds::text",
    branchScoped: true,
    dated: true,
    order: "business_date DESC,id",
  },
  tables: {
    table: "analytics.table_metrics",
    permission: "analytics.metrics.read",
    fields: metricFields + ",table_id,session_count::text,occupied_seconds::text,guest_count::text",
    branchScoped: true,
    dated: true,
    order: "business_date DESC,id",
  },
  kitchen: {
    table: "analytics.kitchen_metrics",
    permission: "analytics.metrics.read",
    fields: metricFields + ",station_id,completed_ticket_count::text,preparation_seconds::text",
    branchScoped: true,
    dated: true,
    order: "business_date DESC,id",
  },
  customers: {
    table: "analytics.customer_metrics",
    permission: "analytics.metrics.read",
    fields: metricFields + ",customer_count::text,returning_customer_count::text,loyalty_earned::text,loyalty_redeemed::text",
    branchScoped: true,
    dated: true,
    order: "business_date DESC,id",
  },
  reports: {
    table: "reporting.report_definitions",
    permission: "reporting.definitions.read",
    fields: "id,code,name,max_date_range_days,is_enabled,version::text",
    branchScoped: false,
    dated: false,
    order: "code,id",
  },
} as const;

export const financeResourceSchema = z.enum([
  "accounts","fiscal-years","periods","journals",
  "sales","products","payments","inventory",
  "staff","tables","kitchen","customers","reports",
]);

const dateSchema = z.iso.date();

export const financeQuerySchema = z.object({
  branchId: z.string().uuid().optional(),
  from: dateSchema.optional(),
  to: dateSchema.optional(),
  page: z.coerce.number().int().min(1).max(1000).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(25),
}).strict();

export function validateFinanceRange(from: string, to: string): void {
  const start = Date.parse(from + "T00:00:00Z");
  const end = Date.parse(to + "T00:00:00Z");

  if (
    !Number.isFinite(start) ||
    !Number.isFinite(end) ||
    end < start ||
    end - start > 365 * 86400000
  ) {
    throw new SellingError(
      400,"INVALID_DATE_RANGE",
      "Date range must contain at most 366 days."
    );
  }
}

type SigningKey = ConstructorParameters<typeof AuthorizationService>[1];

export class FinanceService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey: SigningKey,
  ) {}

  async list(token: string, rawResource: unknown, rawQuery: unknown) {
    const resource = financeResourceSchema.parse(rawResource);
    const query = financeQuerySchema.parse(rawQuery);
    const def = definitions[resource];

    const identity = await new AuthorizationService(
      this.db,this.signingKey
    ).authorize(token,def.permission);

    const scope = identity.scope;
    const values: unknown[] = [scope.companyId];
    const conditions = ["company_id=$1"];

    if (def.branchScoped) {
      if (!query.branchId) {
        throw new SellingError(400,"BRANCH_REQUIRED","Branch is required.");
      }

      if (
        !scope.companyWide &&
        !scope.branchIds.includes(query.branchId)
      ) {
        throw new SellingError(403,"BRANCH_FORBIDDEN","Branch access denied.");
      }

      values.push(query.branchId);
      conditions.push(`branch_id=$${values.length}`);
    } else {
      if (!scope.companyWide) {
        throw new SellingError(403,"COMPANY_SCOPE_REQUIRED","Company access required.");
      }

      if (query.branchId) {
        throw new SellingError(400,"UNEXPECTED_BRANCH","Branch filter is not supported.");
      }
    }

    if (def.dated) {
      if (!query.from || !query.to) {
        throw new SellingError(400,"DATE_RANGE_REQUIRED","Date range is required.");
      }

      validateFinanceRange(query.from,query.to);

      values.push(query.from);
      conditions.push(`business_date >= $${values.length}::date`);

      values.push(query.to);
      conditions.push(`business_date <= $${values.length}::date`);
    } else if (query.from || query.to) {
      throw new SellingError(400,"UNEXPECTED_DATE_RANGE","Date filter is not supported.");
    }

    values.push(query.limit + 1);
    const limitIndex = values.length;

    values.push((query.page - 1) * query.limit);
    const offsetIndex = values.length;

    const result = await this.db.query(
      `SELECT ${def.fields}
       FROM ${def.table}
       WHERE ${conditions.join(" AND ")}
       ORDER BY ${def.order}
       LIMIT $${limitIndex}
       OFFSET $${offsetIndex}`,
      values
    );

    return {
      items: result.rows.slice(0,query.limit),
      page: query.page,
      limit: query.limit,
      hasMore: result.rows.length > query.limit,
      financialPostingEnabled: false,
      aggregationEnabled: false,
      settlementEnabled: false,
      dataAvailability: result.rows.length
        ? "RECORDS_AVAILABLE"
        : "NO_RECORDS",
    };
  }
}
