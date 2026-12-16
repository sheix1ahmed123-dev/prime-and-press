import { describe, expect, it } from "vitest";
import {
  calculateCashSettlement,
} from "../src/modules/finance/cash-settlement.js";

describe("Cash settlement calculations", () => {
  it("settles exact cash", () => {
    expect(calculateCashSettlement({
      totalMinor: "255000",
      allocatedMinor: "0",
      tenderedMinor: "255000",
    })).toEqual({
      amountMinor: "255000",
      tenderedMinor: "255000",
      changeMinor: "0",
      allocatedMinor: "255000",
      outstandingMinor: "0",
      paymentStatus: "PAID",
    });
  });

  it("calculates correct cash change", () => {
    const result = calculateCashSettlement({
      totalMinor: "255000",
      allocatedMinor: "0",
      tenderedMinor: "300000",
    });

    expect(result.changeMinor).toBe("45000");
    expect(result.amountMinor).toBe("255000");
  });

  it("settles the remaining outstanding amount", () => {
    const result = calculateCashSettlement({
      totalMinor: "255000",
      allocatedMinor: "100000",
      tenderedMinor: "200000",
    });

    expect(result.amountMinor).toBe("155000");
    expect(result.changeMinor).toBe("45000");
  });

  it.each([
    ["255000", "0", "254999"],
    ["255000", "255000", "300000"],
    ["255000", "255001", "300000"],
    ["0", "0", "100"],
    ["-1", "0", "100"],
    ["100", "-1", "100"],
    ["100", "0", "-1"],
    ["10.50", "0", "100"],
    ["100", "0", "1e3"],
    ["100", "0", "NaN"],
    ["100", "0", "Infinity"],
    ["100", "0", "9223372036854775808"],
    ["", "0", "100"],
    ["100", "0", " 100"],
  ])("rejects invalid settlement %s/%s/%s",
    (totalMinor, allocatedMinor, tenderedMinor) => {
      expect(() => calculateCashSettlement({
        totalMinor,
        allocatedMinor,
        tenderedMinor,
      })).toThrow();
    },
  );

  it("preserves exact bigint precision", () => {
    const result = calculateCashSettlement({
      totalMinor: "9007199254740993",
      allocatedMinor: "0",
      tenderedMinor: "9007199254740995",
    });

    expect(result.amountMinor).toBe("9007199254740993");
    expect(result.changeMinor).toBe("2");
  });

  it("supports maximum database bigint amount", () => {
    const result = calculateCashSettlement({
      totalMinor: "9223372036854775807",
      allocatedMinor: "0",
      tenderedMinor: "9223372036854775807",
    });

    expect(result.changeMinor).toBe("0");
  });
});
