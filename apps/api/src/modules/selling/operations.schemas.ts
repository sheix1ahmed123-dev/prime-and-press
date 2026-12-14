import { z } from "zod";

const uuid = z.string().uuid();

export const operationSchema = z.discriminatedUnion("operation", [
  z.object({
    operation: z.literal("open-table"),
    branchId: uuid,
    tableId: uuid,
    sessionId: uuid,
    guestCount: z.number().int().min(1).max(1000),
  }).strict(),

  z.object({
    operation: z.literal("transfer-table"),
    branchId: uuid,
    sessionId: uuid,
    sourceTableId: uuid,
    destinationTableId: uuid,
    transferId: uuid,
    version: z.number().int().min(1).max(2147483646),
    reason: z.string().trim().min(3).max(250),
  }).strict().refine(
    value => value.sourceTableId !== value.destinationTableId,
    "Destination must differ from source"
  ),

  z.object({
    operation: z.literal("open-shift"),
    branchId: uuid,
    terminalId: uuid,
    shiftId: uuid,
  }).strict(),
]);

export type SellingOperation =
  z.infer<typeof operationSchema>;

export const operationListSchema = z.object({
  branchId: uuid,
  resource: z.enum(["sessions", "shifts"]),
  limit: z.coerce.number().int().min(1).max(100).default(50),
  page: z.coerce.number().int().min(1).max(10000).default(1),
}).strict();