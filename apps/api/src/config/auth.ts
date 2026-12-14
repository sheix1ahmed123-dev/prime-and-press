import "dotenv/config";
import { Pool } from "pg";
import { z } from "zod";

import {
  decodeSigningKey
} from "../modules/auth/tokens.js";

const schema = z.object({
  DB_HOST: z.string().min(1),
  DB_PORT: z.coerce.number().int().min(1).max(65535),
  DB_NAME: z.string().min(1),
  AUTH_DB_USER: z.literal("prime_press_auth"),
  AUTH_DB_PASSWORD: z.string().min(1),
  AUTH_DB_POOL_MAX: z.coerce.number().int().min(1).max(1),
  AUTH_JWT_KEY: z.string().regex(/^[a-fA-F0-9]{64}$/),
  AUTH_IDENTIFIER_KEY: z.string().regex(/^[a-fA-F0-9]{64}$/),
  AUTH_MFA_ENCRYPTION_KEY: z.string().regex(/^[a-fA-F0-9]{64}$/)
});

export function createAuthResources() {
  const parsed = schema.safeParse(process.env);

  if (!parsed.success) {
    throw new Error("Invalid authentication configuration");
  }

  const config = parsed.data;

  const keys = [
    config.AUTH_JWT_KEY,
    config.AUTH_IDENTIFIER_KEY,
    config.AUTH_MFA_ENCRYPTION_KEY
  ].map((key) => key.toLowerCase());

  if (new Set(keys).size !== keys.length) {
    throw new Error("Authentication keys must be independent");
  }

  const pool = new Pool({
    host: config.DB_HOST,
    port: config.DB_PORT,
    database: config.DB_NAME,
    user: config.AUTH_DB_USER,
    password: config.AUTH_DB_PASSWORD,
    max: config.AUTH_DB_POOL_MAX,
    connectionTimeoutMillis: 3000,
    idleTimeoutMillis: 30000,
    statement_timeout: 5000,
    query_timeout: 5000,
    application_name: "prime-and-press-auth",
    options: "-c timezone=UTC"
  });

  pool.on("error", () => {
    console.error("Authentication database connection failed");
  });

  return {
    pool,
    signingKey: decodeSigningKey(config.AUTH_JWT_KEY),
    identifierKey: decodeSigningKey(config.AUTH_IDENTIFIER_KEY),
    mfaEncryptionKey: decodeSigningKey(
      config.AUTH_MFA_ENCRYPTION_KEY
    ),
    close: () => pool.end()
  };
}
