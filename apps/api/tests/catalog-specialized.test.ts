import { describe, expect, it } from "vitest";
import {
  writeDefinitions,
  writeResourceSchema
} from "../src/modules/catalog/catalog-write.schemas.js";

const id = "11111111-1111-4111-8111-111111111111";

describe("Specialized catalog validation", () => {
  it.each([
    "stock-locations",
    "reorder-rules",
    "supplier-addresses",
    "supplier-ingredients"
  ])("registers %s", resource => {
    expect(writeResourceSchema.safeParse(resource).success).toBe(true);
  });

  it("requires ingredient category", () => {
    expect(writeDefinitions.ingredients.create.safeParse({
      base_unit_id: id,
      code: "FLOUR",
      name: "Flour"
    }).success).toBe(false);
  });

  it("accepts stock location", () => {
    expect(writeDefinitions["stock-locations"].create.safeParse({
      branch_id: id,
      code: "STORE01",
      name: "Main store",
      location_type: "STORE"
    }).success).toBe(true);
  });

  it("rejects unsafe negative stock policy", () => {
    expect(writeDefinitions["stock-locations"].create.safeParse({
      branch_id: id,
      code: "STORE01",
      name: "Main store",
      location_type: "STORE",
      negative_stock_policy: "ALLOW"
    }).success).toBe(false);
  });

  it("preserves exact decimal quantities", () => {
    expect(writeDefinitions["reorder-rules"].create.safeParse({
      branch_id: id,
      location_id: id,
      ingredient_id: id,
      minimum_quantity: "10.125000",
      reorder_quantity: "25.500000"
    }).success).toBe(true);
  });

  it.each(["0","-1","1.1234567","1e5"])(
    "rejects invalid reorder quantity %s", quantity => {
      expect(writeDefinitions["reorder-rules"].update.safeParse({
        reorder_quantity: quantity
      }).success).toBe(false);
    }
  );

  it("rejects branch identity modification", () => {
    expect(writeDefinitions["stock-locations"].update.safeParse({
      branch_id: id
    }).success).toBe(false);
  });

  it("accepts supplier address", () => {
    expect(writeDefinitions["supplier-addresses"].create.safeParse({
      supplier_id: id,
      address_type: "BILLING",
      address_line: "Business address",
      country_code: "PK"
    }).success).toBe(true);
  });

  it("rejects invalid country format", () => {
    expect(writeDefinitions["supplier-addresses"].create.safeParse({
      supplier_id: id,
      address_type: "BILLING",
      address_line: "Business address",
      country_code: "PAK"
    }).success).toBe(false);
  });

  it("rejects zero supplier minimum quantity", () => {
    expect(writeDefinitions["supplier-ingredients"].update.safeParse({
      minimum_order_quantity: "0"
    }).success).toBe(false);
  });

  it("rejects direct stock balance writes", () => {
    expect(writeResourceSchema.safeParse("stock-balances").success).toBe(false);
  });

  it("rejects direct stock movement writes", () => {
    expect(writeResourceSchema.safeParse("stock-movements").success).toBe(false);
  });
});