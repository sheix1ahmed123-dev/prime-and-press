import { describe,expect,it } from "vitest";

import {
  writeDefinitions,
  writeResourceSchema,
  updateEnvelopeSchema
} from "../src/modules/catalog/catalog-write.schemas.js";

describe("Catalog write validation",() => {
  it("supports 16 controlled write resources",() => {
    expect(Object.keys(writeDefinitions)).toHaveLength(16);
  });

  it("accepts a valid category",() => {
    expect(writeDefinitions.categories.create.safeParse({
      code:"BURGERS",
      name:"Burgers"
    }).success).toBe(true);
  });

  it.each([
    "stock-balances",
    "stock-movements",
    "stock-adjustments",
    "branch-prices",
    "recipe-versions"
  ])("blocks restricted write resource %s",(resource) => {
    expect(writeResourceSchema.safeParse(resource).success)
      .toBe(false);
  });

  it.each([
    {company_id:"injected"},
    {id:"injected"},
    {status:"ACTIVE"},
    {version:1},
    {unknown_field:true}
  ])("rejects unauthorized fields %j",(extra) => {
    expect(writeDefinitions.categories.create.safeParse({
      code:"BURGERS",
      name:"Burgers",
      ...extra
    }).success).toBe(false);
  });

  it("rejects invalid modifier selection limits",() => {
    expect(writeDefinitions["modifier-groups"].create.safeParse({
      name:"Extras",
      min_selections:5,
      max_selections:2
    }).success).toBe(false);
  });

  it("rejects changing ingredient measurement identity",() => {
    expect(writeDefinitions.ingredients.update.safeParse({
      base_unit_id:"123e4567-e89b-12d3-a456-426614174000"
    }).success).toBe(false);
  });

  it("requires optimistic version",() => {
    expect(updateEnvelopeSchema.safeParse({
      changes:{name:"Updated"}
    }).success).toBe(false);
  });

  it("rejects negative version",() => {
    expect(updateEnvelopeSchema.safeParse({
      version:-1,
      changes:{name:"Updated"}
    }).success).toBe(false);
  });

  it("rejects invalid unit dimension",() => {
    expect(writeDefinitions.units.create.safeParse({
      code:"KG",
      name:"Kilogram",
      dimension:"UNKNOWN"
    }).success).toBe(false);
  });
});
