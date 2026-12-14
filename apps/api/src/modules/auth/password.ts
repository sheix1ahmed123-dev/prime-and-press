import argon2 from "argon2";
import { z } from "zod";

export const passwordSchema = z.string()
  .min(15)
  .max(128)
  .refine((value) => Buffer.byteLength(value, "utf8") <= 512);

export const loginSchema = z.object({
  email: z.string().trim().max(254).email()
    .transform((value) => value.toLowerCase()),
  password: z.string().min(1).max(128)
}).strict();

const options = {
  type: argon2.argon2id,
  memoryCost: 19456,
  timeCost: 2,
  parallelism: 1,
  hashLength: 32
} as const;

export async function hashPassword(password: string) {
  return argon2.hash(passwordSchema.parse(password), options);
}

export async function verifyPassword(
  hash: string,
  password: string
): Promise<boolean> {
  if (
    !hash.startsWith("$argon2id$") ||
    password.length > 128
  ) {
    return false;
  }

  try {
    return await argon2.verify(hash, password);
  } catch {
    return false;
  }
}
