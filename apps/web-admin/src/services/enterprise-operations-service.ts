import { apiRequest } from "../lib/api-client";
import { enterpriseOperationsConfig } from "./enterprise-operations-config";

export type EnterpriseResource =
  keyof typeof enterpriseOperationsConfig;

export interface EnterprisePage {
  items: Record<string, unknown>[];
  page: number;
  limit: number;
  hasMore: boolean;
  operationalWritesEnabled: false;
  externalPmsIntegrationEnabled: false;
  productionFinalizationEnabled: false;
  folioPostingEnabled: false;
}

export async function listEnterpriseResource(
  resource: EnterpriseResource,
  page: number,
  branchId?: string
): Promise<EnterprisePage> {
  if (
    !Object.prototype.hasOwnProperty.call(
      enterpriseOperationsConfig,
      resource
    )
  ) {
    throw new Error("Unknown enterprise resource.");
  }

  const config = enterpriseOperationsConfig[resource];

  if (!Number.isInteger(page) || page < 1 || page > 1000) {
    throw new Error("Invalid page.");
  }

  const query = new URLSearchParams({
    page: String(page),
    limit: "25"
  });

  if (config.scope === "BRANCH") {
    if (
      !branchId ||
      !/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(branchId)
    ) {
      throw new Error("Valid branch selection required.");
    }

    query.set("branchId", branchId);
  } else if (branchId) {
    throw new Error("Company resources cannot use a branch filter.");
  }

  const result = await apiRequest<EnterprisePage>(
    `/staff/enterprise-operations/${resource}?${query}`,
    {
      method: "GET",
      credentials: "include",
      cache: "no-store"
    }
  );

  if (
    !Array.isArray(result.items) ||
    result.page !== page ||
    result.limit !== 25 ||
    typeof result.hasMore !== "boolean" ||
    result.operationalWritesEnabled !== false ||
    result.externalPmsIntegrationEnabled !== false ||
    result.productionFinalizationEnabled !== false ||
    result.folioPostingEnabled !== false
  ) {
    throw new Error("Unexpected enterprise API response.");
  }

  return result;
}
