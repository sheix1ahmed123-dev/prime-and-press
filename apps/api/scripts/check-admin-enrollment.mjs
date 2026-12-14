import "dotenv/config";
import * as OTPAuth from "otpauth";
import { randomBytes } from "node:crypto";
import { createInterface } from "node:readline/promises";
import { stdin, stdout } from "node:process";
import { encryptMfaSecret, matchTotp } from "../dist/modules/auth/mfa.js";
import { hashPassword } from "../dist/modules/auth/password.js";
import { decodeSigningKey } from "../dist/modules/auth/tokens.js";

const rl = createInterface({
  input: stdin,
  output: stdout
});

try {
  const secret = randomBytes(20);

  const totp = new OTPAuth.TOTP({
    issuer: "Prime & Press",
    label: "Super Admin",
    algorithm: "SHA1",
    digits: 6,
    period: 30,
    secret: OTPAuth.Secret.fromHex(secret.toString("hex"))
  });

  const encrypted = encryptMfaSecret(
    secret,
    decodeSigningKey(process.env.AUTH_MFA_ENCRYPTION_KEY ?? ""),
    "bootstrap-test"
  );

  if (encrypted.nonce.length !== 12 ||
      encrypted.tag.length !== 16) {
    throw new Error("Encryption validation failed");
  }

  const hash = await hashPassword(
    randomBytes(32).toString("base64url")
  );

  if (!hash.startsWith("$argon2id$")) {
    throw new Error("Password hashing validation failed");
  }

  console.log("\n--- ADMIN ENROLLMENT CHECK ---");
  console.log("Open your authenticator app.");
  console.log("Choose manual setup / enter setup key.");
  console.log("Account name: Prime & Press Setup Test");
  console.log("Type: Time based");
  console.log("Temporary setup key: " + totp.secret.base32);

  const code = (await rl.question(
    "Enter the current six-digit code: "
  )).trim();

  if (matchTotp(secret, code, null) === null) {
    throw new Error("Authenticator verification failed");
  }

  secret.fill(0);

  console.log("\n--- ADMIN ENROLLMENT RESULT ---");
  console.log("Password hashing: PASS");
  console.log("MFA encryption: PASS");
  console.log("Authenticator compatibility: PASS");
  console.log("Administrator created: NO");
  console.log("Database mutations: NONE");
  console.log("Remove the temporary test entry from your app.");
} catch {
  console.log("Administrator enrollment check: FAILED");
  process.exitCode = 1;
} finally {
  rl.close();
}
