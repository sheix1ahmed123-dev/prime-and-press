import { apiRequest } from "../lib/api-client";

export interface ChannelPage {
  items: Record<string, unknown>[];
  page: number;
  limit: number;
  hasMore: boolean;
  operationalWritesEnabled: false;
  publicOrderingEnabled: false;
}

export function listChannelResource(
  resource: string,
  page: number,
  branchId?: string
) {
  const query = new URLSearchParams({
    page: String(page),
    limit: "25"
  });

  if (branchId) {
    query.set("branchId", branchId);
  }

  return apiRequest<ChannelPage>(
    `/staff/customer-channels/${resource}?${query}`,
    { credentials: "include" }
  );
}
