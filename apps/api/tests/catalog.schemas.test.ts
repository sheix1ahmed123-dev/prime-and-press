import { describe, expect, it } from "vitest";

import {
  catalogQuerySchema,
  catalogResourceSchema,
  catalogResources
} from "../src/modules/catalog/catalog.schemas.js";

describe("Phase 3 catalog validation", () => {
  it("registers 24 supported resources", () => {
    expect(catalogResources).toHaveLength(24);
  });

  it("uses bounded pagination defaults", () => {
    expect(catalogQuerySchema.parse({})).toEqual({
      page: 1,
      limit: 25
    });
  });

  it("accepts valid pagination", () => {
    expect(catalogQuerySchema.parse({
      page: "2",
      limit: "50"
    })).toEqual({
      page: 2,
      limit: 50
    });
  });

  it.each([
    { page: 0 },
    { page: -1 },
    { page: 10001 },
    { page: 1.5 },
    { limit: 0 },
    { limit: 101 },
    { limit: "invalid" },
    { branchId: "invalid" },
    { companyId: "unauthorized" }
  ])("rejects invalid query %j", (query) => {
    expect(catalogQuerySchema.safeParse(query).success).toBe(false);
  });

  it("rejects unregistered resources", () => {
    expect(catalogResourceSchema.safeParse(
      "identity.users"
    ).success).toBe(false);
  });

  it("rejects SQL injection in resource name", () => {
    expect(catalogResourceSchema.safeParse(
      "items; DROP TABLE menu.items"
    ).success).toBe(false);
  });
});
