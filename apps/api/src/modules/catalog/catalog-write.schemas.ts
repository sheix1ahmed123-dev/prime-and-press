import { z } from "zod";

const uuid = z.string().uuid();
const name = z.string().trim().min(1).max(100);
const code = z.string().trim().min(2).max(32)
  .regex(/^[A-Z0-9][A-Z0-9_-]+$/);
const description = z.string().trim().max(1000).nullable();
const email = z.string().email().max(254).nullable();
const phone = z.string().trim().max(32).nullable();

const minorAmount = z.string()
  .regex(/^(0|[1-9][0-9]{0,17})$/);

const currency = z.string().regex(/^[A-Z]{3}$/);

export const writeDefinitions = {

  "branch-availability": {
    table: "menu.branch_availability",
    permission: "menu.catalog.write",
    create: z.object({
      branch_id: uuid,
      variant_id: uuid,
      is_available: z.boolean(),
      unavailable_reason: z.string().trim().max(500)
        .nullable().optional()
    }).strict().refine(
      v => v.is_available
        ? !v.unavailable_reason
        : !!v.unavailable_reason,
      "Unavailable items require a reason"
    ),
    update: z.object({
      is_available: z.boolean(),
      unavailable_reason: z.string().trim().max(500).nullable()
    }).strict().refine(
      v => v.is_available
        ? !v.unavailable_reason
        : !!v.unavailable_reason,
      "Invalid availability reason"
    )
  },


  "stock-locations": {
    table: "inventory.stock_locations",
    permission: "inventory.catalog.write",
    create: z.object({
      branch_id: uuid,
      code,
      name,
      location_type: z.enum([
        "STORE","KITCHEN","BAR","WAREHOUSE","OTHER"
      ])
    }).strict(),
    update: z.object({
      name: name.optional()
    }).strict()
  },

  "reorder-rules": {
    table: "inventory.reorder_rules",
    permission: "inventory.catalog.write",
    create: z.object({
      branch_id: uuid,
      location_id: uuid,
      ingredient_id: uuid,
      minimum_quantity: z.string().regex(
        /^(0|[1-9][0-9]{0,13})(\.[0-9]{1,6})?$/
      ),
      reorder_quantity: z.string().regex(
        /^(0|[1-9][0-9]{0,13})(\.[0-9]{1,6})?$/
      ).refine(v => /[1-9]/.test(v)),
      is_enabled: z.boolean().optional()
    }).strict(),
    update: z.object({
      minimum_quantity: z.string().regex(
        /^(0|[1-9][0-9]{0,13})(\.[0-9]{1,6})?$/
      ).optional(),
      reorder_quantity: z.string().regex(
        /^(0|[1-9][0-9]{0,13})(\.[0-9]{1,6})?$/
      ).refine(v => /[1-9]/.test(v)).optional(),
      is_enabled: z.boolean().optional()
    }).strict()
  },

  "supplier-addresses": {
    table: "suppliers.addresses",
    permission: "suppliers.catalog.write",
    create: z.object({
      supplier_id: uuid,
      address_type: z.enum([
        "REGISTERED","BILLING","WAREHOUSE","OTHER"
      ]),
      address_line: z.string().trim().min(1).max(1000),
      city: z.string().trim().max(100).nullable().optional(),
      postal_code: z.string().trim().max(20).nullable().optional(),
      country_code: z.string().regex(/^[A-Z]{2}$/)
    }).strict(),
    update: z.object({
      address_line: z.string().trim().min(1).max(1000).optional(),
      city: z.string().trim().max(100).nullable().optional(),
      postal_code: z.string().trim().max(20).nullable().optional()
    }).strict()
  },

  "supplier-ingredients": {
    table: "suppliers.ingredients",
    permission: "suppliers.catalog.write",
    create: z.object({
      supplier_id: uuid,
      ingredient_id: uuid,
      purchase_unit_id: uuid,
      supplier_item_code: z.string().trim().max(80)
        .nullable().optional(),
      lead_time_days: z.number().int().min(0).max(365).optional(),
      minimum_order_quantity: z.string().regex(
        /^(0|[1-9][0-9]{0,13})(\.[0-9]{1,6})?$/
      ).refine(v => /[1-9]/.test(v)).optional()
    }).strict(),
    update: z.object({
      supplier_item_code: z.string().trim().max(80)
        .nullable().optional(),
      lead_time_days: z.number().int().min(0).max(365).optional(),
      minimum_order_quantity: z.string().regex(
        /^(0|[1-9][0-9]{0,13})(\.[0-9]{1,6})?$/
      ).refine(v => /[1-9]/.test(v)).optional()
    }).strict()
  },

  categories: {
    table: "menu.categories",
    permission: "menu.catalog.write",
    create: z.object({
      code,
      name,
      parent_id: uuid.nullable().optional(),
      description: description.optional(),
      sort_order: z.number().int().min(0).max(100000).optional()
    }).strict(),
    update: z.object({
      name: name.optional(),
      parent_id: uuid.nullable().optional(),
      description: description.optional(),
      sort_order: z.number().int().min(0).max(100000).optional()
    }).strict()
  },
  items: {
    table: "menu.items",
    permission: "menu.catalog.write",
    create: z.object({
      category_id: uuid,
      code,
      name,
      description: description.optional(),
      preparation_minutes: z.number().int().min(0).max(1440).optional(),
      track_inventory: z.boolean().optional()
    }).strict(),
    update: z.object({
      category_id: uuid.optional(),
      name: name.optional(),
      description: description.optional(),
      preparation_minutes: z.number().int().min(0).max(1440).optional()
    }).strict()
  },
  variants: {
    table: "menu.item_variants",
    permission: "menu.catalog.write",
    create: z.object({
      item_id: uuid,
      code,
      name,
      is_default: z.boolean().optional()
    }).strict(),
    update: z.object({
      name: name.optional()
    }).strict()
  },
  "modifier-groups": {
    table: "menu.modifier_groups",
    permission: "menu.catalog.write",
    create: z.object({
      name,
      min_selections: z.number().int().min(0).max(100),
      max_selections: z.number().int().min(1).max(100)
    }).strict().refine(
      v => v.min_selections <= v.max_selections
    ),
    update: z.object({
      name: name.optional()
    }).strict()
  },
  "modifier-options": {
    table: "menu.modifier_options",
    permission: "menu.catalog.write",
    create: z.object({
      group_id: uuid,
      name,
      price_delta_minor: minorAmount,
      currency_code: currency
    }).strict(),
    update: z.object({
      name: name.optional()
    }).strict()
  },
  recipes: {
    table: "recipes.recipes",
    permission: "recipes.catalog.write",
    create: z.object({
      variant_id: uuid,
      name
    }).strict(),
    update: z.object({
      name: name.optional()
    }).strict()
  },
  units: {
    table: "inventory.units",
    permission: "inventory.catalog.write",
    create: z.object({
      code,
      name,
      dimension: z.enum(["MASS","VOLUME","COUNT","LENGTH"])
    }).strict(),
    update: z.object({
      name: name.optional()
    }).strict()
  },
  "ingredient-categories": {
    table: "inventory.ingredient_categories",
    permission: "inventory.catalog.write",
    create: z.object({
      name
    }).strict(),
    update: z.object({
      name: name.optional()
    }).strict()
  },
  ingredients: {
    table: "inventory.ingredients",
    permission: "inventory.catalog.write",
    create: z.object({
      category_id: uuid,
      base_unit_id: uuid,
      code,
      name,
      description: description.optional(),
      is_perishable: z.boolean().optional(),
      shelf_life_days: z.number().int().min(1).max(36500)
        .nullable().optional()
    }).strict(),
    update: z.object({
      name: name.optional(),
      description: description.optional()
    }).strict()
  },
  suppliers: {
    table: "suppliers.suppliers",
    permission: "suppliers.catalog.write",
    create: z.object({
      code,
      name,
      legal_name: z.string().trim().max(150).nullable().optional(),
      email: email.optional(),
      phone: phone.optional(),
      payment_terms_days: z.number().int().min(0).max(365).optional()
    }).strict(),
    update: z.object({
      name: name.optional(),
      legal_name: z.string().trim().max(150).nullable().optional(),
      email: email.optional(),
      phone: phone.optional()
    }).strict()
  },
  "supplier-contacts": {
    table: "suppliers.contacts",
    permission: "suppliers.catalog.write",
    create: z.object({
      supplier_id: uuid,
      name,
      designation: z.string().trim().max(100).nullable().optional(),
      email: email.optional(),
      phone: phone.optional(),
      is_primary: z.boolean().optional()
    }).strict(),
    update: z.object({
      name: name.optional(),
      designation: z.string().trim().max(100).nullable().optional(),
      email: email.optional(),
      phone: phone.optional()
    }).strict()
  }
} as const;

export type WriteResource = keyof typeof writeDefinitions;

export const writeResourceSchema = z.enum([
  "branch-availability",
  "stock-locations",
  "reorder-rules",
  "supplier-addresses",
  "supplier-ingredients",
  "categories",
  "items",
  "variants",
  "modifier-groups",
  "modifier-options",
  "recipes",
  "units",
  "ingredient-categories",
  "ingredients",
  "suppliers",
  "supplier-contacts"
]);

export const updateEnvelopeSchema = z.object({
  version: z.number().int().min(1).max(2147483646),
  changes: z.record(z.string(),z.unknown())
}).strict();

export const resourceIdSchema = uuid;
