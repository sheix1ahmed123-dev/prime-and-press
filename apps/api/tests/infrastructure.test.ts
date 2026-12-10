import {
  afterAll,
  describe,
  expect,
  it,
} from "vitest";

import request from "supertest";

import { createApp } from "../src/app.js";

import {
  database,
  checkDatabase,
  closeDatabase,
} from "../src/config/database.js";

import {
  checkRedis,
  closeRedis,
} from "../src/config/redis.js";

const app = createApp();

describe("Native infrastructure integration", () => {
  it("connects to PostgreSQL with UTC session timezone", async () => {
    expect(await checkDatabase()).toBe(true);

    const result = await database.query(
      "SHOW timezone"
    );

    expect(result.rows[0]?.TimeZone).toBe("UTC");
  }, 15000);

  it("connects to Redis successfully", async () => {
    expect(await checkRedis()).toBe(true);
  }, 15000);

  it("returns ready when both dependencies are available", async () => {
    const response = await request(app)
      .get("/api/v1/ready");

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(response.body.data.status).toBe("ready");

    expect(response.body.data.dependencies.postgresql)
      .toBe("up");

    expect(response.body.data.dependencies.redis)
      .toBe("up");
  }, 15000);
});

afterAll(async () => {
  closeRedis();
  await closeDatabase();
});
