import "dotenv/config";
import { Pool } from "pg";
import { readFileSync } from "node:fs";

const auth = new Pool({
  host: process.env.DB_HOST,
  port: Number(process.env.DB_PORT),
  database: process.env.DB_NAME,
  user: process.env.AUTH_DB_USER,
  password: process.env.AUTH_DB_PASSWORD,
  max: 1,
  connectionTimeoutMillis: 3000,
  statement_timeout: 5000
});

const runtime = new Pool({
  host: process.env.DB_HOST,
  port: Number(process.env.DB_PORT),
  database: process.env.DB_NAME,
  user: process.env.DB_USER,
  password: process.env.DB_PASSWORD,
  max: 1,
  connectionTimeoutMillis: 3000,
  statement_timeout: 5000
});

let passed = 0;
let failed = 0;

async function check(pool, file) {
  const source = readFileSync(file, "utf8");

  const queries = [...source.matchAll(
    /`(\s*(?:SELECT|INSERT|UPDATE|DELETE)\b[^`]+)`/gi
  )];

  if (queries.length === 0) {
    console.log(`FAIL ${file}: No queries found`);
    failed++;
    return;
  }

  for (let i = 0; i < queries.length; i++) {
    const sql = queries[i][1].trim();

    const label = `${file.split("/").pop()} #${i + 1}`;

    try {
      const parameters = [
        ...sql.matchAll(/\$(\d+)/g)
      ].map(match => Number(match[1]));

      const count = Math.max(0, ...parameters);

      await pool.query(
        "EXPLAIN (COSTS FALSE) " + sql,
        Array(count).fill(null)
      );

      console.log(`PASS ${label}`);
      passed++;
    } catch (error) {
      console.log(
        `FAIL ${label}: ${error.code ?? "ERROR"} ${error.message}`
      );

      failed++;
    }
  }
}

try {
  const authIdentity = await auth.query(
    "SELECT current_user, current_database()"
  );

  const runtimeIdentity = await runtime.query(
    "SELECT current_user, current_database()"
  );

  if (
    authIdentity.rows[0].current_user !== "prime_press_auth" ||
    runtimeIdentity.rows[0].current_user !== "prime_press_runtime" ||
    authIdentity.rows[0].current_database !== "prime_and_press" ||
    runtimeIdentity.rows[0].current_database !== "prime_and_press"
  ) {
    throw new Error("Unexpected database or role");
  }

  console.log("Authentication database connection: PASS");
  console.log("Runtime database connection: PASS");

  await check(auth,
    "src/modules/auth/authentication.service.ts");

  await check(auth,
    "src/modules/auth/session-lifecycle.service.ts");

  await check(auth,
    "src/modules/auth/mfa.ts");

  await check(runtime,
    "src/modules/auth/session.ts");

  await check(runtime,
    "src/modules/access/authorization.ts");

  await check(runtime,
    "src/modules/organization/organization.service.ts");

  console.log("\n--- DATABASE COMPATIBILITY RESULT ---");
  console.log(`Queries passed: ${passed}`);
  console.log(`Queries failed: ${failed}`);
  console.log("Business data mutations: NONE");

  if (failed > 0) process.exitCode = 1;
} catch (error) {
  console.log(
    `Connection or configuration failure: ${error.code ?? "ERROR"}`
  );

  process.exitCode = 1;
} finally {
  await Promise.all([
    auth.end(),
    runtime.end()
  ]);
}
