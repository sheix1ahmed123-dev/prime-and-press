import { describe, expect, it } from "vitest";
import {
  stockDraftSchema
} from "../src/modules/catalog/stock-draft.service.js";

const id = "11111111-1111-4111-8111-111111111111";
const id2 = "22222222-2222-4222-8222-222222222222";

const draft = {
  branch_id: id,
  location_id: id,
  adjustment_type: "CORRECTION",
  reason: "Physical stock correction",
  lines: [
    {
      ingredient_id: id,
      quantity_delta: "1.250000"
    }
  ]
};

describe("Stock adjustment draft contracts", () => {
  it("accepts valid draft", () => {
    expect(stockDraftSchema.safeParse(draft).success)
      .toBe(true);
  });

  it("accepts multiple ingredients", () => {
    expect(stockDraftSchema.safeParse({
      ...draft,
      lines: [
        ...draft.lines,
        {
          ingredient_id: id2,
          quantity_delta: "-2.5"
        }
      ]
    }).success).toBe(true);
  });

  it("rejects duplicate ingredients", () => {
    expect(stockDraftSchema.safeParse({
      ...draft,
      lines: [...draft.lines,...draft.lines]
    }).success).toBe(false);
  });

  it("rejects empty adjustment", () => {
    expect(stockDraftSchema.safeParse({
      ...draft,lines: []
    }).success).toBe(false);
  });

  it.each(["0","-0.000000","1e3","1.1234567"])(
    "rejects invalid quantity %s", quantity_delta => {
      expect(stockDraftSchema.safeParse({
        ...draft,
        lines: [{ingredient_id:id,quantity_delta}]
      }).success).toBe(false);
    }
  );

  it("rejects negative opening stock", () => {
    expect(stockDraftSchema.safeParse({
      ...draft,
      adjustment_type: "OPENING",
      lines: [{
        ingredient_id: id,
        quantity_delta: "-5"
      }]
    }).success).toBe(false);
  });

  it("rejects positive wastage", () => {
    expect(stockDraftSchema.safeParse({
      ...draft,
      adjustment_type: "WASTAGE"
    }).success).toBe(false);
  });

  it("accepts negative wastage", () => {
    expect(stockDraftSchema.safeParse({
      ...draft,
      adjustment_type: "WASTAGE",
      lines: [{
        ingredient_id: id,
        quantity_delta: "-5"
      }]
    }).success).toBe(true);
  });

  it.each([
    "status","approved_by","posted_at",
    "approval_request_id","created_by","company_id"
  ])("rejects restricted field %s", field => {
    expect(stockDraftSchema.safeParse({
      ...draft,[field]:id
    }).success).toBe(false);
  });

  it("rejects client supplied unit cost", () => {
    expect(stockDraftSchema.safeParse({
      ...draft,
      lines: [{
        ...draft.lines[0],
        unit_cost: "100"
      }]
    }).success).toBe(false);
  });

  it("rejects excessive line count", () => {
    expect(stockDraftSchema.safeParse({
      ...draft,
      lines: Array.from(
        {length:101},
        () => draft.lines[0]
      )
    }).success).toBe(false);
  });
});