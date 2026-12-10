import { describe, expect, it } from "vitest";
import request from "supertest";

import { createApp } from "../src/app.js";

const app = createApp();

describe("API foundation", () => {
  it("returns HTTP 200 from the health endpoint", async () => {
    const response = await request(app)
      .get("/api/v1/health");

    expect(response.status).toBe(200);
    expect(response.body.success).toBe(true);
    expect(response.body.data.status).toBe("ok");
  });

  it("returns the correct service identity", async () => {
    const response = await request(app)
      .get("/api/v1/health");

    expect(response.body.data.service)
      .toBe("prime-and-press-api");

    expect(response.body.data.version)
      .toBe("0.1.0");
  });

  it("returns a valid UTC timestamp", async () => {
    const response = await request(app)
      .get("/api/v1/health");

    const timestamp = response.body.data.timestamp;

    expect(typeof timestamp).toBe("string");
    expect(timestamp.endsWith("Z")).toBe(true);
    expect(Number.isNaN(Date.parse(timestamp))).toBe(false);
  });

  it("returns a matching request ID in headers and body", async () => {
    const response = await request(app)
      .get("/api/v1/health");

    expect(response.headers["x-request-id"]).toBeTruthy();

    expect(response.headers["x-request-id"])
      .toBe(response.body.requestId);
  });

  it("generates unique request IDs", async () => {
    const first = await request(app)
      .get("/api/v1/health");

    const second = await request(app)
      .get("/api/v1/health");

    expect(first.body.requestId)
      .not.toBe(second.body.requestId);
  });

  it("includes required security headers", async () => {
    const response = await request(app)
      .get("/api/v1/health");

    expect(response.headers["x-content-type-options"])
      .toBe("nosniff");

    expect(response.headers["x-frame-options"])
      .toBeTruthy();

    expect(response.headers["content-security-policy"])
      .toBeTruthy();
  });

  it("does not expose the framework header", async () => {
    const response = await request(app)
      .get("/api/v1/health");

    expect(response.headers["x-powered-by"])
      .toBeUndefined();
  });

  it("returns a structured 404 response", async () => {
    const response = await request(app)
      .get("/api/v1/non-existent-route");

    expect(response.status).toBe(404);
    expect(response.body.success).toBe(false);
    expect(response.body.error.code).toBe("NOT_FOUND");
  });

  it("rejects malformed JSON", async () => {
    const response = await request(app)
      .post("/api/v1/test")
      .set("Content-Type", "application/json")
      .send('{"invalid":');

    expect(response.status).toBe(400);
    expect(response.body.error.code).toBe("INVALID_JSON");
  });

  it("rejects oversized request payloads", async () => {
    const response = await request(app)
      .post("/api/v1/test")
      .send({
        data: "x".repeat(1024 * 1024 + 100),
      });

    expect(response.status).toBe(413);

    expect(response.body.error.code)
      .toBe("PAYLOAD_TOO_LARGE");
  });

  it("allows the configured frontend origin", async () => {
    const response = await request(app)
      .get("/api/v1/health")
      .set("Origin", "http://localhost:5174");

    expect(response.headers["access-control-allow-origin"])
      .toBe("http://localhost:5174");
  });

  it("does not grant CORS access to unapproved origins", async () => {
    const response = await request(app)
      .get("/api/v1/health")
      .set("Origin", "https://unapproved.example");

    expect(response.headers["access-control-allow-origin"])
      .toBeUndefined();
  });
});
