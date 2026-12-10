import {
  describe,
  expect,
  it,
  vi,
} from "vitest";

import request from "supertest";

vi.mock("../src/config/database.js", () => ({
  checkDatabase: vi.fn().mockResolvedValue(false),
}));

vi.mock("../src/config/redis.js", () => ({
  checkRedis: vi.fn().mockResolvedValue(true),
}));

import { createApp } from "../src/app.js";

describe("Dependency failure handling", () => {
  it("returns HTTP 503 when PostgreSQL is unavailable", async () => {
    const response = await request(createApp())
      .get("/api/v1/ready");

    expect(response.status).toBe(503);
    expect(response.body.success).toBe(false);

    expect(response.body.data.status)
      .toBe("not_ready");

    expect(response.body.data.dependencies.postgresql)
      .toBe("down");

    expect(response.body.data.dependencies.redis)
      .toBe("up");
  });
});
