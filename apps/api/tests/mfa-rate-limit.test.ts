import { describe, expect, it } from "vitest";
import { randomBytes } from "node:crypto";

import {
  generateMfaSecret,
  encryptMfaSecret,
  decryptMfaSecret,
  totpAtStep,
  matchTotp
} from "../src/modules/auth/mfa.js";

import {
  LoginRateLimiter
} from "../src/modules/auth/rate-limiter.js";

describe("MFA security", () => {
  it("generates independent secrets", () => {
    expect(generateMfaSecret()).toHaveLength(20);
    expect(generateMfaSecret())
      .not.toEqual(generateMfaSecret());
  });

  it("matches the RFC 6238 SHA1 test vector", () => {
    const secret = Buffer.from(
      "12345678901234567890"
    );

    expect(totpAtStep(secret, 1n))
      .toBe("287082");
  });

  it("accepts a current valid code", () => {
    const secret = generateMfaSecret();

    expect(matchTotp(
      secret,
      totpAtStep(secret, 100n),
      null,
      3000000
    )).toBe(100n);
  });

  it("rejects replayed codes", () => {
    const secret = generateMfaSecret();

    expect(matchTotp(
      secret,
      totpAtStep(secret, 100n),
      101n,
      3000000
    )).toBeNull();
  });

  it("rejects malformed codes", () => {
    expect(matchTotp(
      generateMfaSecret(),
      "invalid",
      null
    )).toBeNull();
  });

  it("encrypts and decrypts MFA secrets", () => {
    const secret = generateMfaSecret();
    const key = randomBytes(32);

    const value = encryptMfaSecret(
      secret, key, "test-context"
    );

    expect(value.nonce).toHaveLength(12);
    expect(value.tag).toHaveLength(16);

    expect(decryptMfaSecret(
      value.encrypted,
      value.nonce,
      value.tag,
      key,
      "test-context"
    )).toEqual(secret);
  });

  it("rejects incorrect encryption keys", () => {
    const value = encryptMfaSecret(
      generateMfaSecret(),
      randomBytes(32),
      "test-context"
    );

    expect(() => decryptMfaSecret(
      value.encrypted,
      value.nonce,
      value.tag,
      randomBytes(32),
      "test-context"
    )).toThrow();
  });

  it("rejects cross-context secret substitution", () => {
    const key = randomBytes(32);

    const value = encryptMfaSecret(
      generateMfaSecret(),
      key,
      "user-a"
    );

    expect(() => decryptMfaSecret(
      value.encrypted,
      value.nonce,
      value.tag,
      key,
      "user-b"
    )).toThrow();
  });
});

describe("Login rate limiter", () => {
  it("accepts allowed Redis result", async () => {
    const limiter = new LoginRateLimiter({
      eval: async () => 1
    }, randomBytes(32));

    expect(await limiter.allow(
      "test@example.com", "127.0.0.1"
    )).toBe(true);
  });

  it("rejects throttled Redis result", async () => {
    const limiter = new LoginRateLimiter({
      eval: async () => 0
    }, randomBytes(32));

    expect(await limiter.allow(
      "test@example.com", "127.0.0.1"
    )).toBe(false);
  });

  it("fails closed when Redis is unavailable", async () => {
    const limiter = new LoginRateLimiter({
      eval: async () => {
        throw new Error("Unavailable");
      }
    }, randomBytes(32));

    expect(await limiter.allow(
      "test@example.com", "127.0.0.1"
    )).toBe(false);
  });

  it("does not send raw identifiers to Redis", async () => {
    const limiter = new LoginRateLimiter({
      eval: async (...args) => {
        expect(JSON.stringify(args))
          .not.toContain("test@example.com");

        expect(JSON.stringify(args))
          .not.toContain("127.0.0.1");

        return 1;
      }
    }, randomBytes(32));

    expect(await limiter.allow(
      "test@example.com", "127.0.0.1"
    )).toBe(true);
  });
});
