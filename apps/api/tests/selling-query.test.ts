import { describe, expect, it } from "vitest";
import {
  sellingQuerySchema,
  sellingDetailSchema,
} from "../src/modules/selling/selling-query.service.js";

const id = "11111111-1111-4111-8111-111111111111";

describe("Protected selling query contracts", () => {
  it("accepts order listing", () => {
    expect(sellingQuerySchema.safeParse({
      branchId: id, resource: "orders",
    }).success).toBe(true);
  });

  it("accepts station ticket listing", () => {
    expect(sellingQuerySchema.safeParse({
      branchId: id, resource: "tickets", stationId: id,
    }).success).toBe(true);
  });

  it("rejects station filter for orders", () => {
    expect(sellingQuerySchema.safeParse({
      branchId: id, resource: "orders", stationId: id,
    }).success).toBe(false);
  });

  it("requires branch scope", () => {
    expect(sellingQuerySchema.safeParse({
      resource: "orders",
    }).success).toBe(false);
  });

  it("rejects unknown resources", () => {
    expect(sellingQuerySchema.safeParse({
      branchId: id, resource: "payments",
    }).success).toBe(false);
  });

  it("rejects company injection", () => {
    expect(sellingQuerySchema.safeParse({
      branchId: id, resource: "orders", companyId: id,
    }).success).toBe(false);
  });

  it("rejects excessive page sizes", () => {
    expect(sellingQuerySchema.safeParse({
      branchId: id, resource: "orders", limit: 1000,
    }).success).toBe(false);
  });

  it("rejects invalid page", () => {
    expect(sellingQuerySchema.safeParse({
      branchId: id, resource: "orders", page: 0,
    }).success).toBe(false);
  });

  it("rejects arbitrary SQL filters", () => {
    expect(sellingQuerySchema.safeParse({
      branchId: id, resource: "orders", filter: "1=1",
    }).success).toBe(false);
  });

  it("accepts order details", () => {
    expect(sellingDetailSchema.safeParse({
      branchId: id, resource: "orders", id,
    }).success).toBe(true);
  });

  it("accepts ticket details", () => {
    expect(sellingDetailSchema.safeParse({
      branchId: id, resource: "tickets", id,
    }).success).toBe(true);
  });

  it("rejects invalid detail ID", () => {
    expect(sellingDetailSchema.safeParse({
      branchId: id, resource: "orders", id: "invalid",
    }).success).toBe(false);
  });
});