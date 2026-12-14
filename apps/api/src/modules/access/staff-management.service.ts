import type { Pool } from "pg";
import { z } from "zod";
import {
  AuthorizationService,
  AuthorizationError
} from "./authorization.js";
import {
  ManagementError
} from "../organization/management.service.js";

const profile = z.object({
  displayName: z.string().trim().min(1).max(150),
  phone: z.string().trim().max(32).nullable()
});

const createSchema = profile.extend({
  email: z.string().trim().email().max(254)
    .transform(value => value.toLowerCase())
}).strict();

const updateSchema = profile.extend({
  version: z.number().int().positive()
}).strict();

export class StaffManagementService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey: Uint8Array
  ) {}

  async save(
    token: string,
    input: unknown,
    userId?: unknown,
    requestId?: string
  ) {
    const creating = userId === undefined;

    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE"
      );

      const authorization = new AuthorizationService(
        client as unknown as Pool,
        this.signingKey
      );

      const action = creating
        ? "staff.users.create"
        : "staff.users.update";

      const grant = await authorization.authorize(
        token,
        action
      );

      if (!grant.scope.companyWide) {
        throw new AuthorizationError(
          403,
          "COMPANY_SCOPE_REQUIRED"
        );
      }

      const companyId = grant.scope.companyId;

      let before: unknown = null;
      let result;

      if (creating) {
        const data = createSchema.parse(input);

        result = await client.query(
          `INSERT INTO identity.users (
             company_id,
             email,
             normalized_email,
             display_name,
             phone,
             created_by
           )
           VALUES ($1,$2,$2,$3,$4,$5)
           RETURNING id, email, display_name,
                     phone, status, version`,
          [
            companyId,
            data.email,
            data.displayName,
            data.phone,
            grant.userId
          ]
        );

        if (result.rows[0]?.status !== "INVITED") {
          throw new Error("Unsafe initial account status");
        }
      } else {
        const id = z.string().uuid().parse(userId);
        const data = updateSchema.parse(input);

        const previous = await client.query(
          `SELECT id, email, display_name,
                  phone, status, version
           FROM identity.users
           WHERE company_id = $1
             AND id = $2`,
          [companyId, id]
        );

        before = previous.rows[0];

        if (!before) {
          throw new ManagementError(
            404,
            "RESOURCE_NOT_FOUND"
          );
        }

        result = await client.query(
          `UPDATE identity.users
           SET display_name = $3,
               phone = $4,
               version = version + 1,
               updated_at = CURRENT_TIMESTAMP
           WHERE company_id = $1
             AND id = $2
             AND version = $5
             AND status IN ('INVITED','ACTIVE')
           RETURNING id, email, display_name,
                     phone, status, version`,
          [
            companyId,
            id,
            data.displayName,
            data.phone,
            data.version
          ]
        );
      }

      const record = result.rows[0];

      if (!record) {
        throw new ManagementError(
          409,
          "RESOURCE_CONFLICT"
        );
      }

      const safeAudit = (value: unknown) => {
        if (!value) return null;

        const row = value as Record<string, unknown>;

        return JSON.stringify({
          id: row.id,
          status: row.status,
          version: row.version
        });
      };

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id, actor_user_id,
           actor_type, action, resource_type,
           resource_id, request_id, result,
           before_data, after_data
         )
         VALUES (
           $1,$2,'STAFF',$3,'users',
           $4,$5,'SUCCESS',$6::jsonb,$7::jsonb
         )`,
        [
          companyId,
          grant.userId,
          action,
          record.id,
          requestId ?? null,
          safeAudit(before),
          safeAudit(record)
        ]
      );

      await client.query("COMMIT");

      return record;
    } catch (error) {
      await client.query("ROLLBACK").catch(() => {});

      const code = (error as { code?: string }).code;

      if (["23505", "40001", "40P01"].includes(code ?? "")) {
        throw new ManagementError(
          409,
          "RESOURCE_CONFLICT"
        );
      }

      throw error;
    } finally {
      client.release();
    }
  }
}
