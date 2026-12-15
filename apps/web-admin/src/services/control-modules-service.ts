import { apiRequest } from "../lib/api-client";
import {
  controlModuleConfig,
  type ControlResource
} from "./control-modules-config";

export interface ControlPage {
  items: Record<string, unknown>[];
  page: number;
  limit: number;
  hasMore: boolean;
  operationalWritesEnabled: false;
  surveySubmissionEnabled: false;
  complaintResolutionEnabled: false;
  correctiveActionClosureEnabled: false;
  maintenancePostingEnabled: false;
}

export async function listControlResource(
  resource: ControlResource,
  page: number,
  branchId?: string
): Promise<ControlPage> {
  const config = controlModuleConfig[resource];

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

  const result = await apiRequest<ControlPage>(
    `/staff/control-modules/${resource}?${query}`,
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
    result.surveySubmissionEnabled !== false ||
    result.complaintResolutionEnabled !== false ||
    result.correctiveActionClosureEnabled !== false ||
    result.maintenancePostingEnabled !== false
  ) {
    throw new Error("Unexpected restricted API response.");
  }

  return result;
}
