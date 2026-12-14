import { z } from "zod";

const MAX_MINOR = 9223372036854775807n;

export const orderRequestSchema = z.object({
  branchId: z.string().uuid(),
  orderId: z.string().uuid(),
  channel: z.enum(["POS", "WAITER"]),
  orderType: z.enum(["DINE_IN", "TAKEAWAY"]),
  sessionId: z.string().uuid().optional(),
  shiftId: z.string().uuid().optional(),
  items: z.array(z.object({
    itemId: z.string().uuid(),
    variantId: z.string().uuid(),
    quantity: z.number().int().min(1).max(1000),
    instructions: z.string().trim().max(500).optional(),
  }).strict()).min(1).max(100),
}).strict().superRefine((value, context) => {
  if (value.orderType === "DINE_IN" && !value.sessionId) {
    context.addIssue({
      code: "custom",
      path: ["sessionId"],
      message: "Dining session required",
    });
  }

  if (value.orderType === "TAKEAWAY" && value.sessionId) {
    context.addIssue({
      code: "custom",
      path: ["sessionId"],
      message: "Takeaway cannot use a dining session",
    });
  }

  if (value.channel === "POS" && !value.shiftId) {
    context.addIssue({
      code: "custom",
      path: ["shiftId"],
      message: "Open POS shift required",
    });
  }

  const ids = value.items.map(item => item.itemId);

  if (new Set(ids).size !== ids.length) {
    context.addIssue({
      code: "custom",
      path: ["items"],
      message: "Duplicate order line IDs",
    });
  }
});

export type OrderRequest = z.infer<typeof orderRequestSchema>;

export function parseMinor(value: string): bigint {
  if (!/^(0|[1-9]\d{0,18})$/.test(value)) {
    throw new Error("Invalid monetary amount");
  }

  const amount = BigInt(value);

  if (amount > MAX_MINOR) {
    throw new Error("Monetary overflow");
  }

  return amount;
}

export function checkedMoney(value: bigint): bigint {
  if (value < 0n || value > MAX_MINOR) {
    throw new Error("Monetary overflow");
  }

  return value;
}

export function calculateSubtotal(
  lines: readonly {
    unitPriceMinor: string;
    quantity: number;
  }[],
) {
  if (lines.length < 1 || lines.length > 100) {
    throw new Error("Invalid order size");
  }

  let subtotal = 0n;

  const items = lines.map(line => {
    if (!Number.isSafeInteger(line.quantity) ||
        line.quantity < 1 ||
        line.quantity > 1000) {
      throw new Error("Invalid quantity");
    }

    const price = parseMinor(line.unitPriceMinor);

    const amount = checkedMoney(
      price * BigInt(line.quantity),
    );

    subtotal = checkedMoney(subtotal + amount);

    return {
      unitPriceMinor: price.toString(),
      quantity: line.quantity,
      subtotalMinor: amount.toString(),
    };
  });

  return {
    items,
    subtotalMinor: subtotal.toString(),
    settlementEnabled: false as const,
    taxCalculated: false as const,
  };
}