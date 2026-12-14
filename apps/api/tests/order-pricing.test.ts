import { describe, expect, it } from "vitest";
import {
  calculateSubtotal,
  parseMinor,
  orderRequestSchema,
} from "../src/modules/selling/order-pricing.js";

const a = "11111111-1111-4111-8111-111111111111";
const b = "22222222-2222-4222-8222-222222222222";

const order = {
  branchId: a,
  orderId: b,
  channel: "POS",
  orderType: "TAKEAWAY",
  shiftId: a,
  items: [{
    itemId: a,
    variantId: b,
    quantity: 2,
  }],
};

describe("Exact selling calculations", () => {
  it("calculates exact minor units", () => {
    expect(calculateSubtotal([
      { unitPriceMinor: "12550", quantity: 3 },
      { unitPriceMinor: "999", quantity: 2 },
    ]).subtotalMinor).toBe("39648");
  });

  it("supports zero-priced items", () => {
    expect(calculateSubtotal([
      { unitPriceMinor: "0", quantity: 1 },
    ]).subtotalMinor).toBe("0");
  });

  it("preserves values above JS safe integer range", () => {
    expect(calculateSubtotal([
      { unitPriceMinor: "9007199254740993", quantity: 2 },
    ]).subtotalMinor).toBe("18014398509481986");
  });

  it.each([
    "-1", "1.25", "1e5", "NaN", "Infinity",
    "", "01", "9223372036854775808",
  ])("rejects invalid amount %s", value => {
    expect(() => parseMinor(value)).toThrow();
  });

  it("rejects multiplication overflow", () => {
    expect(() => calculateSubtotal([
      { unitPriceMinor: "9223372036854775807", quantity: 2 },
    ])).toThrow();
  });

  it("rejects subtotal overflow", () => {
    expect(() => calculateSubtotal([
      { unitPriceMinor: "9223372036854775807", quantity: 1 },
      { unitPriceMinor: "1", quantity: 1 },
    ])).toThrow();
  });

  it.each([0, -1, 1.5, 1001])(
    "rejects invalid quantity %s", quantity => {
      expect(() => calculateSubtotal([
        { unitPriceMinor: "100", quantity },
      ])).toThrow();
    },
  );

  it("rejects empty orders", () => {
    expect(() => calculateSubtotal([])).toThrow();
  });

  it("does not claim tax or settlement completion", () => {
    const result = calculateSubtotal([
      { unitPriceMinor: "100", quantity: 1 },
    ]);

    expect(result.taxCalculated).toBe(false);
    expect(result.settlementEnabled).toBe(false);
  });
});

describe("Order creation contract", () => {
  it("accepts takeaway order", () => {
    expect(orderRequestSchema.safeParse(order).success)
      .toBe(true);
  });

  it("requires POS shift", () => {
    expect(orderRequestSchema.safeParse({
      ...order, shiftId: undefined,
    }).success).toBe(false);
  });

  it("requires dining session", () => {
    expect(orderRequestSchema.safeParse({
      ...order, orderType: "DINE_IN",
    }).success).toBe(false);
  });

  it("rejects client-supplied price", () => {
    expect(orderRequestSchema.safeParse({
      ...order,
      items: [{
        ...order.items[0],
        unitPriceMinor: "1",
      }],
    }).success).toBe(false);
  });

  it("rejects client-supplied tax", () => {
    expect(orderRequestSchema.safeParse({
      ...order, taxMinor: "0",
    }).success).toBe(false);
  });

  it("rejects paid status injection", () => {
    expect(orderRequestSchema.safeParse({
      ...order, paymentStatus: "PAID",
    }).success).toBe(false);
  });

  it("rejects duplicate line IDs", () => {
    expect(orderRequestSchema.safeParse({
      ...order,
      items: [order.items[0], order.items[0]],
    }).success).toBe(false);
  });

  it("rejects oversized orders", () => {
    expect(orderRequestSchema.safeParse({
      ...order,
      items: Array(101).fill(order.items[0]),
    }).success).toBe(false);
  });

  it("rejects takeaway session", () => {
    expect(orderRequestSchema.safeParse({
      ...order, sessionId: a,
    }).success).toBe(false);
  });
});