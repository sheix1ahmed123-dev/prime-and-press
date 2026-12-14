import type { Pool } from "pg";
import { randomBytes } from "node:crypto";
import { z } from "zod";
import { verifyAndConsumeMfa } from "./mfa.js";
import { LoginRateLimiter } from "./rate-limiter.js";

const completeLoginSchema = loginSchema.extend({
  mfaCode: z.string().regex(/^\d{6}$/).optional()
});

import {
  hashPassword,
  verifyPassword,
  loginSchema
} from "./password.js";

import {
  createRefreshToken,
  digestRefreshToken,
  issueAccessToken
} from "./tokens.js";

interface CredentialRecord {
  user_id: string;
  company_id: string;
  auth_version: number;
  password_hash: string;
  status: string;
}

interface VerifiedIdentity {
  userId: string;
  companyId: string;
  authVersion: number;
  passwordHash: string;
}

interface SessionRecord {
  id: string;
  expires_at: Date;
}

export class AuthenticationError extends Error {
  constructor() {
    super("Authentication failed");
  }
}

export class AuthenticationService {
  private readonly dummyHash: Promise<string>;
  private activeVerifications = 0;

  constructor(
    private readonly db: Pool,
    private readonly signingKey: Uint8Array,
    private readonly mfaEncryptionKey: Uint8Array,
    private readonly limiter: LoginRateLimiter
  ) {
    this.dummyHash = hashPassword(
      randomBytes(32).toString("base64url")
    );
  }

  private async verifyCredentials(
    input: unknown
  ): Promise<VerifiedIdentity> {
    const parsed = loginSchema.safeParse(input);

    if (!parsed.success) {
      throw new AuthenticationError();
    }

    // Bound concurrent expensive password operations.
    if (this.activeVerifications >= 2) {
      throw new AuthenticationError();
    }

    this.activeVerifications++;

    try {
      const result = await this.db.query<CredentialRecord>(
        `SELECT u.id AS user_id,
                u.company_id,
                u.auth_version,
                u.status,
                cr.password_hash
         FROM identity.users u
         JOIN organization.companies c
           ON c.id = u.company_id
         JOIN identity.user_credentials cr
           ON cr.company_id = u.company_id
          AND cr.user_id = u.id
         WHERE u.normalized_email = $1
           AND c.status = 'ACTIVE'
         LIMIT 2`,
        [parsed.data.email]
      );

      const record = result.rows.length === 1
        ? result.rows[0]
        : undefined;

      const hash = record?.password_hash ??
        await this.dummyHash;

      const valid = await verifyPassword(
        hash,
        parsed.data.password
      );

      if (!valid || !record || record.status !== "ACTIVE") {
        throw new AuthenticationError();
      }

      return {
        userId: record.user_id,
        companyId: record.company_id,
        authVersion: record.auth_version,
        passwordHash: record.password_hash
      };
    } finally {
      this.activeVerifications--;
    }
  }

  // Internal service only. Do not expose before
  // distributed throttling and audit integration.
  async login(input: unknown, trustedIp: string) {
    const parsed = completeLoginSchema.safeParse(input);

    if (!parsed.success) {
      throw new AuthenticationError();
    }

    if (!await this.limiter.allow(
      parsed.data.email,
      trustedIp
    )) {
      throw new AuthenticationError();
    }

    const identity = await this.verifyCredentials({
      email: parsed.data.email,
      password: parsed.data.password
    });

    const client = await this.db.connect();

    try {
      await client.query("BEGIN");

      // Revalidate credentials and account state before
      // creating a session.
      const current = await client.query(
        `SELECT u.id
         FROM identity.users u
         JOIN identity.user_credentials cr
           ON cr.company_id = u.company_id
          AND cr.user_id = u.id
         JOIN organization.companies c
           ON c.id = u.company_id
         WHERE u.id = $1
           AND u.company_id = $2
           AND u.auth_version = $3
           AND cr.password_hash = $4
           AND u.status = 'ACTIVE'
           AND c.status = 'ACTIVE'`,
        [
          identity.userId,
          identity.companyId,
          identity.authVersion,
          identity.passwordHash
        ]
      );

      if (current.rowCount !== 1) {
        throw new AuthenticationError();
      }

      // Fail closed for privileged identities or users
      // with an active MFA authenticator.
      const mfa = await client.query<{ required: boolean }>(
        `SELECT (
           EXISTS (
             SELECT 1
             FROM access.user_role_assignments a
             JOIN access.roles r
               ON r.company_id = a.company_id
              AND r.id = a.role_id
             WHERE a.company_id = $1
               AND a.user_id = $2
               AND a.revoked_at IS NULL
               AND r.status = 'ACTIVE'
               AND r.is_privileged = TRUE
           )
           OR EXISTS (
             SELECT 1
             FROM identity.mfa_authenticators m
             WHERE m.company_id = $1
               AND m.user_id = $2
               AND m.status = 'ACTIVE'
           )
         ) AS required`,
        [identity.companyId, identity.userId]
      );

      const mfaRequired = mfa.rows[0]?.required;

      if (typeof mfaRequired !== "boolean") {
        throw new AuthenticationError();
      }

      let mfaVerified = false;

      if (mfaRequired) {
        if (!parsed.data.mfaCode) {
          throw new AuthenticationError();
        }

        mfaVerified = await verifyAndConsumeMfa(
          client,
          identity.companyId,
          identity.userId,
          parsed.data.mfaCode,
          this.mfaEncryptionKey
        );

        if (!mfaVerified) {
          throw new AuthenticationError();
        }
      }

      const sessionResult = await client.query<SessionRecord>(
        `INSERT INTO identity.sessions (
           company_id,
           user_id,
           auth_version,
           mfa_verified_at,
           expires_at
         )
         VALUES (
           $1, $2, $3,
           CASE WHEN $4::boolean
             THEN CURRENT_TIMESTAMP
             ELSE NULL
           END,
           CURRENT_TIMESTAMP + INTERVAL '168 hours'
         )
         RETURNING id, expires_at`,
        [
          identity.companyId,
          identity.userId,
          identity.authVersion,
          mfaVerified
        ]
      );

      const session = sessionResult.rows[0];

      if (!session) {
        throw new AuthenticationError();
      }

      const refreshToken = createRefreshToken();

      await client.query(
        `INSERT INTO identity.refresh_tokens (
           company_id,
           session_id,
           token_digest,
           expires_at
         )
         VALUES ($1, $2, $3, $4)`,
        [
          identity.companyId,
          session.id,
          digestRefreshToken(refreshToken),
          session.expires_at
        ]
      );

      const accessToken = await issueAccessToken({
        sub: identity.userId,
        sid: session.id,
        cid: identity.companyId,
        av: identity.authVersion,
        domain: "STAFF"
      }, this.signingKey);

      await client.query("COMMIT");

      return {
        accessToken,
        refreshToken,
        sessionId: session.id,
        expiresAt: session.expires_at
      };
    } catch (error) {
      await client.query("ROLLBACK");
      throw error;
    } finally {
      client.release();
    }
  }
}
