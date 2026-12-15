import 'dotenv/config';
import pg from 'pg';
import * as OTPAuth from 'otpauth';
import { randomBytes, randomUUID, createHmac } from 'node:crypto';
import { createInterface } from 'node:readline/promises';
import { spawnSync } from 'node:child_process';

import { hashPassword } from '../dist/modules/auth/password.js';
import {
  encryptMfaSecret,
  matchTotp
} from '../dist/modules/auth/mfa.js';
import { decodeSigningKey } from '../dist/modules/auth/tokens.js';

const email = 'admin@primeandpress.com';
const userId = randomUUID();
const authenticatorId = randomUUID();

function readSecret(label) {
  const command = `
    $s = Read-Host '${label}' -AsSecureString
    $p = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
    try {
      [Console]::Write(
        [Runtime.InteropServices.Marshal]::PtrToStringBSTR($p)
      )
    } finally {
      [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($p)
    }
  `;

  const result = spawnSync(
    'powershell.exe',
    ['-NoProfile', '-Command', command],
    {
      stdio: ['inherit', 'pipe', 'inherit'],
      encoding: 'utf8'
    }
  );

  if (result.status !== 0 || !result.stdout) {
    throw new Error('Secure input failed');
  }

  return result.stdout;
}

const rl = createInterface({
  input: process.stdin,
  output: process.stdout
});

let db;
let secret;
let committed = false;

try {
  if (
    process.env.DB_HOST !== '127.0.0.1' ||
    process.env.DB_NAME !== 'prime_and_press' || !['5432', '55432'].includes(process.env.DB_PORT)
  ) {
    throw new Error('Unexpected database target');
  }

  console.log('\n--- CONTROLLED ADMIN BOOTSTRAP ---');

  const password = readSecret('New website admin password');
  const confirmation = readSecret('Confirm website admin password');

  if (password !== confirmation) {
    throw new Error('Passwords do not match');
  }

  if (
    password.length < 15 ||
    password.length > 128 ||
    Buffer.byteLength(password) > 512
  ) {
    throw new Error('Password policy failed');
  }

  const passwordHash = await hashPassword(password);

  const encryptionKey = decodeSigningKey(
    process.env.AUTH_MFA_ENCRYPTION_KEY
  );

  const identifierKey = decodeSigningKey(
    process.env.AUTH_IDENTIFIER_KEY
  );

  const bootstrapUser = process.env.DB_PORT === '55432'
    ? 'pp_validation_admin'
    : 'postgres';

  const confirmationTarget = (
    await rl.question(
      `Type ${process.env.DB_NAME}:${process.env.DB_PORT} to confirm database target: `
    )
  ).trim();

  if (
    confirmationTarget !==
    `${process.env.DB_NAME}:${process.env.DB_PORT}`
  ) {
    throw new Error('Database target confirmation failed');
  }

  const postgresPassword = readSecret('Database administrator password');

  db = new pg.Client({
    host: '127.0.0.1',
    port: Number(process.env.DB_PORT),
    database: 'prime_and_press',
    user: bootstrapUser,
    password: postgresPassword,
    connectionTimeoutMillis: 5000,
    application_name: 'prime-and-press-bootstrap'
  });

  await db.connect();

  const targetCheck = await db.query(`
    SELECT inet_server_port() AS port,
           current_database() AS database,
           session_user AS username
  `);

  const target = targetCheck.rows[0];

  if (
    target.port !== Number(process.env.DB_PORT) ||
    target.database !== 'prime_and_press' ||
    target.username !== bootstrapUser
  ) {
    throw new Error('Unsafe bootstrap database target');
  }

  const company = await db.query(`
    SELECT id
    FROM organization.companies
    WHERE code = 'PRIME_PRESS'
      AND status = 'ACTIVE'
  `);

  if (company.rowCount !== 1) {
    throw new Error('Expected company not found');
  }

  const companyId = company.rows[0].id;

  const existing = await db.query(`
    SELECT id
    FROM identity.users
    WHERE company_id = $1
    LIMIT 1
  `, [companyId]);

  if (existing.rowCount !== 0) {
    throw new Error('Bootstrap blocked: existing users');
  }

  secret = randomBytes(20);

  const otpSecret = OTPAuth.Secret.fromHex(
    secret.toString('hex')
  );

  const encrypted = encryptMfaSecret(
    secret,
    encryptionKey,
    `${companyId}:${userId}`
  );

  console.log('\nConfigure a dedicated KeePassXC entry.');
  console.log('TOTP setup key:', otpSecret.base32);
  console.log('Algorithm: SHA1');
  console.log('Digits: 6');
  console.log('Period: 30 seconds');

  const code = (
    await rl.question('\nEnter current TOTP code: ')
  ).trim();

  const step = matchTotp(secret, code, null);

  if (step === null) {
    throw new Error('MFA confirmation failed');
  }

  const recoveryCodes = Array.from(
    { length: 10 },
    () => randomBytes(16).toString('hex')
  );

  await db.query('BEGIN');

  await db.query('SET LOCAL ROLE prime_press_owner');
  await db.query("SET LOCAL lock_timeout = '5s'");
  await db.query("SET LOCAL statement_timeout = '10s'");

  await db.query(`
    LOCK TABLE identity.users
    IN SHARE ROW EXCLUSIVE MODE
  `);

  const duplicate = await db.query(`
    SELECT id
    FROM identity.users
    WHERE company_id = $1
    LIMIT 1
  `, [companyId]);

  if (duplicate.rowCount !== 0) {
    throw new Error('Bootstrap already performed');
  }

  const role = await db.query(`
    SELECT id
    FROM access.roles
    WHERE company_id = $1
      AND code = 'SUPER_ADMIN'
      AND identity_domain = 'STAFF'
      AND is_privileged = TRUE
      AND status = 'ACTIVE'
  `, [companyId]);

  if (role.rowCount !== 1) {
    throw new Error('Super Admin role missing');
  }

  const roleId = role.rows[0].id;

  await db.query(`
    INSERT INTO identity.users (
      id, company_id, email, normalized_email,
      display_name, status, activated_at
    )
    VALUES (
      $1, $2, $3, $3,
      'Super Admin', 'ACTIVE', CURRENT_TIMESTAMP
    )
  `, [userId, companyId, email]);

  await db.query(`
    INSERT INTO identity.user_credentials (
      company_id, user_id, password_hash
    )
    VALUES ($1, $2, $3)
  `, [companyId, userId, passwordHash]);

  await db.query(`
    INSERT INTO identity.mfa_authenticators (
      id, company_id, user_id,
      encrypted_secret, encryption_nonce,
      encryption_tag, key_version,
      last_used_step, status, confirmed_at
    )
    VALUES (
      $1, $2, $3, $4, $5, $6, 1,
      $7, 'ACTIVE', CURRENT_TIMESTAMP
    )
  `, [
    authenticatorId,
    companyId,
    userId,
    encrypted.encrypted,
    encrypted.nonce,
    encrypted.tag,
    step.toString()
  ]);

  for (const recoveryCode of recoveryCodes) {
    const digest = createHmac('sha256', identifierKey)
      .update(`recovery:${recoveryCode}`)
      .digest();

    await db.query(`
      INSERT INTO identity.mfa_recovery_codes (
        company_id, authenticator_id, code_digest
      )
      VALUES ($1, $2, $3)
    `, [companyId, authenticatorId, digest]);
  }

  await db.query(`
    INSERT INTO access.user_role_assignments (
      company_id, user_id, role_id,
      role_code, scope_type, identity_domain
    )
    VALUES (
      $1, $2, $3,
      'SUPER_ADMIN', 'COMPANY', 'STAFF'
    )
  `, [companyId, userId, roleId]);

  const permissions = [
    ['organization.company.read', 'Read company'],
    ['organization.brands.read', 'Read brands'],
    ['organization.branches.read', 'Read branches']
  ];

  for (const [permissionCode, name] of permissions) {
    const permission = await db.query(`
      INSERT INTO access.permissions (
        code, module_code, name, identity_domain,
        is_sensitive, requires_approval
      )
      VALUES ($1, 1, $2, 'STAFF', FALSE, FALSE)
      ON CONFLICT (code) DO UPDATE SET code = EXCLUDED.code
      RETURNING id
    `, [permissionCode, name]);

    await db.query(`
      INSERT INTO access.role_permissions (
        company_id, role_id, permission_id,
        identity_domain
      )
      SELECT $1::uuid, $2::uuid, $3::uuid, 'STAFF'
      WHERE NOT EXISTS (
        SELECT 1 FROM access.role_permissions
        WHERE company_id = $1
          AND role_id = $2
          AND permission_id = $3
          AND revoked_at IS NULL
      )
    `, [
      companyId,
      roleId,
      permission.rows[0].id
    ]);
  }

  await db.query(`
    INSERT INTO audit.audit_events (
      company_id, actor_type, action,
      resource_type, resource_id, request_id,
      result, reason
    )
    VALUES (
      $1, 'SYSTEM', 'auth.admin.bootstrap',
      'USER', $2, $3, 'SUCCESS',
      'Controlled initial administrator creation'
    )
  `, [companyId, userId, randomUUID()]);

  await db.query(`
    INSERT INTO audit.security_events (
      company_id, affected_user_id,
      actor_type, event_type, severity, outcome
    )
    VALUES (
      $1, $2, 'SYSTEM',
      'auth.admin.bootstrap', 'HIGH', 'SUCCEEDED'
    )
  `, [companyId, userId]);

  const verification = await db.query(`
    SELECT
      (
        SELECT count(*)::int
        FROM identity.users
        WHERE id = $1 AND status = 'ACTIVE'
      ) AS users,
      (
        SELECT count(*)::int
        FROM identity.user_credentials
        WHERE user_id = $1
      ) AS credentials,
      (
        SELECT count(*)::int
        FROM identity.mfa_authenticators
        WHERE user_id = $1 AND status = 'ACTIVE'
      ) AS authenticators,
      (
        SELECT count(*)::int
        FROM identity.mfa_recovery_codes
        WHERE authenticator_id = $2
      ) AS recovery_codes,
      (
        SELECT count(*)::int
        FROM access.user_role_assignments
        WHERE user_id = $1
          AND role_code = 'SUPER_ADMIN'
          AND scope_type = 'COMPANY'
      ) AS assignments,
      (
        SELECT count(*)::int
        FROM access.role_permissions
        WHERE role_id = $3
          AND permission_id IN (
            SELECT id FROM access.permissions
            WHERE code IN (
              'organization.company.read',
              'organization.brands.read',
              'organization.branches.read'
            )
            AND identity_domain = 'STAFF'
            AND status = 'ACTIVE'
          )
          AND revoked_at IS NULL
      ) AS permissions
  `, [userId, authenticatorId, roleId]);

  const v = verification.rows[0];

  if (
    v.users !== 1 ||
    v.credentials !== 1 ||
    v.authenticators !== 1 ||
    v.recovery_codes !== 10 ||
    v.assignments !== 1 ||
    v.permissions !== 3
  ) {
    throw new Error('Bootstrap verification failed');
  }

  await db.query('COMMIT');
  committed = true;

  console.log('\nPRIVATE RECOVERY CODES');
  console.log('Save securely. Never share these codes.');

  for (const recoveryCode of recoveryCodes) {
    console.log(recoveryCode);
  }

  console.log('\n--- ADMIN BOOTSTRAP RESULT ---');
  console.log('Administrator created: PASS');
  console.log('Password hashing: PASS');
  console.log('Permanent MFA enrollment: PASS');
  console.log('Recovery codes stored: 10');
  console.log('Company-wide role assignment: PASS');
  console.log('Initial read permissions: 3');
  console.log('Audit and security recording: PASS');
  console.log('Database transaction: COMMITTED');

} catch (error) {
  if (db && !committed) {
    await db.query('ROLLBACK').catch(() => {});
  }

  console.error('\n--- ADMIN BOOTSTRAP FAILED ---');
  console.error('Error code:', error.code ?? 'BOOTSTRAP_ERROR');

  if (!error.code) {
    console.error(error.message);
  }

  process.exitCode = 1;
} finally {
  secret?.fill(0);
  rl.close();

  if (db) {
    await db.end().catch(() => {});
  }
}