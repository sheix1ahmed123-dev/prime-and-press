import type { Pool } from "pg";
import {
  AuthorizationService,
  AuthorizationError
} from "../access/authorization.js";
import {
  paginationSchema
} from "../organization/organization.schemas.js";

export class AdministrationService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey: Uint8Array
  ) {}

  async auditLogs(token: string, input: unknown) {
    const authorization = new AuthorizationService(
      this.db,
      this.signingKey
    );

    const grant = await authorization.authorize(
      token,
      "audit.events.read"
    );

    if (!grant.scope.companyWide) {
      throw new AuthorizationError(
        403,
        "COMPANY_SCOPE_REQUIRED"
      );
    }

    const { limit, offset } = paginationSchema.parse(input);

    const result = await this.db.query(
      `SELECT
         id,
         action,
         resource_type,
         resource_id,
         actor_type,
         actor_user_id,
         branch_id,
         request_id,
         result,
         occurred_at
       FROM audit.audit_events
       WHERE company_id = $1
       ORDER BY occurred_at DESC, id DESC
       LIMIT $2 OFFSET $3`,
      [grant.scope.companyId, limit + 1, offset]
    );

    return {
      items: result.rows.slice(0, limit),
      limit,
      offset,
      hasMore: result.rows.length > limit
    };
  }
}
