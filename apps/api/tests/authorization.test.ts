import { describe, expect, it } from "vitest";

import {
  resolvePermissionScope,
  permitsBranch
} from "../src/modules/access/authorization.js";

import type {
  PermissionGrant
} from "../src/modules/access/authorization.js";

const company = "11111111-1111-4111-8111-111111111111";
const branchA = "22222222-2222-4222-8222-222222222222";
const branchB = "33333333-3333-4333-8333-333333333333";
const otherCompany = "44444444-4444-4444-8444-444444444444";

const companyGrant: PermissionGrant = {
  scope_type: "COMPANY",
  branch_id: null,
  is_privileged: false,
  requires_approval: false
};

const branchGrant: PermissionGrant = {
  scope_type: "BRANCH",
  branch_id: branchA,
  is_privileged: false,
  requires_approval: false
};

describe("Permission-specific authorization", () => {
  it("denies missing permissions", () => {
    expect(resolvePermissionScope(company, [], false))
      .toBeNull();
  });

  it("supports explicit company permissions", () => {
    expect(resolvePermissionScope(
      company, [companyGrant], false
    )?.companyWide).toBe(true);
  });

  it("limits branch permissions to assigned branches", () => {
    const scope = resolvePermissionScope(
      company, [branchGrant], false
    )!;

    expect(scope.companyWide).toBe(false);
    expect(permitsBranch(scope, company, branchA)).toBe(true);
    expect(permitsBranch(scope, company, branchB)).toBe(false);
  });

  it("rejects cross-company access", () => {
    const scope = resolvePermissionScope(
      company, [companyGrant], false
    )!;

    expect(permitsBranch(
      scope, otherCompany, branchA
    )).toBe(false);
  });

  it("requires MFA for privileged grants", () => {
    expect(resolvePermissionScope(company, [{
      ...companyGrant,
      is_privileged: true
    }], false)).toBeNull();
  });

  it("accepts privileged grants after verified MFA", () => {
    expect(resolvePermissionScope(company, [{
      ...companyGrant,
      is_privileged: true
    }], true)?.companyWide).toBe(true);
  });

  it("blocks approval-required operations", () => {
    expect(resolvePermissionScope(company, [{
      ...companyGrant,
      requires_approval: true
    }], true)).toBeNull();
  });

  it("does not elevate branch access without MFA", () => {
    const scope = resolvePermissionScope(company, [
      branchGrant,
      { ...companyGrant, is_privileged: true }
    ], false);

    expect(scope?.companyWide).toBe(false);
    expect(scope?.branchIds).toEqual([branchA]);
  });

  it("deduplicates branch permissions", () => {
    expect(resolvePermissionScope(company, [
      branchGrant, branchGrant
    ], false)?.branchIds).toEqual([branchA]);
  });

  it("rejects malformed company grants", () => {
    expect(resolvePermissionScope(company, [{
      ...companyGrant,
      branch_id: branchA
    }], false)).toBeNull();
  });

  it("rejects branch grants without branch identity", () => {
    expect(resolvePermissionScope(company, [{
      ...branchGrant,
      branch_id: null
    }], false)).toBeNull();
  });
});
