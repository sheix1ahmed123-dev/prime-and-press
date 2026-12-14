import { z } from "zod";

const uuid = z.string().uuid();
const name = z.string().trim().min(1).max(100);
const code = z.string().trim().min(1).max(40)
  .regex(/^[A-Za-z0-9_-]+$/);

const sortOrder = z.number().int().min(0).max(100000);
const coordinate = z.string()
  .regex(/^-?\d{1,8}(\.\d{1,2})?$/);

const activeStatus = z.enum(["ACTIVE", "INACTIVE"]);

export const sellingResourceSchema = z.enum([
  "floors",
  "tables",
  "terminals",
  "stations",
  "station-routes",
]);

export type SellingResource =
  z.infer<typeof sellingResourceSchema>;

export const sellingQuerySchema = z.object({
  branchId: uuid,
  page: z.coerce.number().int().min(1).max(10000).default(1),
  limit: z.coerce.number().int().min(1).max(100).default(25),
}).strict();

export const sellingUpdateSchema = z.object({
  version: z.number().int().min(1).max(2147483646),
  changes: z.record(z.string(), z.unknown()),
}).strict();

export const sellingIdSchema = uuid;

type ResourceDefinition = {
  table: string;
  fields: string;
  permission: string;
  versioned: boolean;
  create: z.ZodType;
  update: z.ZodType | null;
};

export const sellingDefinitions:
  Record<SellingResource, ResourceDefinition> = {

  floors: {
    table: "dining.floors",
    fields: "id,branch_id,name,sort_order,status,version",
    permission: "dining",
    versioned: true,
    create: z.object({
      branch_id: uuid,
      name,
      sort_order: sortOrder.optional(),
    }).strict(),
    update: z.object({
      name: name.optional(),
      sort_order: sortOrder.optional(),
    }).strict(),
  },

  tables: {
    table: "dining.tables",
    fields: [
      "id", "branch_id", "floor_id", "code", "name",
      "capacity", "position_x::text", "position_y::text",
      "status", "version",
    ].join(","),
    permission: "dining",
    versioned: true,
    create: z.object({
      branch_id: uuid,
      floor_id: uuid,
      code,
      name,
      capacity: z.number().int().min(1).max(1000),
      position_x: coordinate.optional(),
      position_y: coordinate.optional(),
    }).strict(),
    update: z.object({
      name: name.optional(),
      capacity: z.number().int().min(1).max(1000).optional(),
      position_x: coordinate.optional(),
      position_y: coordinate.optional(),
    }).strict(),
  },

  terminals: {
    table: "pos.terminals",
    fields: "id,branch_id,code,name,device_id,status,version",
    permission: "pos",
    versioned: true,
    create: z.object({
      branch_id: uuid,
      code,
      name,
    }).strict(),
    update: z.object({
      name: name.optional(),
    }).strict(),
  },

  stations: {
    table: "kitchen.stations",
    fields: "id,branch_id,code,name,sort_order,status,version",
    permission: "kitchen",
    versioned: true,
    create: z.object({
      branch_id: uuid,
      code,
      name,
      sort_order: sortOrder.optional(),
    }).strict(),
    update: z.object({
      name: name.optional(),
      sort_order: sortOrder.optional(),
    }).strict(),
  },

  "station-routes": {
    table: "kitchen.station_routes",
    fields: [
      "id", "branch_id", "station_id", "item_id",
      "category_id", "priority", "is_enabled",
    ].join(","),
    permission: "kitchen",
    versioned: false,
    create: z.object({
      branch_id: uuid,
      station_id: uuid,
      item_id: uuid.optional(),
      category_id: uuid.optional(),
      priority: sortOrder.optional(),
    }).strict().refine(
      value => Number(Boolean(value.item_id)) +
        Number(Boolean(value.category_id)) === 1,
      "Exactly one routing target is required"
    ),
    update: null,
  },
};