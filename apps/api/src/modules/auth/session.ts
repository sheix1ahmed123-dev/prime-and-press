import type { Pool } from "pg";
import type { StaffClaims } from "./tokens.js";

export async function resolveActiveSession(
  db: Pool,
  claims: StaffClaims
) {
  const result = await db.query(
    `SELECT s.id AS session_id,
            s.company_id,
            s.user_id,
            s.mfa_verified_at,
            u.display_name,
            u.auth_version
     FROM identity.sessions s
     JOIN identity.users u
       ON u.company_id = s.company_id
      AND u.id = s.user_id
     JOIN organization.companies c
       ON c.id = s.company_id
     WHERE s.id = $1
       AND s.company_id = $2
       AND s.user_id = $3
       AND s.auth_version = $4
       AND u.auth_version = $4
       AND s.status = 'ACTIVE'
       AND s.revoked_at IS NULL
       AND s.expires_at > CURRENT_TIMESTAMP
       AND u.status = 'ACTIVE'
       AND c.status = 'ACTIVE'`,
    [
      claims.sid,
      claims.cid,
      claims.sub,
      claims.av
    ]
  );

  return result.rows[0] ?? null;
}
