import { describe, expect, it } from "vitest";
import {
  parseQuantity,
  parseMinor,
  calculatePurchaseOrder,
  validateReceiving,
  validatePurchaseReturn,
  calculateInvoiceMatch,
  calculateTransfer,
} from "../src/modules/supply-chain/supply-calculations.js";

import {
  parseSupplyResource,
  supplyQuerySchema,
} from "../src/modules/supply-chain/supply-chain.service.js";

import {
  supplyResources,
} from "../src/modules/supply-chain/supply-resources.js";

describe("Exact quantities and money", () => {
  it("parses exact fractional quantities", () => {
    expect(parseQuantity("1.234567")).toBe(1234567n);
  });

  it.each([
    "-1", "1e3", "NaN", "0.0000001",
    "100000000000000", " 1", "1.2.3",
  ])("rejects invalid quantity %s", (value) => {
    expect(() => parseQuantity(value)).toThrow();
  });

  it.each([
    "-1", "1.5", "1e4", "9223372036854775808",
  ])("rejects invalid money %s", (value) => {
    expect(() => parseMinor(value)).toThrow();
  });
});

describe("Purchase calculations", () => {
  const line = {
    quantity: "2.5",
    unitPriceMinor: "1000",
    discountMinor: "100",
    taxMinor: "50",
  };

  it("calculates exact totals", () => {
    expect(calculatePurchaseOrder([line])).toMatchObject({
      subtotalMinor: "2500",
      discountMinor: "100",
      taxMinor: "50",
      totalMinor: "2450",
    });
  });

  it("rounds half up", () => {
    expect(calculatePurchaseOrder([{
      quantity: "0.5",
      unitPriceMinor: "1",
      discountMinor: "0",
      taxMinor: "0",
    }]).totalMinor).toBe("1");
  });

  it("rejects excessive discounts", () => {
    expect(() => calculatePurchaseOrder([{
      ...line, discountMinor: "2501",
    }])).toThrow();
  });

  it("rejects empty orders", () => {
    expect(() => calculatePurchaseOrder([])).toThrow();
  });

  it("rejects zero quantity", () => {
    expect(() => calculatePurchaseOrder([{
      ...line, quantity: "0",
    }])).toThrow();
  });

  it("rejects monetary overflow", () => {
    expect(() => calculatePurchaseOrder([{
      ...line,
      unitPriceMinor: "9223372036854775807",
    }])).toThrow();
  });

  it("rejects excessive line counts", () => {
    expect(() => calculatePurchaseOrder(
      Array.from({ length: 101 }, () => line),
    )).toThrow();
  });
});

describe("Receiving and returns", () => {
  const receipt = {
    ordered: "100",
    previouslyReceived: "30",
    received: "20",
    accepted: "18",
    rejected: "2",
  };

  it("supports partial receiving", () => {
    expect(validateReceiving(receipt).outstanding)
      .toBe("50.000000");
  });

  it("rejects excessive receiving", () => {
    expect(() => validateReceiving({
      ...receipt, previouslyReceived: "90",
    })).toThrow();
  });

  it("rejects inconsistent acceptance", () => {
    expect(() => validateReceiving({
      ...receipt, rejected: "3",
    })).toThrow();
  });

  it("rejects zero receiving", () => {
    expect(() => validateReceiving({
      ...receipt,
      received: "0",
      accepted: "0",
      rejected: "0",
    })).toThrow();
  });

  it("calculates eligible returns", () => {
    expect(validatePurchaseReturn({
      accepted: "20",
      previouslyReturned: "5",
      requestedReturn: "3",
    }).remainingReturnable).toBe("12.000000");
  });

  it("rejects excessive returns", () => {
    expect(() => validatePurchaseReturn({
      accepted: "20",
      previouslyReturned: "15",
      requestedReturn: "6",
    })).toThrow();
  });
});

describe("Invoice matching", () => {
  const invoice = {
    orderedQuantity: "100",
    acceptedQuantity: "80",
    returnedQuantity: "5",
    previouslyInvoicedQuantity: "25",
    invoiceQuantity: "50",
    expectedMinor: "50000",
    invoiceMinor: "50000",
  };

  it("matches exact evidence", () => {
    expect(calculateInvoiceMatch(invoice)).toMatchObject({
      matched: true,
      eligibleQuantity: "50.000000",
      postingEnabled: false,
    });
  });

  it("detects monetary discrepancies", () => {
    expect(calculateInvoiceMatch({
      ...invoice, invoiceMinor: "50001",
    })).toMatchObject({
      matched: false,
      differenceMinor: "1",
    });
  });

  it("detects excessive invoiced quantity", () => {
    expect(calculateInvoiceMatch({
      ...invoice, invoiceQuantity: "51",
    }).matched).toBe(false);
  });

  it("rejects invalid receipt evidence", () => {
    expect(() => calculateInvoiceMatch({
      ...invoice, acceptedQuantity: "101",
    })).toThrow();
  });

  it("rejects excessive previous allocations", () => {
    expect(() => calculateInvoiceMatch({
      ...invoice, previouslyInvoicedQuantity: "76",
    })).toThrow();
  });
});

describe("Transfer conservation", () => {
  const transfer = {
    approved: "100",
    dispatched: "70",
    received: "40",
    resolvedLoss: "0",
  };

  it("calculates in-transit quantities", () => {
    expect(calculateTransfer(transfer)).toMatchObject({
      awaitingDispatch: "30.000000",
      inTransit: "30.000000",
      postingEnabled: false,
    });
  });

  it("rejects excessive dispatch", () => {
    expect(() => calculateTransfer({
      ...transfer, dispatched: "101",
    })).toThrow();
  });

  it("rejects excessive receiving", () => {
    expect(() => calculateTransfer({
      ...transfer, received: "71",
    })).toThrow();
  });

  it("accounts for resolved loss", () => {
    expect(calculateTransfer({
      ...transfer, resolvedLoss: "5",
    }).inTransit).toBe("25.000000");
  });

  it("rejects excessive resolved loss", () => {
    expect(() => calculateTransfer({
      ...transfer, resolvedLoss: "31",
    })).toThrow();
  });
});

describe("Supply API contracts", () => {
  it("registers 36 resources", () => {
    expect(Object.keys(supplyResources)).toHaveLength(36);
  });

  it("accepts registered resources", () => {
    expect(parseSupplyResource("purchase-orders"))
      .toBe("purchase-orders");
  });

  it.each([
    "unknown", "__proto__", "constructor",
    "purchase-orders; DROP TABLE",
  ])("rejects unknown resource %s", (resource) => {
    expect(() => parseSupplyResource(resource)).toThrow();
  });

  it("applies bounded defaults", () => {
    expect(supplyQuerySchema.parse({})).toEqual({
      page: 1,
      limit: 25,
    });
  });

  it.each([
    { limit: "101" },
    { limit: "0" },
    { page: "1001" },
    { page: "-1" },
    { branchId: "invalid" },
    { unexpected: "value" },
  ])("rejects invalid query %j", (query) => {
    expect(supplyQuerySchema.safeParse(query).success)
      .toBe(false);
  });

  it("excludes internal security fields", () => {
    for (const resource of Object.values(supplyResources)) {
      expect(resource.columns).not.toContain("payload_digest");
      expect(resource.columns).not.toContain("idempotency_key");
    }
  });
});
