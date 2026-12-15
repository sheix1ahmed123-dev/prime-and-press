import { apiRequest } from "../lib/api-client";
import {
  integrationConfig,
  type IntegrationResource
} from "./integrations-config";

export interface IntegrationPage {
  items: Record<string, unknown>[];
  page: number;
  limit: number;
  hasMore: boolean;
  operationalWritesEnabled: false;
  externalExecutionEnabled: false;
  webhookProcessingEnabled: false;
  connectionActivationEnabled: false;
  apiClientAuthenticationEnabled: false;
}

export async function listIntegrationResource(
  resource: IntegrationResource,
  page: number,
  branchId?: string
): Promise<IntegrationPage> {
  const config = integrationConfig[resource];

  if (!config) {
    throw new Error("Unsupported control resource.");
  }

  if (!Number.isInteger(page) || page < 1 || page > 1000) {
    throw new Error("Invalid page.");
  }

  const query = new URLSearchParams({
    page: String(page),
    limit: "25"
  });

  if (config.scope === "BRANCH") {
    if (!branchId) {
      throw new Error("Branch selection required.");
    }

    query.set("branchId", branchId);
  }

  const result = await apiRequest<IntegrationPage>(
    `/staff/integrations/${resource}?${query}`,
    {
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
    result.externalExecutionEnabled !== false ||
    result.webhookProcessingEnabled !== false ||
    result.connectionActivationEnabled !== false ||
    result.apiClientAuthenticationEnabled !== false
  ) {
    throw new Error("Unexpected restricted API response.");
  }

  return result;
}
