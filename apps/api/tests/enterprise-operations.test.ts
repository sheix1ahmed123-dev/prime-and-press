import { describe, expect, it } from "vitest";

import {
  enterpriseResources
} from "../src/modules/enterprise-operations/enterprise-resources.js";

import {
  getEnterpriseResource,
  parseEnterpriseQuery,
  validateEnterpriseScope,
  buildEnterpriseQuery
} from "../src/modules/enterprise-operations/enterprise-operations.service.js";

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

describe("Phase 9 restricted resources", () => {
  it("contains 27 allowlisted resources", () => {
    expect(Object.keys(enterpriseResources)).toHaveLength(27);
  });

  it("contains 13 distinct read permissions", () => {
    const permissions = new Set(
      Object.values(enterpriseResources).map(
        resource => resource.permission
      )
    );

    expect(permissions.size).toBe(13);
  });

  for (const [name, resource] of Object.entries(
    enterpriseResources
  )) {
    it(`${name}: has a fixed safe table`, () => {
      expect(getEnterpriseResource(name)).toEqual(resource);

      expect(resource.table).toMatch(
        /^(branch_network|production|hospitality)\.[a-z_]+$/
      );

      expect(resource.permission).toMatch(/\.read$/);
    });

    it(`${name}: excludes restricted fields`, () => {
      expect(resource.fields).not.toMatch(
        /secret|password|token|external_|customer_id|legal_name|policy_data|notes|cursor_value|idempotency_key|confirmation_reference/
      );
    });

    it(`${name}: derives company scope from authorization`, () => {
      const query = buildEnterpriseQuery(
        name,
        companyScope,
        resource.scope === "BRANCH"
          ? { branchId }
          : {}
      );

      expect(query.sql).toContain("company_id = $1");
      expect(query.values[0]).toBe(companyId);

      if (resource.scope === "BRANCH") {
        expect(query.sql).toContain("branch_id = $2");
        expect(query.values[1]).toBe(branchId);
      }
    });
  }

  it.each([
    "unknown",
    "__proto__",
    "constructor",
    "toString",
    "production.batches"
  ])("rejects unknown resource %s", name => {
    expect(() => getEnterpriseResource(name)).toThrow();
  });
});

describe("Phase 9 query validation", () => {
  it("uses bounded defaults", () => {
    expect(parseEnterpriseQuery({})).toEqual({
      page: 1,
      limit: 25
    });
  });

  it("accepts valid pagination", () => {
    expect(parseEnterpriseQuery({
      page: "2",
      limit: "50"
    })).toEqual({
      page: 2,
      limit: 50
    });
  });

  it.each([
    { page: "0" },
    { page: "1001" },
    { limit: "101" },
    { limit: "-1" },
    { branchId: "invalid" },
    { companyId },
    { fields: "*" },
    { sort: "unsafe" }
  ])("rejects invalid query %j", query => {
    expect(() => parseEnterpriseQuery(query)).toThrow();
  });
});

describe("Phase 9 authorization scope", () => {
  it("allows company-wide resources to company scope", () => {
    expect(() => validateEnterpriseScope(
      "COMPANY", companyScope
    )).not.toThrow();
  });

  it("denies company-wide resources to branch scope", () => {
    expect(() => validateEnterpriseScope(
      "COMPANY", branchScope
    )).toThrow();
  });

  it("requires branch selection", () => {
    expect(() => validateEnterpriseScope(
      "BRANCH", companyScope
    )).toThrow();
  });

  it("allows an assigned branch", () => {
    expect(() => validateEnterpriseScope(
      "BRANCH", branchScope, branchId
    )).not.toThrow();
  });

  it("denies an unassigned branch", () => {
    expect(() => validateEnterpriseScope(
      "BRANCH", branchScope, otherBranch
    )).toThrow();
  });

  it("rejects branch filter on company resources", () => {
    expect(() => validateEnterpriseScope(
      "COMPANY", companyScope, branchId
    )).toThrow();
  });

  it("parameterizes pagination and branch identifiers", () => {
    const query = buildEnterpriseQuery(
      "production-batches",
      branchScope,
      {
        branchId,
        page: "2",
        limit: "10"
      }
    );

    expect(query.values).toEqual([
      companyId,
      branchId,
      11,
      10
    ]);

    expect(query.sql).toContain("LIMIT $3");
    expect(query.sql).toContain("OFFSET $4");
    expect(query.sql).not.toContain(companyId);
    expect(query.sql).not.toContain(branchId);
  });
});

describe("Phase 9 distribution security", () => {
  const distributionResources = [
    "distribution-requests",
    "distribution-request-lines"
  ];

  for (const name of distributionResources) {
    it(`${name}: denies branch-only access`, () => {
      expect(() => buildEnterpriseQuery(
        name,
        branchScope,
        { branchId }
      )).toThrow("Company-wide distribution access required.");
    });

    it(`${name}: denies unauthorized branch selection`, () => {
      expect(() => buildEnterpriseQuery(
        name,
        branchScope,
        { branchId: otherBranch }
      )).toThrow();
    });

    it(`${name}: requires explicit branch selection`, () => {
      expect(() => buildEnterpriseQuery(
        name,
        companyScope,
        {}
      )).toThrow("Select a branch.");
    });

    it(`${name}: permits company-wide scoped reads`, () => {
      const query = buildEnterpriseQuery(
        name,
        companyScope,
        { branchId }
      );

      expect(query.sql).toContain("company_id = $1");
      expect(query.sql).toContain("branch_id = $2");
      expect(query.values).toEqual([
        companyId,
        branchId,
        26,
        0
      ]);
    });

    it(`${name}: rejects caller-supplied company identity`, () => {
      expect(() => buildEnterpriseQuery(
        name,
        companyScope,
        {
          branchId,
          companyId: otherBranch
        }
      )).toThrow();
    });
  }
});
