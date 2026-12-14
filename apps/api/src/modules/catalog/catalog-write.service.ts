import type { Pool } from "pg";

import {
  AuthorizationService,
  AuthorizationError
} from "../access/authorization.js";

import {
  writeDefinitions,
  updateEnvelopeSchema
} from "./catalog-write.schemas.js";

import type {
  WriteResource
} from "./catalog-write.schemas.js";

export class CatalogWriteError extends Error {
  constructor(
    public readonly status: number,
    public readonly code: string
  ) {
    super(code);
  }
}

export class CatalogWriteService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey:
      ConstructorParameters<typeof AuthorizationService>[1]
  ) {}

  async save(
    token: string,
    resource: WriteResource,
    body: unknown,
    requestId: string | undefined,
    id?: string
  ) {
    const definition = writeDefinitions[resource];

    const envelope = id
      ? updateEnvelopeSchema.parse(body)
      : undefined;

    const input = envelope
      ? definition.update.parse(envelope.changes)
      : definition.create.parse(body);

    const entries = Object.entries(input)
      .filter(([,value]) => value !== undefined);

    if (entries.length === 0) {
      throw new CatalogWriteError(400,"EMPTY_CHANGES");
    }

    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE"
      );

      const authorization = new AuthorizationService(
        client as unknown as Pool,
        this.signingKey
      );

      const access = await authorization.authorize(
        token,
        definition.permission
      );

      if (!access.scope.companyWide) {
        throw new AuthorizationError(
          403,"PERMISSION_DENIED"
        );
      }

      const companyId = access.scope.companyId;

      // Validate supplier purchase measurement compatibility.
      if (resource === "supplier-ingredients" && !id) {
        const data = input as Record<string,unknown>;

        const compatible = await client.query(
          `SELECT i.id
           FROM inventory.ingredients i
           JOIN inventory.units base
             ON base.company_id = i.company_id
            AND base.id = i.base_unit_id
           JOIN inventory.units purchase
             ON purchase.company_id = i.company_id
            AND purchase.id = $3
           WHERE i.company_id = $1
             AND i.id = $2
             AND i.status = 'ACTIVE'
             AND base.status = 'ACTIVE'
             AND purchase.status = 'ACTIVE'
             AND base.dimension = purchase.dimension
             AND (
               base.id = purchase.id
               OR EXISTS (
                 SELECT 1
                 FROM inventory.unit_conversions c
                 WHERE c.company_id = i.company_id
                   AND c.from_unit_id = purchase.id
                   AND c.to_unit_id = base.id
               )
             )`,
          [companyId,data.ingredient_id,data.purchase_unit_id]
        );

        if (!compatible.rows[0]) {
          throw new CatalogWriteError(
            400,"INCOMPATIBLE_PURCHASE_UNIT"
          );
        }
      }


      const fields = entries.map(([key]) => key);
      const values = entries.map(([,value]) => value);

      let before: Record<string,unknown> | null = null;
      let saved: Record<string,unknown>;

      if (id && envelope) {
        const existing = await client.query(
          `SELECT id,version,${fields.join(",")}
           FROM ${definition.table}
           WHERE company_id = $1 AND id = $2
           FOR UPDATE`,
          [companyId,id]
        );

        if (!existing.rows[0]) {
          throw new CatalogWriteError(404,"RESOURCE_NOT_FOUND");
        }

        before = existing.rows[0];

        if (Number(existing.rows[0].version) !== envelope.version) {
          throw new CatalogWriteError(409,"VERSION_CONFLICT");
        }

        const tablesWithoutTimestamp: readonly string[] = ["suppliers.contacts","suppliers.addresses","suppliers.ingredients"];
        const timestampAssignment = tablesWithoutTimestamp.includes(definition.table)
          ? ""
          : ", updated_at = now()";

        const assignments = fields.map(
          (field,index) => `${field} = $${index + 1}`
        );

        const result = await client.query(
          `UPDATE ${definition.table}
           SET ${assignments.join(",")},
               version = version + 1
               ${timestampAssignment}
           WHERE company_id = $${values.length + 1}
             AND id = $${values.length + 2}
             AND version = $${values.length + 3}
           RETURNING id,version,${fields.join(",")}`,
          [...values,companyId,id,envelope.version]
        );

        if (!result.rows[0]) {
          throw new CatalogWriteError(409,"VERSION_CONFLICT");
        }

        saved = result.rows[0];
      } else {
        const columns = ["company_id",...fields];
        const parameters = columns.map(
          (_,index) => `$${index + 1}`
        );

        const result = await client.query(
          `INSERT INTO ${definition.table}
           (${columns.join(",")})
           VALUES (${parameters.join(",")})
           RETURNING id,version,${fields.join(",")}`,
          [companyId,...values]
        );

        saved = result.rows[0];
      }

      // Keep contact PII out of audit snapshots.
      function safeSnapshot(
        row: Record<string,unknown> | null
      ) {
        if (!row) return null;

        const copy = {...row};
        delete copy.email;
        delete copy.phone;
        delete copy.address_line;
        delete copy.postal_code;

        return JSON.stringify(copy);
      }

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id,actor_user_id,actor_type,
           action,resource_type,resource_id,
           request_id,result,before_data,after_data
         )
         VALUES (
           $1,$2,'STAFF',$3,$4,$5,$6,
           'SUCCESS',$7::jsonb,$8::jsonb
         )`,
        [
          companyId,
          access.userId,
          id ? "catalog.resource.update" : "catalog.resource.create",
          definition.table,
          saved.id,
          requestId ?? null,
          safeSnapshot(before),
          safeSnapshot(saved)
        ]
      );

      await client.query("COMMIT");

      return saved;
    } catch (error) {
      await client.query("ROLLBACK");

      const code = (error as {code?: string}).code;

      if (code === "23505" || code === "40001") {
        throw new CatalogWriteError(409,"RESOURCE_CONFLICT");
      }

      if (["23503","23514","23502","22001"].includes(code ?? "")) {
        throw new CatalogWriteError(400,"INVALID_RESOURCE_DATA");
      }

      throw error;
    } finally {
      client.release();
    }
  }
}
