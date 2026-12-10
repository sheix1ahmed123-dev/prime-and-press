import { Pool } from "pg";
import { env } from "./env.js";
import { logger } from "./logger.js";

export const database = new Pool({
  host: env.DB_HOST,
  port: env.DB_PORT,
  database: env.DB_NAME,
  user: env.DB_USER,
  password: env.DB_PASSWORD,

  max: env.DB_POOL_MAX,
  idleTimeoutMillis: 30000,
  connectionTimeoutMillis: 3000,
  statement_timeout: 5000,
  query_timeout: 5000,

  application_name: "prime-and-press-api",
  options: "-c timezone=UTC",
});

database.on("error", () => {
  logger.error("Unexpected PostgreSQL pool error");
});

export async function checkDatabase(): Promise<boolean> {
  try {
    const result = await database.query(
      "SELECT 1 AS health"
    );

    return result.rows[0]?.health === 1;
  } catch {
    logger.warn("PostgreSQL health check failed");
    return false;
  }
}

export async function closeDatabase(): Promise<void> {
  await database.end();
}
