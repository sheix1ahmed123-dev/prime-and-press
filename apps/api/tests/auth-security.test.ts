import { describe, expect, it } from "vitest";
import { randomBytes } from "node:crypto";

import {
  hashPassword,
  verifyPassword,
  passwordSchema,
  loginSchema
} from "../src/modules/auth/password.js";

import {
  createRefreshToken,
  digestRefreshToken,
  issueAccessToken,
  verifyAccessToken,
  decodeSigningKey
} from "../src/modules/auth/tokens.js";

const claims = {
  sub: "11111111-1111-4111-8111-111111111111",
  sid: "22222222-2222-4222-8222-222222222222",
  cid: "33333333-3333-4333-8333-333333333333",
  av: 1,
  domain: "STAFF" as const
};

describe("Authentication security utilities", () => {
  it("rejects short passwords", () => {
    expect(passwordSchema.safeParse("short").success).toBe(false);
  });

  it("rejects oversized passwords", () => {
    expect(passwordSchema.safeParse("x".repeat(129)).success)
      .toBe(false);
  });

  it("normalizes login email", () => {
    expect(loginSchema.parse({
      email: " Admin@Example.com ",
      password: "example"
    }).email).toBe("admin@example.com");
  });

  it("rejects injected login fields", () => {
    expect(loginSchema.safeParse({
      email: "admin@example.com",
      password: "example",
      role: "SUPER_ADMIN"
    }).success).toBe(false);
  });

  it("hashes and verifies passwords using Argon2id", async () => {
    const password = "Synthetic-test-password-2026!";
    const hash = await hashPassword(password);

    expect(hash.startsWith("$argon2id$")).toBe(true);
    expect(await verifyPassword(hash, password)).toBe(true);
    expect(await verifyPassword(hash, "incorrect")).toBe(false);
  });

  it("rejects invalid password hashes", async () => {
    expect(await verifyPassword("plaintext", "plaintext"))
      .toBe(false);
  });

  it("generates unique refresh tokens", () => {
    expect(createRefreshToken()).not.toBe(createRefreshToken());
  });

  it("produces 32-byte refresh digests", () => {
    const token = createRefreshToken();

    expect(digestRefreshToken(token)).toHaveLength(32);
    expect(digestRefreshToken(token))
      .toEqual(digestRefreshToken(token));
  });

  it("rejects malformed refresh tokens", () => {
    expect(() => digestRefreshToken("invalid")).toThrow();
  });

  it("issues and verifies staff access tokens", async () => {
    const key = randomBytes(32);
    const token = await issueAccessToken(claims, key);

    expect(await verifyAccessToken(token, key))
      .toEqual(claims);
  });

  it("rejects incorrect signing keys", async () => {
    const token = await issueAccessToken(
      claims,
      randomBytes(32)
    );

    await expect(
      verifyAccessToken(token, randomBytes(32))
    ).rejects.toThrow();
  });

  it("rejects malformed access tokens", async () => {
    await expect(
      verifyAccessToken("invalid", randomBytes(32))
    ).rejects.toThrow();
  });

  it("rejects weak signing key configuration", () => {
    expect(() => decodeSigningKey("short")).toThrow();
  });
});
