import { describe, expect, it } from "vitest";

import {
  branchCreateSchema,
  brandCreateSchema,
  companyUpdateSchema,
  paginationSchema,
  statusUpdateSchema
} from "../src/modules/organization/organization.schemas.js";

const validBranch = {
  brandId: "11111111-1111-4111-8111-111111111111",
  name: "Main Branch",
  code: "MAIN",
  address: null,
  city: null,
  countryCode: "PK",
  currencyCode: "PKR",
  timezone: "Asia/Karachi",
  businessDayCutoff: "04:00"
};

describe("Organization validation", () => {
  it("accepts a valid branch", () => {
    expect(branchCreateSchema.safeParse(validBranch).success).toBe(true);
  });

  it("rejects invalid timezone", () => {
    expect(branchCreateSchema.safeParse({
      ...validBranch,
      timezone: "Invalid/Timezone"
    }).success).toBe(false);
  });

  it("rejects invalid currency format", () => {
    expect(branchCreateSchema.safeParse({
      ...validBranch,
      currencyCode: "pkr"
    }).success).toBe(false);
  });

  it("rejects invalid business day cutoff", () => {
    expect(branchCreateSchema.safeParse({
      ...validBranch,
      businessDayCutoff: "25:00"
    }).success).toBe(false);
  });

  it("rejects injected company scope", () => {
    expect(branchCreateSchema.safeParse({
      ...validBranch,
      companyId: validBranch.brandId
    }).success).toBe(false);
  });

  it("rejects blank brand names", () => {
    expect(brandCreateSchema.safeParse({
      name: "   ",
      code: "MAIN"
    }).success).toBe(false);
  });

  it("rejects invalid brand codes", () => {
    expect(brandCreateSchema.safeParse({
      name: "Prime & Press",
      code: "invalid code"
    }).success).toBe(false);
  });

  it("requires a valid update version", () => {
    expect(companyUpdateSchema.safeParse({
      name: "Prime & Press",
      legalName: null,
      version: 0
    }).success).toBe(false);
  });

  it("rejects oversized pagination", () => {
    expect(paginationSchema.safeParse({
      limit: 1000
    }).success).toBe(false);
  });

  it("provides bounded pagination defaults", () => {
    expect(paginationSchema.parse({})).toEqual({
      limit: 25,
      offset: 0
    });
  });

  it("rejects negative offsets", () => {
    expect(paginationSchema.safeParse({
      offset: -1
    }).success).toBe(false);
  });

  it("rejects unsupported status transitions", () => {
    expect(statusUpdateSchema.safeParse({
      status: "DELETED",
      version: 1
    }).success).toBe(false);
  });
});
