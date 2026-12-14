import { apiRequest } from "../lib/api-client";
import { authService } from "./auth-service";

export type SellingRow = Record<string, unknown>;

export interface SellingPage {
  items: SellingRow[];
  page: number;
  limit: number;
  hasMore: boolean;
}

async function read(path: string, params: Record<string, string>) {
  const query = new URLSearchParams(params);

  return apiRequest<SellingPage>(
    `${path}?${query.toString()}`,
    { credentials: "include" },
  );
}

export const sellingService = {
  async workspace() {
    const identity = await authService.me();
    const branches = await authService.branches();
    const company = await authService.company();

    return {
      identity,
      branches: branches.items,
      currency: company.default_currency,
    };
  },

  resource(resource: string, branchId: string, page = 1) {
    return read(`/staff/selling/${resource}`, {
      branchId,
      page: String(page),
      limit: "50",
    });
  },

  catalog(resource: string, branchId?: string, page = 1) {
    return read(`/staff/catalog/${resource}`, {
      ...(branchId ? { branchId } : {}),
      page: String(page),
      limit: "50",
    });
  },

  workflow(resource: "orders" | "tickets", branchId: string, page = 1) {
    return read("/staff/selling/workflow/list", {
      resource,
      branchId,
      page: String(page),
      limit: "50",
    });
  },

  detail(resource: "orders" | "tickets", branchId: string, id: string) {
    const query = new URLSearchParams({ resource, branchId, id });

    return apiRequest<Record<string, unknown>>(
      `/staff/selling/workflow/detail?${query}`,
      { credentials: "include" },
    );
  },

  operations(resource: "sessions" | "shifts", branchId: string) {
    return read("/staff/selling/operations/list", {
      resource,
      branchId,
      page: "1",
      limit: "50",
    });
  },
};