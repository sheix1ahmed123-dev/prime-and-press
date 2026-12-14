import type { Pool } from "pg";

import {
  createRefreshToken,
  digestRefreshToken,
  issueAccessToken
} from "./tokens.js";

import {
  AuthenticationError
} from "./authentication.service.js";

interface RefreshRecord {
  token_id: string;
  company_id: string;
  session_id: string;
  user_id: string;
  auth_version: number;
  consumed_at: Date | null;
  revoked_at: Date | null;
  session_status: string;
  eligible: boolean;
  expires_at: Date;
}

export class SessionLifecycleService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey: Uint8Array
  ) {}

  async refresh(rawToken: string) {
    let digest: Buffer;

    try {
      digest = digestRefreshToken(rawToken);
    } catch {
      throw new AuthenticationError();
    }

    const client = await this.db.connect();

    let committed = false;

    try {
      await client.query("BEGIN");

      const result = await client.query<RefreshRecord>(
        `SELECT
           t.id AS token_id,
           t.company_id,
           t.session_id,
           s.user_id,
           s.auth_version,
           t.consumed_at,
           t.revoked_at,
           s.status AS session_status,
           s.expires_at,
           (
             s.status = 'ACTIVE'
             AND s.revoked_at IS NULL
             AND s.expires_at > CURRENT_TIMESTAMP
             AND t.expires_at > CURRENT_TIMESTAMP
             AND u.status = 'ACTIVE'
             AND u.auth_version = s.auth_version
             AND c.status = 'ACTIVE'
             AND (
               s.mfa_verified_at IS NOT NULL
               OR (
                 NOT EXISTS (
                   SELECT 1
                   FROM access.user_role_assignments a
                   JOIN access.roles r
                     ON r.company_id = a.company_id
                    AND r.id = a.role_id
                   WHERE a.company_id = s.company_id
                     AND a.user_id = s.user_id
                     AND a.revoked_at IS NULL
                     AND r.status = 'ACTIVE'
                     AND r.is_privileged = TRUE
                 )
                 AND NOT EXISTS (
                   SELECT 1
                   FROM identity.mfa_authenticators m
                   WHERE m.company_id = s.company_id
                     AND m.user_id = s.user_id
                     AND m.status = 'ACTIVE'
                 )
               )
             )
           ) AS eligible
         FROM identity.refresh_tokens t
         JOIN identity.sessions s
           ON s.company_id = t.company_id
          AND s.id = t.session_id
         JOIN identity.users u
           ON u.company_id = s.company_id
          AND u.id = s.user_id
         JOIN organization.companies c
           ON c.id = s.company_id
         WHERE t.token_digest = $1
         FOR UPDATE OF s, t`,
        [digest]
      );

      const record = result.rows[0];

      if (!record) {
        throw new AuthenticationError();
      }

      // Previously consumed token: possible token theft.
      if (record.consumed_at !== null) {
        await client.query(
          `UPDATE identity.sessions
           SET status = 'COMPROMISED',
               revoked_at = CURRENT_TIMESTAMP,
               updated_at = CURRENT_TIMESTAMP
           WHERE company_id = $1
             AND id = $2
             AND status = 'ACTIVE'`,
          [record.company_id, record.session_id]
        );

        await client.query(
          `UPDATE identity.refresh_tokens
           SET revoked_at = CURRENT_TIMESTAMP,
               updated_at = CURRENT_TIMESTAMP
           WHERE company_id = $1
             AND session_id = $2
             AND revoked_at IS NULL
             AND consumed_at IS NULL`,
          [record.company_id, record.session_id]
        );

        await client.query("COMMIT");
        committed = true;

        throw new AuthenticationError();
      }

      if (!record.eligible || record.revoked_at !== null) {
        throw new AuthenticationError();
      }

      const consumed = await client.query(
        `UPDATE identity.refresh_tokens
         SET consumed_at = CURRENT_TIMESTAMP,
             updated_at = CURRENT_TIMESTAMP
         WHERE id = $1
           AND company_id = $2
           AND consumed_at IS NULL
           AND revoked_at IS NULL`,
        [record.token_id, record.company_id]
      );

      if (consumed.rowCount !== 1) {
        throw new AuthenticationError();
      }

      const nextToken = createRefreshToken();

      await client.query(
        `INSERT INTO identity.refresh_tokens (
           company_id,
           session_id,
           token_digest,
           parent_token_id,
           expires_at
         )
         SELECT company_id,
                id,
                $3,
                $4,
                expires_at
         FROM identity.sessions
         WHERE company_id = $1
           AND id = $2`,
        [
          record.company_id,
          record.session_id,
          digestRefreshToken(nextToken),
          record.token_id
        ]
      );

      const accessToken = await issueAccessToken({
        sub: record.user_id,
        sid: record.session_id,
        cid: record.company_id,
        av: record.auth_version,
        domain: "STAFF"
      }, this.signingKey);

      await client.query("COMMIT");
      committed = true;

      return {
        accessToken,
        refreshToken: nextToken,
        sessionId: record.session_id,
        expiresAt: record.expires_at
      };
    } catch (error) {
      if (!committed) {
        await client.query("ROLLBACK");
      }

      throw error;
    } finally {
      client.release();
    }
  }

  // Caller must supply identity from a verified session.
  async revokeSession(
    companyId: string,
    userId: string,
    sessionId: string
  ) {
    const client = await this.db.connect();

    try {
      await client.query("BEGIN");

      const result = await client.query(
        `UPDATE identity.sessions
         SET status = 'REVOKED',
             revoked_at = CURRENT_TIMESTAMP,
             updated_at = CURRENT_TIMESTAMP
         WHERE company_id = $1
           AND user_id = $2
           AND id = $3
           AND status = 'ACTIVE'`,
        [companyId, userId, sessionId]
      );

      if (result.rowCount === 1) {
        await client.query(
          `UPDATE identity.refresh_tokens
           SET revoked_at = CURRENT_TIMESTAMP,
               updated_at = CURRENT_TIMESTAMP
           WHERE company_id = $1
             AND session_id = $2
             AND revoked_at IS NULL
             AND consumed_at IS NULL`,
          [companyId, sessionId]
        );
      }

      await client.query("COMMIT");
    } catch (error) {
      await client.query("ROLLBACK");
      throw error;
    } finally {
      client.release();
    }
  }
}
