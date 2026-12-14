import { describe, expect, it } from "vitest";
import {
  operationSchema,
  operationListSchema,
} from "../src/modules/selling/operations.schemas.js";

const a = "11111111-1111-4111-8111-111111111111";
const b = "22222222-2222-4222-8222-222222222222";
const c = "33333333-3333-4333-8333-333333333333";
const d = "44444444-4444-4444-8444-444444444444";
const e = "55555555-5555-4555-8555-555555555555";

const open = {
  operation: "open-table",
  branchId: a,
  tableId: b,
  sessionId: c,
  guestCount: 4,
};

const transfer = {
  operation: "transfer-table",
  branchId: a,
  sessionId: c,
  sourceTableId: b,
  destinationTableId: d,
  transferId: e,
  version: 1,
  reason: "Guest requested another table",
};

const shift = {
  operation: "open-shift",
  branchId: a,
  terminalId: b,
  shiftId: c,
};

describe("Selling operations contracts", () => {
  it("accepts table opening", () => {
    expect(operationSchema.safeParse(open).success).toBe(true);
  });

  it("rejects zero guests", () => {
    expect(operationSchema.safeParse({
      ...open, guestCount: 0,
    }).success).toBe(false);
  });

  it("rejects fractional guest counts", () => {
    expect(operationSchema.safeParse({
      ...open, guestCount: 1.5,
    }).success).toBe(false);
  });

  it("rejects invalid branch", () => {
    expect(operationSchema.safeParse({
      ...open, branchId: "invalid",
    }).success).toBe(false);
  });

  it("rejects company injection", () => {
    expect(operationSchema.safeParse({
      ...open, companyId: a,
    }).success).toBe(false);
  });

  it("rejects actor injection", () => {
    expect(operationSchema.safeParse({
      ...open, openedBy: a,
    }).success).toBe(false);
  });

  it("accepts transfer", () => {
    expect(operationSchema.safeParse(transfer).success).toBe(true);
  });

  it("rejects same destination", () => {
    expect(operationSchema.safeParse({
      ...transfer, destinationTableId: b,
    }).success).toBe(false);
  });

  it("rejects missing transfer reason", () => {
    expect(operationSchema.safeParse({
      ...transfer, reason: "",
    }).success).toBe(false);
  });

  it("rejects invalid version", () => {
    expect(operationSchema.safeParse({
      ...transfer, version: 0,
    }).success).toBe(false);
  });

  it("accepts zero-float shift request", () => {
    expect(operationSchema.safeParse(shift).success).toBe(true);
  });

  it("rejects arbitrary opening cash", () => {
    expect(operationSchema.safeParse({
      ...shift, openingCashMinor: "10000",
    }).success).toBe(false);
  });

  it("rejects cashier impersonation", () => {
    expect(operationSchema.safeParse({
      ...shift, cashierId: a,
    }).success).toBe(false);
  });

  it("rejects currency manipulation", () => {
    expect(operationSchema.safeParse({
      ...shift, currencyCode: "USD",
    }).success).toBe(false);
  });

  it("rejects payment operation", () => {
    expect(operationSchema.safeParse({
      operation: "confirm-payment",
    }).success).toBe(false);
  });

  it("accepts active session listing", () => {
    expect(operationListSchema.safeParse({
      branchId: a, resource: "sessions",
    }).success).toBe(true);
  });

  it("rejects unbounded listing", () => {
    expect(operationListSchema.safeParse({
      branchId: a, resource: "shifts", limit: 1000,
    }).success).toBe(false);
  });
});