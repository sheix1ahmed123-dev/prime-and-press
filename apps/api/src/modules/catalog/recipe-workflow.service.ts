import { z } from "zod";
import type { Pool } from "pg";

import {
  AuthorizationService,
  AuthorizationError
} from "../access/authorization.js";

import {
  CatalogWriteError
} from "./catalog-write.service.js";

const uuid = z.string().uuid();

const quantity = z.string()
  .regex(/^(0|[1-9][0-9]{0,13})(\.[0-9]{1,6})?$/)
  .refine(v => /[1-9]/.test(v));

export const recipeWorkflowSchema = z.discriminatedUnion(
  "operation", [
    z.object({
      operation: z.literal("recipe-draft"),
      recipe_id: uuid,
      yield_quantity: quantity,
      instructions: z.string().trim().max(10000).nullable().optional()
    }).strict(),

    z.object({
      operation: z.literal("recipe-ingredient"),
      recipe_version_id: uuid,
      ingredient_id: uuid,
      unit_id: uuid,
      quantity,
      wastage_percent: z.string()
        .regex(/^(0|[1-9][0-9]{0,2})(\.[0-9]{1,6})?$/)
        .refine(v => Number(v) <= 100)
        .default("0")
    }).strict(),

    z.object({
      operation: z.literal("recipe-publish"),
      recipe_version_id: uuid,
      expected_published_id: uuid.nullable()
    }).strict(),

    z.object({
      operation: z.literal("modifier-assignment"),
      item_id: uuid,
      group_id: uuid,
      sort_order: z.number().int().min(0).max(100000).default(0)
    }).strict()
  ]
);

export class RecipeWorkflowService {
  constructor(
    private readonly db: Pool,
    private readonly signingKey: Uint8Array
  ) {}

  async execute(
    token: string,
    body: unknown,
    requestId?: string
  ) {
    const input = recipeWorkflowSchema.parse(body);
    const client = await this.db.connect();

    try {
      await client.query(
        "BEGIN ISOLATION LEVEL SERIALIZABLE"
      );

      const access = await new AuthorizationService(
        client as unknown as Pool,
        this.signingKey
      ).authorize(
        token,
        input.operation === "modifier-assignment"
          ? "menu.catalog.write"
          : "recipes.catalog.write"
      );

      if (!access.scope.companyWide) {
        throw new AuthorizationError(
          403,"PERMISSION_DENIED"
        );
      }

      const company = access.scope.companyId;

      let saved: Record<string,unknown>;
      let previous: Record<string,unknown> | null = null;

      async function lockRecipe(recipeId: string) {
        await client.query(
          `SELECT pg_advisory_xact_lock(
             hashtextextended($1,0)
           )`,
          [JSON.stringify(["recipe",company,recipeId])]
        );
      }

      async function loadDraft(versionId: string) {
        const identity = await client.query(
          `SELECT recipe_id
           FROM recipes.recipe_versions
           WHERE company_id = $1 AND id = $2`,
          [company,versionId]
        );

        if (!identity.rows[0]) {
          throw new CatalogWriteError(
            404,"RECIPE_VERSION_NOT_FOUND"
          );
        }

        await lockRecipe(identity.rows[0].recipe_id);

        const result = await client.query(
          `SELECT id,recipe_id,status,version_number
           FROM recipes.recipe_versions
           WHERE company_id = $1 AND id = $2
           FOR UPDATE`,
          [company,versionId]
        );

        const draft = result.rows[0];

        if (!draft || draft.status !== "DRAFT") {
          throw new CatalogWriteError(
            409,"RECIPE_NOT_EDITABLE"
          );
        }

        return draft;
      }

      if (input.operation === "recipe-draft") {
        await lockRecipe(input.recipe_id);

        const recipe = await client.query(
          `SELECT r.id
           FROM recipes.recipes r
           JOIN menu.item_variants v
             ON v.company_id = r.company_id
            AND v.id = r.variant_id
           JOIN menu.items i
             ON i.company_id = v.company_id
            AND i.id = v.item_id
           WHERE r.company_id = $1 AND r.id = $2
             AND r.status = 'ACTIVE'
             AND v.status = 'ACTIVE'
             AND i.status = 'ACTIVE'`,
          [company,input.recipe_id]
        );

        if (!recipe.rows[0]) {
          throw new CatalogWriteError(
            400,"INVALID_RECIPE"
          );
        }

        const result = await client.query(
          `INSERT INTO recipes.recipe_versions (
             company_id,recipe_id,version_number,
             yield_quantity,instructions
           )
           SELECT $1,$2,
                  COALESCE(MAX(version_number),0) + 1,
                  $3::numeric,$4
           FROM recipes.recipe_versions
           WHERE company_id = $1 AND recipe_id = $2
           RETURNING id,recipe_id,version_number,
                     yield_quantity::text,status`,
          [
            company,input.recipe_id,
            input.yield_quantity,
            input.instructions ?? null
          ]
        );

        saved = result.rows[0];

      } else if (
        input.operation === "recipe-ingredient"
      ) {
        await loadDraft(input.recipe_version_id);

        const conversion = await client.query(
          `SELECT ROUND(
              $4::numeric *
              CASE
                WHEN i.base_unit_id = u.id THEN 1
                ELSE c.factor
              END,
              6
            )::text AS base_quantity
           FROM inventory.ingredients i
           JOIN inventory.units u
             ON u.company_id = i.company_id
            AND u.id = $3
           JOIN inventory.units base
             ON base.company_id = i.company_id
            AND base.id = i.base_unit_id
           LEFT JOIN inventory.unit_conversions c
             ON c.company_id = i.company_id
            AND c.from_unit_id = u.id
            AND c.to_unit_id = base.id
           WHERE i.company_id = $1 AND i.id = $2
             AND i.status = 'ACTIVE'
             AND u.status = 'ACTIVE'
             AND base.status = 'ACTIVE'
             AND u.dimension = base.dimension
             AND (
               i.base_unit_id = u.id
               OR c.factor IS NOT NULL
             )`,
          [
            company,input.ingredient_id,
            input.unit_id,input.quantity
          ]
        );

        const base = conversion.rows[0]?.base_quantity;

        if (!base || !/[1-9]/.test(base)) {
          throw new CatalogWriteError(
            400,"INVALID_BASE_QUANTITY"
          );
        }

        const result = await client.query(
          `INSERT INTO recipes.recipe_ingredients (
             company_id,recipe_version_id,ingredient_id,
             unit_id,quantity,base_quantity,wastage_percent
           )
           VALUES (
             $1,$2,$3,$4,$5::numeric,$6::numeric,$7::numeric
           )
           RETURNING id,recipe_version_id,ingredient_id,
                     unit_id,quantity::text,
                     base_quantity::text,wastage_percent::text`,
          [
            company,input.recipe_version_id,
            input.ingredient_id,input.unit_id,
            input.quantity,base,input.wastage_percent
          ]
        );

        saved = result.rows[0];

      } else if (
        input.operation === "recipe-publish"
      ) {
        const draft = await loadDraft(
          input.recipe_version_id
        );

        const current = await client.query(
          `SELECT id,recipe_id,version_number,status
           FROM recipes.recipe_versions
           WHERE company_id = $1 AND recipe_id = $2
             AND status = 'PUBLISHED'
           FOR UPDATE`,
          [company,draft.recipe_id]
        );

        previous = current.rows[0] ?? null;

        if (
          (previous?.id ?? null) !==
          input.expected_published_id
        ) {
          throw new CatalogWriteError(
            409,"RECIPE_VERSION_CONFLICT"
          );
        }

        if (
          previous &&
          Number(previous.version_number) >=
          Number(draft.version_number)
        ) {
          throw new CatalogWriteError(
            409,"OUTDATED_RECIPE_VERSION"
          );
        }

        const validation = await client.query(
          `SELECT
             COUNT(*)::int AS total,
             COUNT(*) FILTER (
               WHERE i.status <> 'ACTIVE'
                  OR u.status <> 'ACTIVE'
                  OR base.status <> 'ACTIVE'
             )::int AS invalid
           FROM recipes.recipe_ingredients ri
           JOIN inventory.ingredients i
             ON i.company_id = ri.company_id
            AND i.id = ri.ingredient_id
           JOIN inventory.units u
             ON u.company_id = ri.company_id
            AND u.id = ri.unit_id
           JOIN inventory.units base
             ON base.company_id = i.company_id
            AND base.id = i.base_unit_id
           WHERE ri.company_id = $1
             AND ri.recipe_version_id = $2`,
          [company,draft.id]
        );

        if (
          !validation.rows[0]?.total ||
          validation.rows[0].invalid > 0
        ) {
          throw new CatalogWriteError(
            400,"RECIPE_INGREDIENTS_INVALID"
          );
        }

        if (previous) {
          const retired = await client.query(
            `UPDATE recipes.recipe_versions
             SET status = 'RETIRED'
             WHERE company_id = $1 AND id = $2
               AND status = 'PUBLISHED'`,
            [company,previous.id]
          );

          if (retired.rowCount !== 1) {
            throw new CatalogWriteError(
              409,"RECIPE_VERSION_CONFLICT"
            );
          }
        }

        const result = await client.query(
          `UPDATE recipes.recipe_versions
           SET status = 'PUBLISHED',
               published_at = clock_timestamp()
           WHERE company_id = $1 AND id = $2
             AND status = 'DRAFT'
           RETURNING id,recipe_id,version_number,
                     status,published_at`,
          [company,draft.id]
        );

        if (!result.rows[0]) {
          throw new CatalogWriteError(
            409,"RECIPE_VERSION_CONFLICT"
          );
        }

        saved = result.rows[0];

      } else {
        const valid = await client.query(
          `SELECT i.id
           FROM menu.items i
           JOIN menu.modifier_groups g
             ON g.company_id = i.company_id
           WHERE i.company_id = $1
             AND i.id = $2 AND g.id = $3
             AND i.status = 'ACTIVE'
             AND g.status = 'ACTIVE'`,
          [company,input.item_id,input.group_id]
        );

        if (!valid.rows[0]) {
          throw new CatalogWriteError(
            400,"INVALID_MODIFIER_ASSIGNMENT"
          );
        }

        const result = await client.query(
          `INSERT INTO menu.item_modifier_groups (
             company_id,item_id,group_id,sort_order
           )
           VALUES ($1,$2,$3,$4)
           RETURNING id,item_id,group_id,sort_order`,
          [
            company,input.item_id,
            input.group_id,input.sort_order
          ]
        );

        saved = result.rows[0];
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
          company,access.userId,
          "catalog.workflow." + input.operation,
          input.operation,saved.id,
          requestId ?? null,
          previous ? JSON.stringify(previous) : null,
          JSON.stringify(saved)
        ]
      );

      await client.query("COMMIT");
      return saved;

    } catch (error) {
      await client.query("ROLLBACK");

      const code = (error as {code?:string}).code;

      if (["23505","40001","40P01"].includes(code ?? "")) {
        throw new CatalogWriteError(
          409,"RECIPE_WORKFLOW_CONFLICT"
        );
      }

      if (["23503","23514","22003"].includes(code ?? "")) {
        throw new CatalogWriteError(
          400,"INVALID_RECIPE_DATA"
        );
      }

      throw error;
    } finally {
      client.release();
    }
  }
}