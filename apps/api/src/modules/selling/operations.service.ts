import type { Pool, PoolClient } from "pg";
import { AuthorizationService } from "../access/authorization.js";
import { SellingError } from "./selling.service.js";
import {
  operationSchema,
  operationListSchema,
} from "./operations.schemas.js";

export class OperationsService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey:
      ConstructorParameters<typeof AuthorizationService>[1],
  ) {}

  private checkBranch(
    scope: {
      companyWide: boolean;
      branchIds: readonly string[];
    },
    branchId: string,
  ) {
    if (!scope.companyWide &&
        !scope.branchIds.includes(branchId)) {
      throw new SellingError(
        403, "BRANCH_ACCESS_DENIED", "Branch access denied",
      );
    }
  }

  private async lockTable(
    client: PoolClient,
    companyId: string,
    branchId: string,
    tableId: string,
  ) {
    const result = await client.query(
      `SELECT id,capacity,status
       FROM dining.tables
       WHERE company_id = $1
         AND branch_id = $2
         AND id = $3
       FOR UPDATE`,
      [companyId, branchId, tableId],
    );

    const table = result.rows[0];

    if (!table || table.status !== "ACTIVE") {
      throw new SellingError(
        409, "TABLE_UNAVAILABLE", "Active table required",
      );
    }

    return table;
  }

  private async ensureVacant(
    client: PoolClient,
    companyId: string,
    branchId: string,
    tableId: string,
  ) {
    const result = await client.query(
      `SELECT id
       FROM dining.table_session_members
       WHERE company_id = $1
         AND branch_id = $2
         AND table_id = $3
         AND released_at IS NULL`,
      [companyId, branchId, tableId],
    );

    if (result.rowCount) {
      throw new SellingError(
        409, "TABLE_OCCUPIED", "Table is already occupied",
      );
    }
  }

  async list(token: string, raw: unknown) {
    const input = operationListSchema.parse(raw);

    const permission = input.resource === "sessions"
      ? "selling.dining.read"
      : "selling.pos.read";

    const auth = await new AuthorizationService(
      this.db, this.signingKey,
    ).authorize(token, permission);

    this.checkBranch(auth.scope, input.branchId);

    const sql = input.resource === "sessions"
      ? `SELECT s.id,s.branch_id,s.guest_count,
                s.status,s.opened_at,s.version,
                ARRAY(
                  SELECT m.table_id
                  FROM dining.table_session_members m
                  WHERE m.company_id = s.company_id
                    AND m.branch_id = s.branch_id
                    AND m.session_id = s.id
                    AND m.released_at IS NULL
                  ORDER BY m.table_id
                ) AS table_ids
         FROM dining.table_sessions s
         WHERE s.company_id = $1 AND s.branch_id = $2
           AND s.status = 'OPEN'
         ORDER BY s.id LIMIT $3 OFFSET $4`
      : `SELECT id,branch_id,terminal_id,cashier_id,
                currency_code,business_date,
                opening_cash_minor::text,
                status,opened_at,version
         FROM pos.shifts
         WHERE company_id = $1 AND branch_id = $2
           AND status = 'OPEN'
         ORDER BY id LIMIT $3 OFFSET $4`;

    const result = await this.db.query(sql, [
      auth.scope.companyId,
      input.branchId,
      input.limit + 1,
      (input.page - 1) * input.limit,
    ]);

    return {
      items: result.rows.slice(0, input.limit),
      page: input.page,
      limit: input.limit,
      hasMore: result.rows.length > input.limit,
    };
  }

  async execute(
    token: string,
    raw: unknown,
    requestId?: string,
  ) {
    const input = operationSchema.parse(raw);

    const permission = input.operation === "open-shift"
      ? "selling.pos.write"
      : "selling.dining.write";

    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE",
      );

      const auth = await new AuthorizationService(
        client as unknown as Pool,
        this.signingKey,
      ).authorize(token, permission);

      const companyId = auth.scope.companyId;
      const branchId = input.branchId;
      const actor = auth.userId;

      this.checkBranch(auth.scope, branchId);

      const branchResult = await client.query(
        `SELECT id,currency_code,
                (
                  (now() AT TIME ZONE timezone)
                  - (business_day_cutoff - TIME '00:00')
                )::date::text AS business_date
         FROM organization.branches
         WHERE company_id = $1 AND id = $2
           AND status = 'ACTIVE'`,
        [companyId, branchId],
      );

      const branch = branchResult.rows[0];

      if (!branch) {
        throw new SellingError(
          400, "INVALID_BRANCH", "Active branch required",
        );
      }

      let result: Record<string, unknown>;
      let resourceType: string;
      let resourceId: string;

      // --------------------------------------
      // OPEN TABLE
      // --------------------------------------

      if (input.operation === "open-table") {
        const table = await this.lockTable(
          client, companyId, branchId, input.tableId,
        );

        if (input.guestCount > Number(table.capacity)) {
          throw new SellingError(
            400, "CAPACITY_EXCEEDED",
            "Guest count exceeds table capacity",
          );
        }

        await this.ensureVacant(
          client, companyId, branchId, input.tableId,
        );

        const session = await client.query(
          `INSERT INTO dining.table_sessions (
             id,company_id,branch_id,opened_by,
             guest_count,status
           )
           VALUES ($1,$2,$3,$4,$5,'OPEN')
           RETURNING id,branch_id,guest_count,
                     status,opened_at,version`,
          [
            input.sessionId, companyId, branchId,
            actor, input.guestCount,
          ],
        );

        await client.query(
          `INSERT INTO dining.table_session_members (
             company_id,branch_id,session_id,table_id
           )
           VALUES ($1,$2,$3,$4)`,
          [
            companyId, branchId,
            input.sessionId, input.tableId,
          ],
        );

        result = {
          ...session.rows[0],
          tableId: input.tableId,
        };

        resourceType = "dining.table_sessions";
        resourceId = input.sessionId;

      // --------------------------------------
      // ATOMIC TABLE TRANSFER
      // --------------------------------------

      } else if (input.operation === "transfer-table") {
        const sessionResult = await client.query(
          `SELECT id,status,guest_count,version
           FROM dining.table_sessions
           WHERE company_id = $1 AND branch_id = $2
             AND id = $3
           FOR UPDATE`,
          [companyId, branchId, input.sessionId],
        );

        const session = sessionResult.rows[0];

        if (!session || session.status !== "OPEN") {
          throw new SellingError(
            409, "SESSION_UNAVAILABLE", "Open session required",
          );
        }

        if (Number(session.version) !== input.version) {
          throw new SellingError(
            409, "VERSION_CONFLICT", "Session changed",
          );
        }

        // Consistent table lock order reduces deadlocks.
        const ids = [
          input.sourceTableId,
          input.destinationTableId,
        ].sort();

        let destinationCapacity = 0;

        for (const id of ids) {
          const table = await this.lockTable(
            client, companyId, branchId, id,
          );

          if (id === input.destinationTableId) {
            destinationCapacity = Number(table.capacity);
          }
        }

        const members = await client.query(
          `SELECT id,table_id
           FROM dining.table_session_members
           WHERE company_id = $1 AND branch_id = $2
             AND session_id = $3
             AND released_at IS NULL
           FOR UPDATE`,
          [companyId, branchId, input.sessionId],
        );

        // Multi-table merging is not enabled yet.
        if (members.rows.length !== 1 ||
            members.rows[0]?.table_id !== input.sourceTableId) {
          throw new SellingError(
            409, "INVALID_SOURCE",
            "Single occupied source table required",
          );
        }

        if (Number(session.guest_count) > destinationCapacity) {
          throw new SellingError(
            400, "CAPACITY_EXCEEDED",
            "Destination table capacity is insufficient",
          );
        }

        await this.ensureVacant(
          client, companyId, branchId,
          input.destinationTableId,
        );

        await client.query(
          `UPDATE dining.table_session_members
           SET released_at = now()
           WHERE company_id = $1 AND branch_id = $2
             AND id = $3 AND released_at IS NULL`,
          [companyId, branchId, members.rows[0].id],
        );

        await client.query(
          `INSERT INTO dining.table_session_members (
             company_id,branch_id,session_id,table_id
           )
           VALUES ($1,$2,$3,$4)`,
          [
            companyId, branchId, input.sessionId,
            input.destinationTableId,
          ],
        );

        await client.query(
          `INSERT INTO dining.table_transfers (
             id,company_id,branch_id,session_id,
             source_table_id,destination_table_id,
             actor_user_id,reason
           )
           VALUES ($1,$2,$3,$4,$5,$6,$7,$8)`,
          [
            input.transferId, companyId, branchId,
            input.sessionId, input.sourceTableId,
            input.destinationTableId, actor, input.reason,
          ],
        );

        const updated = await client.query(
          `UPDATE dining.table_sessions
           SET version = version + 1
           WHERE company_id = $1 AND branch_id = $2
             AND id = $3 AND version = $4
           RETURNING id,branch_id,guest_count,status,version`,
          [
            companyId, branchId,
            input.sessionId, input.version,
          ],
        );

        if (!updated.rowCount) {
          throw new SellingError(
            409, "VERSION_CONFLICT", "Session changed",
          );
        }

        result = {
          ...updated.rows[0],
          transferId: input.transferId,
          tableId: input.destinationTableId,
        };

        resourceType = "dining.table_transfers";
        resourceId = input.transferId;

      // --------------------------------------
      // OPEN ZERO-FLOAT POS SHIFT
      // --------------------------------------

      } else {
        const terminalResult = await client.query(
          `SELECT id,status
           FROM pos.terminals
           WHERE company_id = $1 AND branch_id = $2
             AND id = $3
           FOR UPDATE`,
          [companyId, branchId, input.terminalId],
        );

        const terminal = terminalResult.rows[0];

        if (!terminal || terminal.status !== "ACTIVE") {
          throw new SellingError(
            409, "TERMINAL_UNAVAILABLE",
            "Active terminal required",
          );
        }

        const existing = await client.query(
          `SELECT id FROM pos.shifts
           WHERE company_id = $1 AND branch_id = $2
             AND terminal_id = $3 AND status = 'OPEN'`,
          [companyId, branchId, input.terminalId],
        );

        if (existing.rowCount) {
          throw new SellingError(
            409, "SHIFT_ALREADY_OPEN",
            "Terminal already has an open shift",
          );
        }

        const shift = await client.query(
          `INSERT INTO pos.shifts (
             id,company_id,branch_id,terminal_id,
             cashier_id,currency_code,business_date,
             opening_cash_minor,status
           )
           VALUES ($1,$2,$3,$4,$5,$6,$7,0,'OPEN')
           RETURNING id,branch_id,terminal_id,
                     cashier_id,currency_code,business_date,
                     opening_cash_minor::text,
                     status,opened_at,version`,
          [
            input.shiftId, companyId, branchId,
            input.terminalId, actor,
            branch.currency_code, branch.business_date,
          ],
        );

        result = shift.rows[0];
        resourceType = "pos.shifts";
        resourceId = input.shiftId;
      }

      await client.query(
        `INSERT INTO audit.audit_events (
           company_id,actor_user_id,actor_type,
           action,resource_type,resource_id,
           request_id,result,after_data
         )
         VALUES (
           $1,$2,'STAFF',$3,$4,$5,$6,'SUCCESS',$7::jsonb
         )`,
        [
          companyId, actor,
          `selling.${input.operation.replace(/-/g, "_")}`,
          resourceType, resourceId,
          requestId ?? null,
          JSON.stringify(result),
        ],
      );

      await client.query("COMMIT");
      return result;

    } catch (error) {
      await client.query("ROLLBACK");

      const code = (error as { code?: string }).code;

      if (["23505", "40001", "40P01"].includes(code ?? "")) {
        throw new SellingError(
          409, "OPERATION_CONFLICT",
          "Operation conflicts with an existing transaction",
        );
      }

      if (["23503", "23514", "23502"].includes(code ?? "")) {
        throw new SellingError(
          400, "INVALID_OPERATION",
          "Operation violates a business constraint",
        );
      }

      throw error;
    } finally {
      client.release();
    }
  }
}