import {
  randomBytes,
  createHash,
  createHmac
} from "node:crypto";

import { SignJWT, jwtVerify } from "jose";
import { z } from "zod";

const claimsSchema = z.object({
  sub: z.string().uuid(),
  sid: z.string().uuid(),
  cid: z.string().uuid(),
  av: z.number().int().positive(),
  domain: z.literal("STAFF")
});

export interface StaffClaims {
  sub: string;
  sid: string;
  cid: string;
  av: number;
  domain: "STAFF";
}

export function decodeSigningKey(value: string): Uint8Array {
  if (!/^[a-fA-F0-9]{64}$/.test(value)) {
    throw new Error("Invalid authentication signing key");
  }

  return Buffer.from(value, "hex");
}

export async function issueAccessToken(
  claims: StaffClaims,
  key: Uint8Array
) {
  const validated = claimsSchema.parse(claims);

  return new SignJWT(validated)
    .setProtectedHeader({
      alg: "HS256",
      typ: "at+jwt"
    })
    .setIssuer("prime-and-press")
    .setAudience("prime-and-press-staff")
    .setIssuedAt()
    .setExpirationTime("15m")
    .sign(key);
}

export async function verifyAccessToken(
  token: string,
  key: Uint8Array
): Promise<StaffClaims> {
  if (token.length > 4096) {
    throw new Error("Invalid access token");
  }

  const { payload } = await jwtVerify(token, key, {
    algorithms: ["HS256"],
    issuer: "prime-and-press",
    audience: "prime-and-press-staff",
    typ: "at+jwt",
    requiredClaims: ["exp", "iat", "sub"],
    maxTokenAge: "15m"
  });

  return claimsSchema.parse(payload);
}

export function createRefreshToken() {
  return randomBytes(32).toString("base64url");
}

export function digestRefreshToken(token: string) {
  if (!/^[A-Za-z0-9_-]{43}$/.test(token)) {
    throw new Error("Invalid refresh token");
  }

  return createHash("sha256").update(token).digest();
}

export function protectIdentifier(
  value: string,
  key: Uint8Array
) {
  return createHmac("sha256", key)
    .update(value)
    .digest();
}
