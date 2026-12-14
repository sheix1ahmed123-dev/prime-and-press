import { describe, expect, it } from "vitest";

import {
  sellingDefinitions,
  sellingQuerySchema,
  sellingResourceSchema,
  sellingUpdateSchema,
} from "../src/modules/selling/selling.schemas.js";

const id = "11111111-1111-4111-8111-111111111111";
const other = "22222222-2222-4222-8222-222222222222";

describe("Selling resource contracts", () => {
  it("supports five controlled resources", () => {
    expect(Object.keys(sellingDefinitions)).toHaveLength(5);
  });

  it("rejects unknown resources", () => {
    expect(sellingResourceSchema.safeParse("payments").success)
      .toBe(false);
  });

  it("requires a branch", () => {
    expect(sellingQuerySchema.safeParse({}).success)
      .toBe(false);
  });

  it("uses bounded pagination", () => {
    expect(sellingQuerySchema.parse({ branchId: id }).limit)
      .toBe(25);
  });

  it("rejects oversized pages", () => {
    expect(sellingQuerySchema.safeParse({
      branchId: id, limit: 101,
    }).success).toBe(false);
  });

  it("accepts a valid floor", () => {
    expect(sellingDefinitions.floors.create.safeParse({
      branch_id: id, name: "Main Floor",
    }).success).toBe(true);
  });

  it("rejects company injection", () => {
    expect(sellingDefinitions.floors.create.safeParse({
      branch_id: id, name: "Main", company_id: other,
    }).success).toBe(false);
  });

  it("rejects invalid table capacity", () => {
    expect(sellingDefinitions.tables.create.safeParse({
      branch_id: id, floor_id: other,
      code: "T01", name: "Table 1", capacity: 0,
    }).success).toBe(false);
  });

  it("accepts exact layout coordinates", () => {
    expect(sellingDefinitions.tables.create.safeParse({
      branch_id: id, floor_id: other,
      code: "T01", name: "Table 1", capacity: 4,
      position_x: "120.50", position_y: "40.25",
    }).success).toBe(true);
  });

  it("rejects terminal device manipulation", () => {
    expect(sellingDefinitions.terminals.create.safeParse({
      branch_id: id, code: "POS1", name: "Terminal",
      device_id: other,
    }).success).toBe(false);
  });

  it("accepts a valid kitchen station", () => {
    expect(sellingDefinitions.stations.create.safeParse({
      branch_id: id, code: "GRILL", name: "Grill",
    }).success).toBe(true);
  });

  it("requires exactly one routing target", () => {
    expect(sellingDefinitions["station-routes"]
      .create.safeParse({
        branch_id: id, station_id: other,
      }).success).toBe(false);
  });

  it("rejects ambiguous routing targets", () => {
    expect(sellingDefinitions["station-routes"]
      .create.safeParse({
        branch_id: id, station_id: other,
        item_id: id, category_id: other,
      }).success).toBe(false);
  });

  it("accepts item routing", () => {
    expect(sellingDefinitions["station-routes"]
      .create.safeParse({
        branch_id: id, station_id: other, item_id: id,
      }).success).toBe(true);
  });

  it("rejects branch reassignment", () => {
    expect(sellingDefinitions.tables.update!.safeParse({
      branch_id: other,
    }).success).toBe(false);
  });

  it("requires optimistic version", () => {
    expect(sellingUpdateSchema.safeParse({
      changes: { name: "Updated" },
    }).success).toBe(false);
  });

  it("rejects invalid optimistic version", () => {
    expect(sellingUpdateSchema.safeParse({
      version: 0, changes: { name: "Updated" },
    }).success).toBe(false);
  });

  it("blocks routing updates", () => {
    expect(sellingDefinitions["station-routes"].update)
      .toBeNull();
  });

  it("rejects financial field injection", () => {
    expect(sellingDefinitions.terminals.update!.safeParse({
      opening_cash_minor: "100000",
    }).success).toBe(false);
  });

  it("rejects arbitrary status changes", () => {
    expect(sellingDefinitions.stations.update!.safeParse({
      status: "INACTIVE",
    }).success).toBe(false);
  });
});