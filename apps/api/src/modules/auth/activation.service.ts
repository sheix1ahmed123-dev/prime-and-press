import type { Pool } from "pg";
import { randomBytes, createHash } from "node:crypto";
import { z } from "zod";
import { hashPassword } from "./password.js";
import {
  AuthorizationService,
  AuthorizationError
} from "../access/authorization.js";
import {
  ManagementError
} from "../organization/management.service.js";

const activationSchema = z.object({
  token: z.string().regex(/^[A-Za-z0-9_-]{43}$/),
  password: z.string().min(15).max(128)
}).strict();

function digest(token: string): Buffer {
  return createHash("sha256").update(token).digest();
}

export class ActivationService {
  private activeHashes = 0;

  constructor(
    private readonly runtimeDb: Pool,
    private readonly authDb: Pool,
    private readonly signingKey: Uint8Array
  ) {}

  async issue(
    accessToken: string,
    userId: unknown,
    requestId?: string
  ) {
    const id = z.string().uuid().parse(userId);

    const grant = await new AuthorizationService(
      this.runtimeDb,
      this.signingKey
    ).authorize(accessToken, "staff.users.invite");

    if (!grant.scope.companyWide) {
      throw new AuthorizationError(
        403, "COMPANY_SCOPE_REQUIRED"
      );
    }

    const client = await this.authDb.connect();

    try {
      await client.query("BEGIN");

      const target = await client.query(
        `SELECT id
         FROM identity.users
         WHERE company_id = $1
           AND id = $2
           AND status = 'INVITED'
         FOR UPDATE`,
        [grant.scope.companyId, id]
      );

      if (!target.rowCount) {
        throw new ManagementError(
          409, "ACCOUNT_NOT_INVITED"
        );
      }

      await client.query(
        `UPDATE identity.user_invitations
         SET revoked_at = CURRENT_TIMESTAMP,
             updated_at = CURRENT_TIMESTAMP
         WHERE company_id = $1
           AND user_id = $2
           AND used_at IS NULL
           AND revoked_at IS NULL`,
        [grant.scope.companyId, id]
      );

      const token = randomBytes(32).toString("base64url");

      const invitation = await client.query(
        `INSERT INTO identity.user_invitations (
           company_id, user_id,
           token_digest, expires_at, created_by
         )
         VALUES (
           $1,$2,$3,
           CURRENT_TIMESTAMP + INTERVAL '24 hours',
           $4
         )
         RETURNING id, expires_at`,
        [
          grant.scope.companyId,
          id,
          digest(token),
          grant.userId
        ]
      );

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id, actor_user_id,
           actor_type, action, resource_type,
           resource_id, request_id, result
         )
         VALUES (
           $1,$2,'STAFF','staff.users.invite',
           'users',$3,$4,'SUCCESS'
         )`,
        [
          grant.scope.companyId,
          grant.userId,
          id,
          requestId ?? null
        ]
      );

      await client.query("COMMIT");

      return {
        token,
        expiresAt: invitation.rows[0].expires_at
      };
    } catch (error) {
      await client.query("ROLLBACK").catch(() => {});
      throw error;
    } finally {
      client.release();
    }
  }

  async activate(input: unknown, requestId?: string) {
    const data = activationSchema.parse(input);

    const tokenDigest = digest(data.token);

    const candidate = await this.authDb.query(
      `SELECT i.id, i.company_id, i.user_id
       FROM identity.user_invitations i
       JOIN identity.users u
         ON u.company_id = i.company_id
        AND u.id = i.user_id
       WHERE i.token_digest = $1
         AND i.used_at IS NULL
         AND i.revoked_at IS NULL
         AND i.expires_at > CURRENT_TIMESTAMP
         AND u.status = 'INVITED'`,
      [tokenDigest]
    );

    const record = candidate.rows[0];

    if (!record) {
      throw new ManagementError(
        400, "INVALID_ACTIVATION"
      );
    }

    if (this.activeHashes >= 2) {
      throw new ManagementError(
        429, "TRY_AGAIN_LATER"
      );
    }

    let passwordHash: string;

    this.activeHashes++;

    try {
      passwordHash = await hashPassword(data.password);
    } finally {
      this.activeHashes--;
    }

    const client = await this.authDb.connect();

    try {
      await client.query("BEGIN");

      const user = await client.query(
        `SELECT id
         FROM identity.users
         WHERE company_id = $1
           AND id = $2
           AND status = 'INVITED'
         FOR UPDATE`,
        [record.company_id, record.user_id]
      );

      if (!user.rowCount) {
        throw new ManagementError(
          400, "INVALID_ACTIVATION"
        );
      }

      const consumed = await client.query(
        `UPDATE identity.user_invitations
         SET used_at = CURRENT_TIMESTAMP,
             updated_at = CURRENT_TIMESTAMP
         WHERE id = $1
           AND token_digest = $2
           AND used_at IS NULL
           AND revoked_at IS NULL
           AND expires_at > CURRENT_TIMESTAMP
         RETURNING id`,
        [record.id, tokenDigest]
      );

      if (!consumed.rowCount) {
        throw new ManagementError(
          400, "INVALID_ACTIVATION"
        );
      }

      await client.query(
        `INSERT INTO identity.user_credentials (
           company_id, user_id, password_hash
         )
         VALUES ($1,$2,$3)`,
        [
          record.company_id,
          record.user_id,
          passwordHash
        ]
      );

      await client.query(
        `UPDATE identity.users
         SET status = 'ACTIVE',
             activated_at = CURRENT_TIMESTAMP,
             auth_version = auth_version + 1,
             version = version + 1,
             updated_at = CURRENT_TIMESTAMP
         WHERE company_id = $1
           AND id = $2
           AND status = 'INVITED'`,
        [record.company_id, record.user_id]
      );

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id, actor_user_id,
           actor_type, action, resource_type,
           resource_id, request_id, result
         )
         VALUES (
           $1,$2,'STAFF','staff.users.activate',
           'users',$2,$3,'SUCCESS'
         )`,
        [
          record.company_id,
          record.user_id,
          requestId ?? null
        ]
      );

      await client.query("COMMIT");

      return { activated: true };
    } catch (error) {
      await client.query("ROLLBACK").catch(() => {});
      throw error;
    } finally {
      client.release();
    }
  }
}
