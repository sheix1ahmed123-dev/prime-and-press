import { describe, expect, it } from "vitest";
import {
  recipeWorkflowSchema
} from "../src/modules/catalog/recipe-workflow.service.js";

const id = "11111111-1111-4111-8111-111111111111";

const ingredient = {
  operation: "recipe-ingredient",
  recipe_version_id: id,
  ingredient_id: id,
  unit_id: id,
  quantity: "1.125000"
};

describe("Recipe workflow contracts", () => {
  it("accepts recipe draft", () => {
    expect(recipeWorkflowSchema.safeParse({
      operation: "recipe-draft",
      recipe_id: id,
      yield_quantity: "10"
    }).success).toBe(true);
  });

  it("rejects caller supplied recipe version", () => {
    expect(recipeWorkflowSchema.safeParse({
      operation: "recipe-draft",
      recipe_id: id,
      yield_quantity: "10",
      version_number: 1
    }).success).toBe(false);
  });

  it("accepts exact ingredient quantity", () => {
    expect(recipeWorkflowSchema.safeParse(
      ingredient
    ).success).toBe(true);
  });

  it.each(["0","-1","1e3","1.1234567"])(
    "rejects invalid quantity %s", quantity => {
      expect(recipeWorkflowSchema.safeParse({
        ...ingredient,quantity
      }).success).toBe(false);
    }
  );

  it("rejects caller calculated base quantity", () => {
    expect(recipeWorkflowSchema.safeParse({
      ...ingredient,base_quantity: "999"
    }).success).toBe(false);
  });

  it.each(["101","-1","100.000001"])(
    "rejects invalid wastage %s", wastage_percent => {
      expect(recipeWorkflowSchema.safeParse({
        ...ingredient,wastage_percent
      }).success).toBe(false);
    }
  );

  it("accepts publication with expected identity", () => {
    expect(recipeWorkflowSchema.safeParse({
      operation: "recipe-publish",
      recipe_version_id: id,
      expected_published_id: null
    }).success).toBe(true);
  });

  it("requires publication conflict protection", () => {
    expect(recipeWorkflowSchema.safeParse({
      operation: "recipe-publish",
      recipe_version_id: id
    }).success).toBe(false);
  });

  it("rejects direct published recipe editing", () => {
    expect(recipeWorkflowSchema.safeParse({
      operation: "recipe-update-published"
    }).success).toBe(false);
  });

  it("accepts modifier group assignment", () => {
    expect(recipeWorkflowSchema.safeParse({
      operation: "modifier-assignment",
      item_id: id,
      group_id: id,
      sort_order: 1
    }).success).toBe(true);
  });

  it("rejects company identity injection", () => {
    expect(recipeWorkflowSchema.safeParse({
      ...ingredient,company_id: id
    }).success).toBe(false);
  });

  it("rejects stock posting", () => {
    expect(recipeWorkflowSchema.safeParse({
      operation: "stock-post"
    }).success).toBe(false);
  });
});