import { apiRequest } from "../lib/api-client";

export type FinanceRow = Record<string, unknown>;

export interface FinancePage {
  items: FinanceRow[];
  page: number;
  limit: number;
  hasMore: boolean;
  financialPostingEnabled: boolean;
  aggregationEnabled: boolean;
  settlementEnabled: boolean;
  dataAvailability: string;
}

export interface FinanceQuery {
  branchId?: string;
  from?: string;
  to?: string;
  page: number;
  limit: number;
}

export const financeService = {
  list(resource: string, query: FinanceQuery) {
    const params = new URLSearchParams({
      page: String(query.page),
      limit: String(query.limit),
    });

    if (query.branchId) {
      params.set("branchId", query.branchId);
    }

    if (query.from) params.set("from", query.from);
    if (query.to) params.set("to", query.to);

    return apiRequest<FinancePage>(
      `/staff/finance/${resource}?${params.toString()}`,
      { credentials: "include" },
    );
  },
};
