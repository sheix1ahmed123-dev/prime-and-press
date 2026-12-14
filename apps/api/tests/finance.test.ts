import { describe, expect, it } from "vitest";
import {
  parseFinancialMinor,
  calculateJournalBalance,
  calculateOutstanding,
  buildReversalLines,
} from "../src/modules/finance/financial-calculations.js";

import {
  financeResourceSchema,
  financeQuerySchema,
  validateFinanceRange,
} from "../src/modules/finance/finance.service.js";

const balanced = [
  {accountId:"cash",debitMinor:"250000",creditMinor:"0"},
  {accountId:"sales",debitMinor:"0",creditMinor:"250000"},
];

describe("Phase 5 financial calculations", () => {
  it("calculates exact balanced journals", () => {
    expect(calculateJournalBalance(balanced)).toEqual({
      debitMinor:"250000",
      creditMinor:"250000",
      differenceMinor:"0",
      balanced:true,
      postingEnabled:false,
    });
  });

  it("detects unbalanced journals", () => {
    const result = calculateJournalBalance([
      balanced[0]!,
      {...balanced[1]!,creditMinor:"249999"},
    ]);
    expect(result.balanced).toBe(false);
    expect(result.differenceMinor).toBe("1");
  });

  it("rejects single-line journals", () => {
    expect(() => calculateJournalBalance([balanced[0]!])).toThrow();
  });

  it("rejects debit and credit on the same line", () => {
    expect(() => calculateJournalBalance([
      {accountId:"cash",debitMinor:"10",creditMinor:"10"},
      balanced[1]!,
    ])).toThrow();
  });

  it("rejects zero-value lines", () => {
    expect(() => calculateJournalBalance([
      {accountId:"cash",debitMinor:"0",creditMinor:"0"},
      balanced[1]!,
    ])).toThrow();
  });

  it.each(["-1","1.25","1e3","01","NaN","9223372036854775808"])(
    "rejects invalid amount %s",
    (value) => {
      expect(() => parseFinancialMinor(value)).toThrow();
    }
  );

  it("preserves maximum BIGINT exactly", () => {
    expect(parseFinancialMinor("9223372036854775807"))
      .toBe(9223372036854775807n);
  });

  it("preserves totals beyond JS safe integer range", () => {
    const result = calculateJournalBalance([
      {accountId:"a",debitMinor:"9007199254740993",creditMinor:"0"},
      {accountId:"b",debitMinor:"0",creditMinor:"9007199254740993"},
    ]);
    expect(result.debitMinor).toBe("9007199254740993");
    expect(result.balanced).toBe(true);
  });

  it("calculates outstanding balance", () => {
    expect(calculateOutstanding("10000",["3000","2000"]))
      .toBe("5000");
  });

  it("allows exact settlement", () => {
    expect(calculateOutstanding("10000",["10000"])).toBe("0");
  });

  it("rejects over-allocation", () => {
    expect(() => calculateOutstanding("10000",["10001"])).toThrow();
  });

  it("rejects zero allocations", () => {
    expect(() => calculateOutstanding("10000",["0"])).toThrow();
  });

  it("constructs balanced reversal lines", () => {
    const reversal = buildReversalLines(balanced);
    expect(reversal[0]?.creditMinor).toBe("250000");
    expect(reversal[1]?.debitMinor).toBe("250000");
    expect(calculateJournalBalance(reversal).balanced).toBe(true);
  });

  it("rejects reversal of unbalanced entries", () => {
    expect(() => buildReversalLines([
      balanced[0]!,
      {...balanced[1]!,creditMinor:"1"},
    ])).toThrow();
  });
});

describe("Finance query contracts", () => {
  it("supports thirteen read resources", () => {
    expect(financeResourceSchema.options).toHaveLength(13);
  });

  it("rejects unknown resources", () => {
    expect(financeResourceSchema.safeParse("arbitrary-sql").success)
      .toBe(false);
  });

  it("defaults to bounded pagination", () => {
    expect(financeQuerySchema.parse({})).toEqual({
      page:1,limit:25,
    });
  });

  it("rejects oversized pages", () => {
    expect(financeQuerySchema.safeParse({limit:101}).success)
      .toBe(false);
  });

  it("rejects unknown query fields", () => {
    expect(financeQuerySchema.safeParse({sql:"SELECT 1"}).success)
      .toBe(false);
  });

  it("rejects invalid branch identifiers", () => {
    expect(financeQuerySchema.safeParse({branchId:"invalid"}).success)
      .toBe(false);
  });

  it("rejects invalid calendar dates", () => {
    expect(financeQuerySchema.safeParse({from:"2026-02-30"}).success)
      .toBe(false);
  });

  it("accepts bounded date ranges", () => {
    expect(() => validateFinanceRange("2026-12-01","2026-12-31"))
      .not.toThrow();
  });

  it("rejects reversed dates", () => {
    expect(() => validateFinanceRange("2026-12-31","2026-12-01"))
      .toThrow();
  });

  it("rejects excessive date ranges", () => {
    expect(() => validateFinanceRange("2024-01-01","2026-12-31"))
      .toThrow();
  });
});
