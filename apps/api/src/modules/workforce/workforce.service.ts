import type { Pool } from "pg";
import { z } from "zod";

import {
    AuthorizationService
} from "../access/authorization.js";

import {
    SellingError
} from "../selling/selling.service.js";

import {
    workforceResources
} from "./workforce-resources.js";

const querySchema = z.object({
    page: z.coerce.number().int().min(1).max(1000).default(1),
    limit: z.coerce.number().int().min(1).max(100).default(25),
    branchId: z.string().uuid().optional()
}).strict();

export class WorkforceService {
    private readonly authorization: AuthorizationService;

    constructor(
        private readonly db: Pool,
        signingKey: Uint8Array
    ) {
        this.authorization =
            new AuthorizationService(db, signingKey);
    }

    async list(
        token: string,
        resource: string,
        rawQuery: unknown
    ) {
        if (!Object.prototype.hasOwnProperty.call(
            workforceResources, resource
        )) {
            throw new SellingError(
                404,
                "RESOURCE_NOT_FOUND",
                "Unknown workforce resource"
            );
        }

        const definition = workforceResources[resource]!;

        const query = querySchema.parse(rawQuery);

        const authorization =
            await this.authorization.authorize(
                token,
                definition.permission
            );

        const scope = authorization.scope;

        const values: unknown[] = [scope.companyId];

        let where = "company_id = $1";

        if (definition.scope === "BRANCH") {
            if (!query.branchId) {
                throw new SellingError(
                    400,
                    "BRANCH_REQUIRED",
                    "Branch selection is required"
                );
            }

            if (
                !scope.companyWide &&
                !scope.branchIds.includes(query.branchId)
            ) {
                throw new SellingError(
                    403,
                    "BRANCH_FORBIDDEN",
                    "Branch access denied"
                );
            }

            values.push(query.branchId);
            where += " AND branch_id = $2";
        } else {
            if (!scope.companyWide) {
                throw new SellingError(
                    403,
                    "COMPANY_SCOPE_REQUIRED",
                    "Company-wide access required"
                );
            }

            if (query.branchId) {
                throw new SellingError(
                    400,
                    "INVALID_BRANCH_FILTER",
                    "Branch filter is not supported"
                );
            }
        }

        values.push(query.limit + 1);
        const limitIndex = values.length;

        values.push((query.page - 1) * query.limit);
        const offsetIndex = values.length;

        // Identifiers come exclusively from the static registry.
        // All user-supplied values remain parameterized.

        const result = await this.db.query(
            `SELECT ${definition.columns.join(",")}
             FROM ${definition.table}
             WHERE ${where}
             ORDER BY id
             LIMIT $${limitIndex}
             OFFSET $${offsetIndex}`,
            values
        );

        return {
            items: result.rows.slice(0, query.limit),
            page: query.page,
            limit: query.limit,
            hasMore: result.rows.length > query.limit,
            writesEnabled: false,
            payrollPostingEnabled: false,
            salaryDisbursementEnabled: false
        };
    }

    async selfProfile(token: string) {
        const authorization =
            await this.authorization.authorize(
                token,
                "employee.self.read"
            );

        // Ownership is resolved from authenticated identity.
        // No employee ID is accepted from the client.

        const result = await this.db.query(
            `SELECT id,employee_number,display_name,
                    employment_status,hire_date
             FROM hr.employees
             WHERE company_id = $1
               AND user_id = $2
               AND employment_status = 'ACTIVE'
             LIMIT 2`,
            [
                authorization.scope.companyId,
                authorization.userId
            ]
        );

        if (result.rows.length !== 1) {
            throw new SellingError(
                404,
                "EMPLOYEE_PROFILE_NOT_FOUND",
                "No active employee profile is linked to this account"
            );
        }

        return result.rows[0];
    }
}
