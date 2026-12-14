import { describe, expect, it } from "vitest";
import {
  dispatchSchema,
  kitchenProgressSchema,
  validKitchenTransition,
} from "../src/modules/selling/kitchen-dispatch.schemas.js";

const id = "11111111-1111-4111-8111-111111111111";

const request = {
  branchId: id,
  orderId: id,
  dispatchId: id,
  version: 1,
};

describe("Kitchen dispatch contracts", () => {
  it("accepts valid dispatch", () => {
    expect(dispatchSchema.safeParse(request).success)
      .toBe(true);
  });

  it("requires dispatch ID", () => {
    expect(dispatchSchema.safeParse({
      ...request, dispatchId: undefined,
    }).success).toBe(false);
  });

  it("requires branch ID", () => {
    expect(dispatchSchema.safeParse({
      ...request, branchId: undefined,
    }).success).toBe(false);
  });

  it("rejects invalid version", () => {
    expect(dispatchSchema.safeParse({
      ...request, version: 0,
    }).success).toBe(false);
  });

  it("rejects actor impersonation", () => {
    expect(dispatchSchema.safeParse({
      ...request, actorId: id,
    }).success).toBe(false);
  });

  it("rejects client station selection", () => {
    expect(dispatchSchema.safeParse({
      ...request, stationId: id,
    }).success).toBe(false);
  });

  it("rejects payment status injection", () => {
    expect(dispatchSchema.safeParse({
      ...request, paymentStatus: "PAID",
    }).success).toBe(false);
  });

  it.each([
    ["QUEUED", "PREPARING"],
    ["PREPARING", "READY"],
    ["READY", "SERVED"],
  ])("allows %s to %s", (from, to) => {
    expect(validKitchenTransition(from, to)).toBe(true);
  });

  it.each([
    ["QUEUED", "SERVED"],
    ["QUEUED", "READY"],
    ["READY", "PREPARING"],
    ["SERVED", "READY"],
    ["CANCELLED", "PREPARING"],
    ["PREPARING", "CANCELLED"],
  ])("rejects %s to %s", (from, to) => {
    expect(validKitchenTransition(from, to)).toBe(false);
  });

  it("accepts preparation request", () => {
    expect(kitchenProgressSchema.safeParse({
      branchId: id,
      ticketId: id,
      version: 1,
      status: "PREPARING",
    }).success).toBe(true);
  });

  it("rejects unverified cancellation", () => {
    expect(kitchenProgressSchema.safeParse({
      branchId: id,
      ticketId: id,
      version: 1,
      status: "CANCELLED",
    }).success).toBe(false);
  });
});