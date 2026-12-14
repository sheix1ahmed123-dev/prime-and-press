import { apiRequest } from "../lib/api-client";

export type CatalogRow = Record<string, unknown> & {
  id: string;
  version?: number;
};

export interface CatalogPage {
  items: CatalogRow[];
  page: number;
  limit: number;
  hasMore: boolean;
}

export const catalogService = {
  list(resource: string, page: number, branchId?: string) {
    const query = new URLSearchParams({
      page: String(page),
      limit: "25"
    });

    if (branchId) query.set("branchId", branchId);

    return apiRequest<CatalogPage>(
      `/staff/catalog/${resource}?${query}`,
      { credentials: "include" }
    );
  },

  create(resource: string, body: Record<string, unknown>) {
    return apiRequest<CatalogRow>(
      `/staff/catalog/${resource}`,
      {
        method: "POST",
        credentials: "include",
        body: JSON.stringify(body)
      }
    );
  },

  update(
    resource: string,
    id: string,
    version: number,
    changes: Record<string, unknown>
  ) {
    return apiRequest<CatalogRow>(
      `/staff/catalog/${resource}/${encodeURIComponent(id)}`,
      {
        method: "PATCH",
        credentials: "include",
        body: JSON.stringify({ version, changes })
      }
    );
  }
};
