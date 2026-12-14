import { z } from "zod";

export const dispatchSchema = z.object({
  branchId: z.string().uuid(),
  orderId: z.string().uuid(),
  dispatchId: z.string().uuid(),
  version: z.number().int().min(1).max(2147483646),
}).strict();

export const kitchenProgressSchema = z.object({
  branchId: z.string().uuid(),
  ticketId: z.string().uuid(),
  version: z.number().int().min(1).max(2147483646),
  status: z.enum(["PREPARING", "READY", "SERVED"]),
}).strict();

export function validKitchenTransition(
  previous: string,
  next: string,
) {
  return (
    (previous === "QUEUED" && next === "PREPARING") ||
    (previous === "PREPARING" && next === "READY") ||
    (previous === "READY" && next === "SERVED")
  );
}