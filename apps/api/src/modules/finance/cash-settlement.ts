import { parseFinancialMinor } from "./financial-calculations.js";

export interface CashSettlementInput {
  totalMinor: string;
  allocatedMinor: string;
  tenderedMinor: string;
}

export function calculateCashSettlement(
  input: CashSettlementInput,
) {
  const total = parseFinancialMinor(input.totalMinor);
  const allocated = parseFinancialMinor(input.allocatedMinor);
  const tendered = parseFinancialMinor(input.tenderedMinor);

  if (total === 0n) {
    throw new Error("Bill total must be positive");
  }

  if (allocated > total) {
    throw new Error("Existing allocation exceeds bill total");
  }

  const outstanding = total - allocated;

  if (outstanding === 0n) {
    throw new Error("Bill is already settled");
  }

  if (tendered < outstanding) {
    throw new Error("Insufficient cash tendered");
  }

  return {
    amountMinor: outstanding.toString(),
    tenderedMinor: tendered.toString(),
    changeMinor: (tendered - outstanding).toString(),
    allocatedMinor: total.toString(),
    outstandingMinor: "0",
    paymentStatus: "PAID" as const,
  };
}
