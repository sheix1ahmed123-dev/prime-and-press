import { apiRequest } from "../lib/api-client";

export interface WorkforcePage {
    items: Record<string, unknown>[];
    page: number;
    limit: number;
    hasMore: boolean;
    writesEnabled: boolean;
}

export const workforceService = {
    list(resource: string, page: number, branchId?: string) {
        const query = new URLSearchParams({
            page: String(page),
            limit: "25"
        });

        if (branchId) {
            query.set("branchId", branchId);
        }

        return apiRequest<WorkforcePage>(
            `/staff/workforce/${encodeURIComponent(resource)}?${query}`,
            { credentials: "include" }
        );
    },

    selfProfile() {
        return apiRequest<Record<string, unknown>>(
            "/staff/workforce/self/profile",
            { credentials: "include" }
        );
    }
};
