import { describe, expect, it } from "vitest";
import {
  workflowSchema
} from "../src/modules/catalog/catalog-workflow.service.js";

const id = "11111111-1111-4111-8111-111111111111";

const price = {
  operation: "branch-price",
  branch_id: id,
  variant_id: id,
  currency_code: "PKR",
  amount_minor: "125000",
  expected_price_id: null
};

describe("Catalog workflow contracts", () => {
  it("accepts exact integer menu price", () => {
    expect(workflowSchema.safeParse(price).success).toBe(true);
  });

  it.each(["-1","1.25","1e6","9999999999999999999"])(
    "rejects invalid minor amount %s", amount => {
      expect(workflowSchema.safeParse({
        ...price,amount_minor: amount
      }).success).toBe(false);
    }
  );

  it("rejects floating point input", () => {
    expect(workflowSchema.safeParse({
      ...price,amount_minor: 12.5
    }).success).toBe(false);
  });

  it("requires expected historical price identity", () => {
    const {expected_price_id: ignored,...body} = price;
    void ignored;
    expect(workflowSchema.safeParse(body).success).toBe(false);
  });

  it("rejects caller supplied effective time", () => {
    expect(workflowSchema.safeParse({
      ...price,effective_from: "2026-01-01"
    }).success).toBe(false);
  });

  it("accepts exact supplier decimal price", () => {
    expect(workflowSchema.safeParse({
      operation: "supplier-price",
      supplier_ingredient_id: id,
      currency_code: "PKR",
      unit_price: "123.123456",
      expected_price_id: null
    }).success).toBe(true);
  });

  it.each(["0","-1","1e3","1.12345678901"])(
    "rejects invalid conversion factor %s", factor => {
      expect(workflowSchema.safeParse({
        operation: "unit-conversion",
        from_unit_id: id,
        to_unit_id: id,
        factor
      }).success).toBe(false);
    }
  );

  it("accepts exact conversion precision", () => {
    expect(workflowSchema.safeParse({
      operation: "unit-conversion",
      from_unit_id: id,
      to_unit_id: id,
      factor: "0.0010000000"
    }).success).toBe(true);
  });

  it("rejects unrestricted stock operation", () => {
    expect(workflowSchema.safeParse({
      operation: "post-stock-movement"
    }).success).toBe(false);
  });
});