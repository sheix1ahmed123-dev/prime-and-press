import type { Pool } from "pg";
import { z } from "zod";

import {
  verifyAccessToken
} from "../auth/tokens.js";

import {
  resolveActiveSession
} from "../auth/session.js";

import type {
  OrganizationReadScope
} from "../organization/organization.service.js";

const uuid = z.string().uuid();

const permissionCode = z.string()
  .max(128)
  .regex(/^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$/);

export interface PermissionGrant {
  scope_type: "COMPANY" | "BRANCH";
  branch_id: string | null;
  is_privileged: boolean;
  requires_approval: boolean;
}

export function resolvePermissionScope(
  companyId: string,
  grants: readonly PermissionGrant[],
  mfaVerified: boolean
): OrganizationReadScope | null {
  uuid.parse(companyId);

  const eligible = grants.filter((grant) =>
    !grant.requires_approval &&
    (!grant.is_privileged || mfaVerified)
  );

  const companyWide = eligible.some((grant) =>
    grant.scope_type === "COMPANY" &&
    grant.branch_id === null
  );

  const branchIds = [...new Set(
    eligible.flatMap((grant) =>
      grant.scope_type === "BRANCH" &&
      grant.branch_id !== null
        ? [uuid.parse(grant.branch_id)]
        : []
    )
  )];

  if (!companyWide && branchIds.length === 0) {
    return null;
  }

  return {
    companyId,
    companyWide,
    branchIds
  };
}

export function permitsBranch(
  scope: OrganizationReadScope,
  companyId: string,
  branchId: string
): boolean {
  return scope.companyId === companyId &&
    (
      scope.companyWide ||
      scope.branchIds.includes(branchId)
    );
}

export class AuthorizationError extends Error {
  constructor(
    public readonly status: 401 | 403,
    public readonly code: string
  ) {
    super(status === 401
      ? "Authentication required"
      : "Access denied");
  }
}

export class AuthorizationService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey: Uint8Array
  ) {}

  async authorize(
    accessToken: string,
    permission: string
  ) {
    const code = permissionCode.parse(permission);

    const claims = await verifyAccessToken(
      accessToken,
      this.signingKey
    ).catch(() => {
      throw new AuthorizationError(
        401,
        "INVALID_SESSION"
      );
    });

    const session = await resolveActiveSession(
      this.db,
      claims
    );

    if (!session) {
      throw new AuthorizationError(
        401,
        "INVALID_SESSION"
      );
    }

    const result = await this.db.query<PermissionGrant>(
      `SELECT DISTINCT
          a.scope_type,
          a.branch_id,
          r.is_privileged,
          p.requires_approval
       FROM access.user_role_assignments a
       JOIN access.roles r
         ON r.company_id = a.company_id
        AND r.id = a.role_id
       JOIN access.role_permissions rp
         ON rp.company_id = r.company_id
        AND rp.role_id = r.id
       JOIN access.permissions p
         ON p.id = rp.permission_id
       WHERE a.company_id = $1
         AND a.user_id = $2
         AND p.code = $3
         AND a.identity_domain = 'STAFF'
         AND r.identity_domain = 'STAFF'
         AND rp.identity_domain = 'STAFF'
         AND p.identity_domain = 'STAFF'
         AND a.revoked_at IS NULL
         AND a.granted_at <= CURRENT_TIMESTAMP
         AND rp.revoked_at IS NULL
         AND rp.granted_at <= CURRENT_TIMESTAMP
         AND r.status = 'ACTIVE'
         AND p.status = 'ACTIVE'
         AND (
           a.scope_type = 'COMPANY'
           OR (
             a.scope_type = 'BRANCH'
             AND EXISTS (
               SELECT 1
               FROM access.user_branch_assignments m
               JOIN organization.branches b
                 ON b.company_id = m.company_id
                AND b.id = m.branch_id
               JOIN organization.brands br
                 ON br.company_id = b.company_id
                AND br.id = b.brand_id
               WHERE m.id = a.branch_membership_id
                 AND m.company_id = a.company_id
                 AND m.user_id = a.user_id
                 AND m.branch_id = a.branch_id
                 AND m.status = 'ACTIVE'
                 AND m.revoked_at IS NULL
                 AND m.assigned_at <= CURRENT_TIMESTAMP
                 AND b.status = 'ACTIVE'
                 AND br.status = 'ACTIVE'
             )
           )
         )`,
      [claims.cid, claims.sub, code]
    );

    const scope = resolvePermissionScope(
      claims.cid,
      result.rows,
      session.mfa_verified_at !== null
    );

    if (!scope) {
      throw new AuthorizationError(
        403,
        "PERMISSION_DENIED"
      );
    }

    return {
      userId: claims.sub,
      sessionId: claims.sid,
      permission: code,
      scope
    };
  }
}
