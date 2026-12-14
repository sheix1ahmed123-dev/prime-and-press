import { z } from "zod";

export const catalogQuerySchema = z.object({
  page: z.coerce.number().int().min(1).max(10000).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(25),
  branchId: z.string().uuid().optional()
}).strict();

export const catalogResources = [
  "categories",
  "items",
  "variants",
  "modifier-groups",
  "modifier-options",
  "branch-prices",
  "branch-availability",
  "recipes",
  "recipe-versions",
  "recipe-ingredients",
  "units",
  "unit-conversions",
  "ingredient-categories",
  "ingredients",
  "stock-locations",
  "stock-balances",
  "stock-movements",
  "stock-adjustments",
  "reorder-rules",
  "suppliers",
  "supplier-contacts",
  "supplier-addresses",
  "supplier-ingredients",
  "supplier-prices"
] as const;

export const catalogResourceSchema = z.enum(catalogResources);

export type CatalogResource = z.infer<typeof catalogResourceSchema>;

export type CatalogQuery = z.infer<typeof catalogQuerySchema>;
