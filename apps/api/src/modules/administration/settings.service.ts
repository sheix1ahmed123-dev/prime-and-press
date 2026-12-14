import type { Pool } from "pg";
import { z } from "zod";
import {
  AuthorizationService,
  AuthorizationError
} from "../access/authorization.js";
import {
  ManagementError
} from "../organization/management.service.js";

const schemas = {
  "general.support_email": z.string().trim().email().max(254),
  "general.support_phone": z.string().trim().max(32),
  "general.website": z.string().url().max(500)
    .refine(value => /^https?:\/\//i.test(value)),
  "general.receipt_footer": z.string().trim().max(500)
};

const keys = Object.keys(schemas);

const inputSchema = z.object({
  key: z.enum([
    "general.support_email",
    "general.support_phone",
    "general.website",
    "general.receipt_footer"
  ]),
  value: z.string(),
  version: z.number().int().nonnegative()
}).strict();

export class SettingsService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey: Uint8Array
  ) {}

  async list(token: string) {
    const grant = await new AuthorizationService(
      this.db,
      this.signingKey
    ).authorize(token, "settings.general.read");

    if (!grant.scope.companyWide) {
      throw new AuthorizationError(
        403, "COMPANY_SCOPE_REQUIRED"
      );
    }

    const result = await this.db.query(
      `SELECT id, setting_key, value_json, version
       FROM configuration.system_settings
       WHERE company_id = $1
         AND branch_id IS NULL
         AND is_system = FALSE
         AND setting_key = ANY($2::text[])
       ORDER BY setting_key`,
      [grant.scope.companyId, keys]
    );

    return result.rows;
  }

  async save(
    token: string,
    input: unknown,
    requestId?: string
  ) {
    const data = inputSchema.parse(input);
    const value = schemas[data.key].parse(data.value);

    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE"
      );

      const grant = await new AuthorizationService(
        client as unknown as Pool,
        this.signingKey
      ).authorize(token, "settings.general.update");

      if (!grant.scope.companyWide) {
        throw new AuthorizationError(
          403, "COMPANY_SCOPE_REQUIRED"
        );
      }

      const companyId = grant.scope.companyId;

      const previous = await client.query(
        `SELECT id, setting_key, value_json, version,
                is_system
         FROM configuration.system_settings
         WHERE company_id = $1
           AND branch_id IS NULL
           AND setting_key = $2`,
        [companyId, data.key]
      );

      const before = previous.rows[0] ?? null;

      if (before?.is_system) {
        throw new AuthorizationError(
          403, "PROTECTED_SETTING"
        );
      }

      let result;

      if (!before && data.version === 0) {
        result = await client.query(
          `INSERT INTO configuration.system_settings (
             company_id, setting_key,
             value_json, created_by
           )
           VALUES ($1,$2,$3::jsonb,$4)
           RETURNING id, setting_key,
                     value_json, version`,
          [
            companyId,
            data.key,
            JSON.stringify(value),
            grant.userId
          ]
        );
      } else if (before && before.version === data.version) {
        result = await client.query(
          `UPDATE configuration.system_settings
           SET value_json = $3::jsonb,
               version = version + 1,
               updated_at = CURRENT_TIMESTAMP
           WHERE company_id = $1
             AND setting_key = $2
             AND branch_id IS NULL
             AND is_system = FALSE
             AND version = $4
           RETURNING id, setting_key,
                     value_json, version`,
          [
            companyId,
            data.key,
            JSON.stringify(value),
            data.version
          ]
        );
      } else {
        throw new ManagementError(
          409, "RESOURCE_CONFLICT"
        );
      }

      const record = result.rows[0];

      if (!record) {
        throw new ManagementError(
          409, "RESOURCE_CONFLICT"
        );
      }

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id, actor_user_id,
           actor_type, action, resource_type,
           resource_id, request_id, result,
           before_data, after_data
         )
         VALUES (
           $1,$2,'STAFF','settings.general.update',
           'system_settings',$3,$4,'SUCCESS',
           $5::jsonb,$6::jsonb
         )`,
        [
          companyId,
          grant.userId,
          record.id,
          requestId ?? null,
          before ? JSON.stringify({
            key: before.setting_key,
            version: before.version
          }) : null,
          JSON.stringify({
            key: record.setting_key,
            version: record.version
          })
        ]
      );

      await client.query("COMMIT");
      return record;
    } catch (error) {
      await client.query("ROLLBACK").catch(() => {});

      const code = (error as { code?: string }).code;

      if (["23505", "40001", "40P01"].includes(code ?? "")) {
        throw new ManagementError(
          409, "RESOURCE_CONFLICT"
        );
      }

      throw error;
    } finally {
      client.release();
    }
  }
}
