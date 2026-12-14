const MAX_BIGINT = 9223372036854775807n;

export function parseFinancialMinor(value: string): bigint {
  if (!/^(0|[1-9][0-9]{0,18})$/.test(value)) {
    throw new Error("Invalid monetary amount");
  }

  const amount = BigInt(value);

  if (amount > MAX_BIGINT) {
    throw new Error("Monetary amount exceeds storage range");
  }

  return amount;
}

export interface JournalAmount {
  accountId: string;
  debitMinor: string;
  creditMinor: string;
}

export function calculateJournalBalance(
  lines: readonly JournalAmount[],
) {
  if (lines.length < 2 || lines.length > 1000) {
    throw new Error("Invalid journal line count");
  }

  let debit = 0n;
  let credit = 0n;

  for (const line of lines) {
    if (!line.accountId.trim()) {
      throw new Error("Account is required");
    }

    const d = parseFinancialMinor(line.debitMinor);
    const c = parseFinancialMinor(line.creditMinor);

    if ((d > 0n) === (c > 0n)) {
      throw new Error("A line must have either debit or credit");
    }

    debit += d;
    credit += c;
  }

  return {
    debitMinor: debit.toString(),
    creditMinor: credit.toString(),
    differenceMinor: (debit - credit).toString(),
    balanced: debit === credit && debit > 0n,
    postingEnabled: false,
  };
}

export function calculateOutstanding(
  originalMinor: string,
  allocations: readonly string[],
): string {
  const original = parseFinancialMinor(originalMinor);

  if (original === 0n) {
    throw new Error("Original amount must be positive");
  }

  if (allocations.length > 10000) {
    throw new Error("Too many allocations");
  }

  let allocated = 0n;

  for (const amount of allocations) {
    const parsed = parseFinancialMinor(amount);

    if (parsed === 0n) {
      throw new Error("Allocation must be positive");
    }

    allocated += parsed;
  }

  if (allocated > original) {
    throw new Error("Allocation exceeds original amount");
  }

  return (original - allocated).toString();
}

export function buildReversalLines(
  lines: readonly JournalAmount[],
): JournalAmount[] {
  const balance = calculateJournalBalance(lines);

  if (!balance.balanced) {
    throw new Error("Cannot reverse an unbalanced journal");
  }

  return lines.map((line) => ({
    accountId: line.accountId,
    debitMinor: line.creditMinor,
    creditMinor: line.debitMinor,
  }));
}
