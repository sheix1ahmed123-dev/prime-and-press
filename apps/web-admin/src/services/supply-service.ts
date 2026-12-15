import { apiRequest } from "../lib/api-client";

export type SupplyRecord = Record<string, unknown>;

export type SupplyPage = {
  items: SupplyRecord[];
  page: number;
  limit: number;
  hasMore: boolean;
  dataAvailability:
    "RECORDS_AVAILABLE" | "NO_RECORDS";
  stockPostingEnabled: boolean;
  transferPostingEnabled: boolean;
  financialPostingEnabled: boolean;
  settlementEnabled: boolean;
};

export const supplyService = {
  list(
    resource: string,
    page: number,
    branchId?: string,
  ) {
    const query = new URLSearchParams({
      page: String(page),
      limit: "25",
    });

    if (branchId) {
      query.set("branchId", branchId);
    }

    return apiRequest<SupplyPage>(
      `/staff/supply-chain/${encodeURIComponent(resource)}?${query}`,
      { credentials: "include" },
    );
  },
};
