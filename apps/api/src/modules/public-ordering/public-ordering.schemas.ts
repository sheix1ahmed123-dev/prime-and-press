import { z } from "zod";

export const publicOrderSchema = z.object({
  branchId: z.string().uuid(),

  orderType: z
    .enum(["TAKEAWAY", "DINE_IN"])
    .default("TAKEAWAY"),

  qrToken: z
    .string()
    .trim()
    .min(32)
    .max(256)
    .regex(/^[A-Za-z0-9_-]+$/)
    .optional(),

  customer: z.object({
    name: z.string().trim().min(1).max(120),
    phone: z.string().trim().min(5).max(40),
  }),

  notes: z.string().trim().max(500).optional(),

  items: z.array(
    z.object({
      variantId: z.string().uuid(),
      quantity: z.number().int().min(1).max(100),
      instructions: z.string().trim().max(500).optional(),
    }),
  )
    .min(1)
    .max(100)
    .superRefine((items, context) => {
      const ids = new Set<string>();

      for (const item of items) {
        if (ids.has(item.variantId)) {
          context.addIssue({
            code: "custom",
            message: "Duplicate variants are not allowed",
          });
          return;
        }

        ids.add(item.variantId);
      }
    }),
}).superRefine((input, context) => {
  if (
    input.orderType === "DINE_IN" &&
    !input.qrToken
  ) {
    context.addIssue({
      code: "custom",
      path: ["qrToken"],
      message: "Valid table QR token required for dine-in",
    });
  }

  if (
    input.orderType === "TAKEAWAY" &&
    input.qrToken
  ) {
    context.addIssue({
      code: "custom",
      path: ["qrToken"],
      message: "QR token is only valid for dine-in",
    });
  }
});

export type PublicOrderInput =
  z.infer<typeof publicOrderSchema>;