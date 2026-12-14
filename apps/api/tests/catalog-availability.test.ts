import { describe, expect, it } from "vitest";
import {
  writeDefinitions
} from "../src/modules/catalog/catalog-write.schemas.js";

const schema = writeDefinitions["branch-availability"];
const id = "11111111-1111-4111-8111-111111111111";

describe("Branch availability", () => {
  it("accepts available variant", () => {
    expect(schema.create.safeParse({
      branch_id: id,
      variant_id: id,
      is_available: true
    }).success).toBe(true);
  });

  it("requires unavailable reason", () => {
    expect(schema.create.safeParse({
      branch_id: id,
      variant_id: id,
      is_available: false
    }).success).toBe(false);
  });

  it("accepts unavailable variant with reason", () => {
    expect(schema.update.safeParse({
      is_available: false,
      unavailable_reason: "Sold out"
    }).success).toBe(true);
  });

  it("requires clearing reason when available", () => {
    expect(schema.update.safeParse({
      is_available: true,
      unavailable_reason: "Sold out"
    }).success).toBe(false);
  });

  it("blocks branch identity changes", () => {
    expect(schema.update.safeParse({
      branch_id: id,
      is_available: true,
      unavailable_reason: null
    }).success).toBe(false);
  });
});