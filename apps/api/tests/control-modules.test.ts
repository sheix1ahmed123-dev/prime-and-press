import { describe, expect, it } from "vitest";

import { controlResources } from
  "../src/modules/control-modules/control-resources.js";

import {
  getControlResource,
  parseControlQuery,
  validateControlScope,
  buildControlQuery
} from "../src/modules/control-modules/control-modules.service.js";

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

describe("Phase 10 restricted resources", () => {
  it("contains 24 resources", () => {
    expect(Object.keys(controlResources)).toHaveLength(24);
  });

  it("uses 12 read permissions", () => {
    expect(new Set(
      Object.values(controlResources).map(r => r.permission)
    ).size).toBe(12);
  });

  for (const [name, resource] of Object.entries(
    controlResources
  )) {
    it(`${name}: uses a fixed allowlisted table`, () => {
      expect(getControlResource(name)).toEqual(resource);

      expect(resource.table).toMatch(
        /^(feedback|quality|maintenance)\.[a-z_]+$/
      );

      expect(resource.permission).toMatch(/\.read$/);
    });

    it(`${name}: excludes sensitive fields`, () => {
      expect(resource.fields).not.toMatch(
        /customer_id|employee|description|subject|notes|reason|token|secret|password|submission_key|text_value|review_url|journal_entry|supplier_id|created_by/
      );
    });

    it(`${name}: enforces company scope`, () => {
      const query = buildControlQuery(
        name,
        companyScope,
        resource.scope === "BRANCH" ? { branchId } : {}
      );

      expect(query.sql).toContain("company_id = $1");
      expect(query.values[0]).toBe(companyId);
      expect(query.sql).not.toContain(companyId);
    });

    it(`${name}: enforces resource-specific scope`, () => {
      if (resource.scope === "BRANCH") {
        expect(() => buildControlQuery(
          name, branchScope, { branchId: otherBranch }
        )).toThrow();

        expect(() => buildControlQuery(
          name, companyScope, {}
        )).toThrow();

        const query = buildControlQuery(
          name, branchScope, { branchId }
        );

        expect(query.sql).toContain("branch_id = $2");
        expect(query.values[1]).toBe(branchId);
      } else {
        expect(() => buildControlQuery(
          name, branchScope, {}
        )).toThrow();

        expect(() => buildControlQuery(
          name, companyScope, { branchId }
        )).toThrow();
      }
    });
  }

  it.each([
    "unknown",
    "__proto__",
    "constructor",
    "toString",
    "feedback.survey_answers"
  ])("rejects resource %s", name => {
    expect(() => getControlResource(name)).toThrow();
  });
});

describe("Phase 10 query validation", () => {
  it("uses bounded defaults", () => {
    expect(parseControlQuery({})).toEqual({
      page: 1,
      limit: 25
    });
  });

  it.each([
    { page: "0" },
    { page: "1001" },
    { limit: "0" },
    { limit: "101" },
    { page: "1.5" },
    { branchId: "invalid" },
    { companyId },
    { fields: "*" },
    { sort: "unsafe" },
    { page: "1;DROP TABLE feedback.survey_templates" }
  ])("rejects invalid input %j", raw => {
    expect(() => parseControlQuery(raw)).toThrow();
  });

  it("parameterizes pagination", () => {
    const query = buildControlQuery(
      "survey-responses",
      branchScope,
      { branchId, page: "2", limit: "10" }
    );

    expect(query.values).toEqual([
      companyId, branchId, 11, 10
    ]);

    expect(query.sql).toContain("LIMIT $3");
    expect(query.sql).toContain("OFFSET $4");
  });

  it("rejects unauthorized company access", () => {
    expect(() => validateControlScope(
      "COMPANY", branchScope
    )).toThrow();
  });
});
