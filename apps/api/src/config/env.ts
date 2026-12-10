import dotenv from "dotenv";
import { z } from "zod";

dotenv.config({ quiet: true });

const envSchema = z.object({
  NODE_ENV: z
    .enum(["development", "test", "production"])
    .default("development"),

  APP_NAME: z.string().min(1).default("Prime & Press"),

  HOST: z.string().min(1).default("127.0.0.1"),

  PORT: z.coerce.number().int().min(1).max(65535)
    .default(4000),

  LOG_LEVEL: z
    .enum(["fatal", "error", "warn", "info", "debug", "trace", "silent"])
    .default("info"),

  CORS_ORIGINS: z.string().min(1).transform((value) =>
    value.split(",").map((origin) => origin.trim()).filter(Boolean)
  ),

  DB_HOST: z.string().min(1),
  DB_PORT: z.coerce.number().int().min(1).max(65535),
  DB_NAME: z.string().min(1),
  DB_USER: z.string().min(1),
  DB_PASSWORD: z.string().min(1),
  DB_POOL_MAX: z.coerce.number().int().min(1).max(20).default(5),

  REDIS_HOST: z.string().min(1),
  REDIS_PORT: z.coerce.number().int().min(1).max(65535),
  REDIS_PASSWORD: z.string().optional().default(""),
  REDIS_KEY_PREFIX: z.string().min(1),

  APP_TIMEZONE: z.literal("UTC").default("UTC"),
});

const parsed = envSchema.safeParse(process.env);

if (!parsed.success) {
  const fields = [
    ...new Set(
      parsed.error.issues.map((issue) => issue.path.join("."))
    ),
  ];

  throw new Error(
    `Invalid environment configuration: ${fields.join(", ")}`
  );
}

export const env = parsed.data;
