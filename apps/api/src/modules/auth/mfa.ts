import {
  randomBytes,
  createCipheriv,
  createDecipheriv,
  createHmac,
  timingSafeEqual
} from "node:crypto";

import type { PoolClient } from "pg";

export function generateMfaSecret(): Buffer {
  return randomBytes(20);
}

export function encryptMfaSecret(
  secret: Buffer,
  key: Uint8Array,
  context: string
) {
  const nonce = randomBytes(12);

  const cipher = createCipheriv(
    "aes-256-gcm", key, nonce
  );

  cipher.setAAD(Buffer.from(context));

  const encrypted = Buffer.concat([
    cipher.update(secret),
    cipher.final()
  ]);

  return {
    encrypted,
    nonce,
    tag: cipher.getAuthTag(),
    keyVersion: 1
  };
}

export function decryptMfaSecret(
  encrypted: Buffer,
  nonce: Buffer,
  tag: Buffer,
  key: Uint8Array,
  context: string
): Buffer {
  const decipher = createDecipheriv(
    "aes-256-gcm", key, nonce
  );

  decipher.setAAD(Buffer.from(context));
  decipher.setAuthTag(tag);

  return Buffer.concat([
    decipher.update(encrypted),
    decipher.final()
  ]);
}

export function totpAtStep(
  secret: Buffer,
  step: bigint
): string {
  const counter = Buffer.alloc(8);

  counter.writeBigUInt64BE(step);

  const digest = createHmac("sha1", secret)
    .update(counter)
    .digest();

  const offset = digest.readUInt8(
    digest.length - 1
  ) & 15;

  const value = (
    digest.readUInt32BE(offset) & 0x7fffffff
  ) % 1000000;

  return value.toString().padStart(6, "0");
}

export function matchTotp(
  secret: Buffer,
  code: string,
  lastUsedStep: bigint | null,
  now = Date.now()
): bigint | null {
  if (!/^\d{6}$/.test(code)) {
    return null;
  }

  const current = BigInt(
    Math.floor(now / 30000)
  );

  for (const offset of [0n, -1n, 1n]) {
    const step = current + offset;

    if (step < 0n) continue;

    if (
      lastUsedStep !== null &&
      step <= lastUsedStep
    ) continue;

    const expected = totpAtStep(secret, step);

    if (timingSafeEqual(
      Buffer.from(expected),
      Buffer.from(code)
    )) {
      return step;
    }
  }

  return null;
}

interface MfaRecord {
  id: string;
  encrypted_secret: Buffer;
  encryption_nonce: Buffer;
  encryption_tag: Buffer;
  key_version: number;
  last_used_step: string | null;
}

// Must execute inside the login transaction,
// after successful password verification.
export async function verifyAndConsumeMfa(
  client: PoolClient,
  companyId: string,
  userId: string,
  code: string,
  key: Uint8Array
): Promise<boolean> {
  const result = await client.query<MfaRecord>(
    `SELECT id,
            encrypted_secret,
            encryption_nonce,
            encryption_tag,
            key_version,
            last_used_step
     FROM identity.mfa_authenticators
     WHERE company_id = $1
       AND user_id = $2
       AND status = 'ACTIVE'
       AND confirmed_at IS NOT NULL
       AND revoked_at IS NULL
     FOR UPDATE`,
    [companyId, userId]
  );

  const record = result.rows[0];

  if (
    !record ||
    result.rows.length !== 1 ||
    record.key_version !== 1
  ) {
    return false;
  }

  const context = `${companyId}:${userId}`;

  const secret = decryptMfaSecret(
    record.encrypted_secret,
    record.encryption_nonce,
    record.encryption_tag,
    key,
    context
  );

  try {
    const previous = record.last_used_step === null
      ? null
      : BigInt(record.last_used_step);

    const step = matchTotp(
      secret,
      code,
      previous
    );

    if (step === null) return false;

    const updated = await client.query(
      `UPDATE identity.mfa_authenticators
       SET last_used_step = $1,
           updated_at = CURRENT_TIMESTAMP
       WHERE id = $2
         AND company_id = $3
         AND user_id = $4
         AND status = 'ACTIVE'
         AND (
           last_used_step IS NULL
           OR last_used_step < $1
         )`,
      [
        step.toString(),
        record.id,
        companyId,
        userId
      ]
    );

    return updated.rowCount === 1;
  } finally {
    secret.fill(0);
  }
}
