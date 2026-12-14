import type { Pool } from "pg";

import {
  AuthorizationService,
  AuthorizationError
} from "../access/authorization.js";

import type {
  CatalogResource,
  CatalogQuery
} from "./catalog.schemas.js";

type ResourceDefinition = {
  table: string;
  fields: string;
  permission: string;
  branchScoped?: boolean;
};

const resources: Record<CatalogResource, ResourceDefinition> = {
  categories: {
    table: "menu.categories",
    fields: "id,parent_id,code,name,description,sort_order,status,version",
    permission: "menu.catalog.read"
  },
  items: {
    table: "menu.items",
    fields: "id,category_id,code,name,description,preparation_minutes,track_inventory,status,version",
    permission: "menu.catalog.read"
  },
  variants: {
    table: "menu.item_variants",
    fields: "id,item_id,code,name,is_default,status,version",
    permission: "menu.catalog.read"
  },
  "modifier-groups": {
    table: "menu.modifier_groups",
    fields: "id,name,min_selections,max_selections,status,version",
    permission: "menu.catalog.read"
  },
  "modifier-options": {
    table: "menu.modifier_options",
    fields: "id,group_id,name,price_delta_minor::text,currency_code,status,version",
    permission: "menu.catalog.read"
  },
  "branch-prices": {
    table: "menu.branch_prices",
    fields: "id,branch_id,variant_id,currency_code,amount_minor::text,effective_from,effective_to",
    permission: "menu.catalog.read",
    branchScoped: true
  },
  "branch-availability": {
    table: "menu.branch_availability",
    fields: "id,branch_id,variant_id,is_available,unavailable_reason,version",
    permission: "menu.catalog.read",
    branchScoped: true
  },
  recipes: {
    table: "recipes.recipes",
    fields: "id,variant_id,name,status,version",
    permission: "recipes.catalog.read"
  },
  "recipe-versions": {
    table: "recipes.recipe_versions",
    fields: "id,recipe_id,version_number,yield_quantity::text,instructions,status,published_at",
    permission: "recipes.catalog.read"
  },
  "recipe-ingredients": {
    table: "recipes.recipe_ingredients",
    fields: "id,recipe_version_id,ingredient_id,unit_id,quantity::text,base_quantity::text,wastage_percent::text",
    permission: "recipes.catalog.read"
  },
  units: {
    table: "inventory.units",
    fields: "id,code,name,dimension,status,version",
    permission: "inventory.catalog.read"
  },
  "unit-conversions": {
    table: "inventory.unit_conversions",
    fields: "id,from_unit_id,to_unit_id,factor::text",
    permission: "inventory.catalog.read"
  },
  "ingredient-categories": {
    table: "inventory.ingredient_categories",
    fields: "id,name,status,version",
    permission: "inventory.catalog.read"
  },
  ingredients: {
    table: "inventory.ingredients",
    fields: "id,category_id,base_unit_id,code,name,description,is_perishable,shelf_life_days,status,version",
    permission: "inventory.catalog.read"
  },
  "stock-locations": {
    table: "inventory.stock_locations",
    fields: "id,branch_id,code,name,location_type,negative_stock_policy,status,version",
    permission: "inventory.stock.read",
    branchScoped: true
  },
  "stock-balances": {
    table: "inventory.stock_balances",
    fields: "id,branch_id,location_id,ingredient_id,quantity::text,average_unit_cost::text,currency_code,version::text",
    permission: "inventory.stock.read",
    branchScoped: true
  },
  "stock-movements": {
    table: "inventory.stock_movements",
    fields: "id,branch_id,location_id,ingredient_id,movement_type,quantity_delta::text,unit_cost::text,currency_code,business_date,occurred_at",
    permission: "inventory.stock.read",
    branchScoped: true
  },
  "stock-adjustments": {
    table: "inventory.stock_adjustments",
    fields: "id,branch_id,location_id,adjustment_type,reason,status,version",
    permission: "inventory.stock.read",
    branchScoped: true
  },
  "reorder-rules": {
    table: "inventory.reorder_rules",
    fields: "id,branch_id,location_id,ingredient_id,minimum_quantity::text,reorder_quantity::text,is_enabled,version",
    permission: "inventory.stock.read",
    branchScoped: true
  },
  suppliers: {
    table: "suppliers.suppliers",
    fields: "id,code,name,legal_name,email,phone,payment_terms_days,status,version",
    permission: "suppliers.catalog.read"
  },
  "supplier-contacts": {
    table: "suppliers.contacts",
    fields: "id,supplier_id,name,designation,email,phone,is_primary,version",
    permission: "suppliers.catalog.read"
  },
  "supplier-addresses": {
    table: "suppliers.addresses",
    fields: "id,supplier_id,address_type,address_line,city,postal_code,country_code,version",
    permission: "suppliers.catalog.read"
  },
  "supplier-ingredients": {
    table: "suppliers.ingredients",
    fields: "id,supplier_id,ingredient_id,purchase_unit_id,supplier_item_code,lead_time_days,minimum_order_quantity::text,status,version",
    permission: "suppliers.catalog.read"
  },
  "supplier-prices": {
    table: "suppliers.price_history",
    fields: "id,supplier_ingredient_id,currency_code,unit_price::text,effective_from,effective_to",
    permission: "suppliers.catalog.read"
  }
};

export class CatalogService {
  private readonly authorization: AuthorizationService;

  constructor(
    private readonly db: Pool,
    signingKey: ConstructorParameters<typeof AuthorizationService>[1]
  ) {
    this.authorization = new AuthorizationService(db, signingKey);
  }

  async list(
    token: string,
    resource: CatalogResource,
    query: CatalogQuery
  ) {
    const definition = resources[resource];

    const access = await this.authorization.authorize(
      token,
      definition.permission
    );

    const scope = access.scope;

    const values: unknown[] = [scope.companyId];

    let where = "company_id = $1";

    if (definition.branchScoped) {
      if (!query.branchId) {
        throw new AuthorizationError(403, "PERMISSION_DENIED");
      }

      if (
        !scope.companyWide &&
        !scope.branchIds.includes(query.branchId)
      ) {
        throw new AuthorizationError(403, "PERMISSION_DENIED");
      }

      values.push(query.branchId);

      where += " AND branch_id = $2";
    } else {
      if (!scope.companyWide || query.branchId) {
        throw new AuthorizationError(403, "PERMISSION_DENIED");
      }
    }

    values.push(query.limit + 1);

    const limitParameter = values.length;

    values.push((query.page - 1) * query.limit);

    const offsetParameter = values.length;

    const result = await this.db.query(
      `SELECT ${definition.fields}
       FROM ${definition.table}
       WHERE ${where}
       ORDER BY id
       LIMIT $${limitParameter}
       OFFSET $${offsetParameter}`,
      values
    );

    return {
      items: result.rows.slice(0, query.limit),
      page: query.page,
      limit: query.limit,
      hasMore: result.rows.length > query.limit
    };
  }
}
