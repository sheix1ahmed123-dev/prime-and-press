const SCALE = 1000000n;
const MAX_MINOR = 9223372036854775807n;
const MAX_QUANTITY = 99999999999999999999n;

export function parseQuantity(value: string): bigint {
  if (!/^(0|[1-9]\d{0,13})(\.\d{1,6})?$/.test(value)) {
    throw new Error("Invalid exact quantity");
  }

  const [whole = "0", fraction = ""] = value.split(".");
  const result =
    BigInt(whole) * SCALE +
    BigInt(fraction.padEnd(6, "0"));

  if (result > MAX_QUANTITY) {
    throw new Error("Quantity overflow");
  }

  return result;
}

export function parseMinor(value: string): bigint {
  if (!/^(0|[1-9]\d{0,18})$/.test(value)) {
    throw new Error("Invalid monetary amount");
  }

  return boundedMinor(BigInt(value));
}

function boundedMinor(value: bigint): bigint {
  if (value < 0n || value > MAX_MINOR) {
    throw new Error("Monetary overflow");
  }
  return value;
}

export function formatQuantity(value: bigint): string {
  if (value < 0n || value > MAX_QUANTITY) {
    throw new Error("Quantity outside supported range");
  }

  return `${value / SCALE}.${(value % SCALE)
    .toString().padStart(6, "0")}`;
}

export type PurchaseLine = {
  quantity: string;
  unitPriceMinor: string;
  discountMinor: string;
  taxMinor: string;
};

export function calculatePurchaseOrder(
  lines: readonly PurchaseLine[],
) {
  if (lines.length < 1 || lines.length > 100) {
    throw new Error("Invalid purchase order line count");
  }

  let subtotal = 0n;
  let discounts = 0n;
  let taxes = 0n;

  const calculatedLines = lines.map((line) => {
    const quantity = parseQuantity(line.quantity);

    if (quantity === 0n) {
      throw new Error("Quantity must be positive");
    }

    const price = parseMinor(line.unitPriceMinor);
    const discount = parseMinor(line.discountMinor);
    const tax = parseMinor(line.taxMinor);

    const gross = boundedMinor(
      (quantity * price + SCALE / 2n) / SCALE,
    );

    if (discount > gross) {
      throw new Error("Discount exceeds gross");
    }

    const total = boundedMinor(gross - discount + tax);

    subtotal = boundedMinor(subtotal + gross);
    discounts = boundedMinor(discounts + discount);
    taxes = boundedMinor(taxes + tax);

    return {
      grossMinor: gross.toString(),
      totalMinor: total.toString(),
    };
  });

  return {
    subtotalMinor: subtotal.toString(),
    discountMinor: discounts.toString(),
    taxMinor: taxes.toString(),
    totalMinor: boundedMinor(
      subtotal - discounts + taxes,
    ).toString(),
    lines: calculatedLines,
  };
}

export function validateReceiving(input: {
  ordered: string;
  previouslyReceived: string;
  received: string;
  accepted: string;
  rejected: string;
}) {
  const ordered = parseQuantity(input.ordered);
  const previous = parseQuantity(input.previouslyReceived);
  const received = parseQuantity(input.received);
  const accepted = parseQuantity(input.accepted);
  const rejected = parseQuantity(input.rejected);

  if (
    ordered === 0n ||
    received === 0n ||
    accepted + rejected !== received ||
    previous + received > ordered
  ) {
    throw new Error("Invalid receiving quantities");
  }

  return {
    accepted: formatQuantity(accepted),
    rejected: formatQuantity(rejected),
    outstanding: formatQuantity(
      ordered - previous - received,
    ),
  };
}

export function validatePurchaseReturn(input: {
  accepted: string;
  previouslyReturned: string;
  requestedReturn: string;
}) {
  const accepted = parseQuantity(input.accepted);
  const previous = parseQuantity(input.previouslyReturned);
  const requested = parseQuantity(input.requestedReturn);

  if (requested === 0n || previous + requested > accepted) {
    throw new Error("Return exceeds eligible quantity");
  }

  return {
    remainingReturnable: formatQuantity(
      accepted - previous - requested,
    ),
  };
}

export function calculateInvoiceMatch(input: {
  orderedQuantity: string;
  acceptedQuantity: string;
  returnedQuantity: string;
  previouslyInvoicedQuantity: string;
  invoiceQuantity: string;
  expectedMinor: string;
  invoiceMinor: string;
}) {
  const ordered = parseQuantity(input.orderedQuantity);
  const accepted = parseQuantity(input.acceptedQuantity);
  const returned = parseQuantity(input.returnedQuantity);
  const previous = parseQuantity(
    input.previouslyInvoicedQuantity,
  );
  const invoice = parseQuantity(input.invoiceQuantity);

  if (
    ordered === 0n ||
    accepted > ordered ||
    returned > accepted ||
    previous > accepted - returned ||
    invoice === 0n
  ) {
    throw new Error("Invalid invoice evidence");
  }

  const available = accepted - returned - previous;
  const expected = parseMinor(input.expectedMinor);
  const actual = parseMinor(input.invoiceMinor);
  const difference = actual - expected;

  return {
    quantityMatched: invoice <= available,
    amountMatched: difference === 0n,
    differenceMinor: difference.toString(),
    eligibleQuantity: formatQuantity(available),
    matched: invoice <= available && difference === 0n,
    postingEnabled: false as const,
  };
}

export function calculateTransfer(input: {
  approved: string;
  dispatched: string;
  received: string;
  resolvedLoss: string;
}) {
  const approved = parseQuantity(input.approved);
  const dispatched = parseQuantity(input.dispatched);
  const received = parseQuantity(input.received);
  const loss = parseQuantity(input.resolvedLoss);

  if (
    approved === 0n ||
    dispatched > approved ||
    received + loss > dispatched
  ) {
    throw new Error("Transfer conservation violated");
  }

  return {
    awaitingDispatch: formatQuantity(approved - dispatched),
    inTransit: formatQuantity(dispatched - received - loss),
    received: formatQuantity(received),
    resolvedLoss: formatQuantity(loss),
    postingEnabled: false as const,
  };
}
