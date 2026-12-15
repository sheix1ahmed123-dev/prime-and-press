import { describe, expect, it } from "vitest";
import {
  getResource,
  parseChannelQuery,
  validateChannelScope
} from "../src/modules/customer-channels/customer-channels.service.js";
import {
  channelResources
} from "../src/modules/customer-channels/channel-resources.js";

const companyId = "10000000-0000-4000-8000-000000000001";
const branchId = "20000000-0000-4000-8000-000000000001";
const otherBranch = "20000000-0000-4000-8000-000000000002";

const companyScope = {
  companyId,
  companyWide: true,
  branchIds: []
};

const branchScope = {
  companyId,
  companyWide: false,
  branchIds: [branchId]
};

describe("Phase 8 restricted resources", () => {
  it("contains exactly 22 resources", () => {
    expect(Object.keys(channelResources)).toHaveLength(22);
  });

  for (const [name, resource] of Object.entries(channelResources)) {
    it(`${name}: uses an allowlisted resource`, () => {
      expect(getResource(name)).toEqual(resource);
      expect(resource.table).toMatch(/^[a-z_]+\.[a-z_]+$/);
      expect(resource.permission).toMatch(/^[a-z_.]+$/);
    });

    it(`${name}: excludes private and credential fields`, () => {
      expect(resource.fields).not.toMatch(
        /token_digest|code_digest|secret_reference|display_name|guest_name|email|phone|address_line|password|subject/
      );
    });
  }

  it.each(["unknown", "__proto__", "constructor", "toString"])(
    "rejects unknown resource %s",
    (name) => {
      expect(() => getResource(name)).toThrow();
    }
  );
});

describe("Phase 8 query validation", () => {
  it("applies bounded defaults", () => {
    expect(parseChannelQuery({})).toEqual({ page: 1, limit: 25 });
  });

  it("accepts valid pagination", () => {
    expect(parseChannelQuery({ page: "2", limit: "50" }))
      .toEqual({ page: 2, limit: 50 });
  });

  it.each([
    { page: 0 },
    { page: 1001 },
    { page: 1.5 },
    { limit: 0 },
    { limit: 101 },
    { limit: "invalid" },
    { branchId: "invalid" },
    { companyId },
    { sort: "email" },
    { search: "customer" }
  ])("rejects invalid query %j", (query) => {
    expect(() => parseChannelQuery(query)).toThrow();
  });
});

describe("Phase 8 authorization boundaries", () => {
  it("allows company-wide resources", () => {
    expect(() => validateChannelScope("COMPANY", companyScope))
      .not.toThrow();
  });

  it("denies branch users company-wide resources", () => {
    expect(() => validateChannelScope("COMPANY", branchScope))
      .toThrow();
  });

  it("rejects branch filters on company resources", () => {
    expect(() => validateChannelScope("COMPANY", companyScope, branchId))
      .toThrow();
  });

  it("requires branch selection", () => {
    expect(() => validateChannelScope("BRANCH", companyScope))
      .toThrow();
  });

  it("allows authorized branch", () => {
    expect(() => validateChannelScope("BRANCH", branchScope, branchId))
      .not.toThrow();
  });

  it("denies unauthorized branch", () => {
    expect(() => validateChannelScope("BRANCH", branchScope, otherBranch))
      .toThrow();
  });
});
