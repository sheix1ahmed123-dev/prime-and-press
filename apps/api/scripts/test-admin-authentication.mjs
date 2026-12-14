import pg from 'pg';
import 'dotenv/config';
import Redis from 'ioredis';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { createInterface } from 'node:readline/promises';

import { createAuthResources } from '../dist/config/auth.js';

import {
  AuthenticationService
} from '../dist/modules/auth/authentication.service.js';

import {
  SessionLifecycleService
} from '../dist/modules/auth/session-lifecycle.service.js';

import {
  LoginRateLimiter
} from '../dist/modules/auth/rate-limiter.js';

import {
  AuthorizationService
} from '../dist/modules/access/authorization.js';

import {
  verifyAccessToken
} from '../dist/modules/auth/tokens.js';

const email = 'admin@primeandpress.com';
const ip = '127.0.0.1';

let resources; let runtimePool;
let redis;
let rl;
let lifecycle;
let activeSession;

let passed = 0;
let failed = 0;

function pass(name) {
  passed++;
  console.log(`PASS: ${name}`);
}

function readPassword() {
  const result = spawnSync(
    'powershell.exe',
    [
      '-NoProfile',
      '-Command',
      `
      $s = Read-Host 'Website admin password' -AsSecureString
      $p = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($s)
      try {
        [Console]::Write(
          [Runtime.InteropServices.Marshal]::PtrToStringBSTR($p)
        )
      } finally {
        [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($p)
      }
      `
    ],
    {
      stdio: ['inherit', 'pipe', 'inherit'],
      encoding: 'utf8'
    }
  );

  if (result.status !== 0 || !result.stdout) {
    throw new Error('Password input failed');
  }

  return result.stdout;
}

async function expectDenied(operation, name, codes) {
  let rejected = false;

  try {
    await operation();
  } catch (error) {
    if (
      !codes.includes(error.name) &&
      !codes.includes(error.constructor?.name) &&
      !codes.includes(error.code)
    ) {
      throw error;
    }

    rejected = true;
  }

  assert.equal(rejected, true, name);
  pass(name);
}

try {
  if (
    process.env.DB_HOST !== '127.0.0.1' ||
    process.env.DB_NAME !== 'prime_and_press'
  ) {
    throw new Error('Unexpected database target');
  }

  const password = readPassword();

  rl = createInterface({
    input: process.stdin,
    output: process.stdout
  });

  resources = createAuthResources();

  runtimePool = new pg.Pool({
    host: process.env.DB_HOST,
    port: Number(process.env.DB_PORT),
    database: process.env.DB_NAME,
    user: process.env.DB_USER,
    password: process.env.DB_PASSWORD,
    max: 1,
    connectionTimeoutMillis: 3000,
    statement_timeout: 5000,
    query_timeout: 5000
  });

  redis = new Redis({
    host: process.env.REDIS_HOST || '127.0.0.1',
    port: Number(process.env.REDIS_PORT || 6379),
    password: process.env.REDIS_PASSWORD || undefined,
    connectTimeout: 3000,
    commandTimeout: 3000,
    maxRetriesPerRequest: 1,
    enableOfflineQueue: false,
    lazyConnect: true,
    retryStrategy: () => null
  });

  await redis.connect();

  assert.equal(await redis.ping(), 'PONG');
  pass('Redis connection');

  await resources.pool.query('SELECT 1');
  pass('Restricted authentication database connection');

  const limiter = new LoginRateLimiter(
    redis,
    resources.identifierKey
  );

  const auth = new AuthenticationService(
    resources.pool,
    resources.signingKey,
    resources.mfaEncryptionKey,
    limiter
  );

  lifecycle = new SessionLifecycleService(
    resources.pool,
    resources.signingKey
  );

  const authorization = new AuthorizationService(
    runtimePool,
    resources.signingKey
  );

  const authErrors = [
    'AuthenticationError',
    'INVALID_CREDENTIALS',
    'UNAUTHORIZED'
  ];

  const accessErrors = [
    'AuthorizationError',
    'UNAUTHORIZED',
    'FORBIDDEN'
  ];

  await expectDenied(
    () => auth.login({
      email,
      password: 'Invalid-test-password-2026!'
    }, ip),
    'Incorrect password rejected',
    authErrors
  );

  await expectDenied(
    () => auth.login({
      email,
      password
    }, ip),
    'Privileged login without MFA rejected',
    authErrors
  );

  console.log('\nUse a fresh KeePassXC TOTP code.');

  const mfaCode = (
    await rl.question('Current six-digit code: ')
  ).trim();

  assert.match(mfaCode, /^\d{6}$/);

  const login = await auth.login({
    email,
    password,
    mfaCode
  }, ip);

  assert.ok(login.accessToken);
  assert.ok(login.refreshToken);

  const claims = await verifyAccessToken(
    login.accessToken,
    resources.signingKey
  );

  activeSession = {
    companyId: claims.cid,
    userId: claims.sub,
    sessionId: claims.sid
  };

  pass('Password and MFA login');
  assert.equal(claims.domain, 'STAFF');
  pass('Signed staff JWT verification');

  const session = await resources.pool.query(`
    SELECT status, mfa_verified_at
    FROM identity.sessions
    WHERE id = $1
      AND company_id = $2
      AND user_id = $3
  `, [
    claims.sid,
    claims.cid,
    claims.sub
  ]);

  assert.equal(session.rowCount, 1);
  assert.equal(session.rows[0].status, 'ACTIVE');
  assert.ok(session.rows[0].mfa_verified_at);

  pass('Active MFA-verified database session');

  const permissions = [
    'organization.company.read',
    'organization.brands.read',
    'organization.branches.read'
  ];

  for (const permission of permissions) {
    const grant = await authorization.authorize(
      login.accessToken,
      permission
    );

    assert.equal(grant.scope.companyId, claims.cid);
    assert.equal(grant.scope.companyWide, true);

    pass(`Company-wide permission: ${permission}`);
  }

  await expectDenied(
    () => authorization.authorize(
      login.accessToken,
      'security.unassigned.test'
    ),
    'Unassigned permission denied',
    accessErrors
  );

  await expectDenied(
    () => auth.login({
      email,
      password,
      mfaCode
    }, ip),
    'TOTP replay rejected',
    authErrors
  );

  const refreshed = await lifecycle.refresh(
    login.refreshToken
  );

  assert.ok(refreshed.accessToken);
  assert.ok(refreshed.refreshToken);

  assert.notEqual(
    refreshed.refreshToken,
    login.refreshToken
  );

  pass('Refresh token rotation');

  const refreshedClaims = await verifyAccessToken(
    refreshed.accessToken,
    resources.signingKey
  );

  assert.equal(refreshedClaims.sid, claims.sid);
  assert.equal(refreshedClaims.sub, claims.sub);

  pass('Refreshed JWT session identity');

  await expectDenied(
    () => lifecycle.refresh(login.refreshToken),
    'Consumed refresh token reuse rejected',
    authErrors
  );

  const compromised = await resources.pool.query(`
    SELECT status, revoked_at
    FROM identity.sessions
    WHERE id = $1
  `, [claims.sid]);

  assert.equal(
    compromised.rows[0].status,
    'COMPROMISED'
  );

  assert.ok(compromised.rows[0].revoked_at);

  pass('Compromised session revoked');

  await expectDenied(
    () => lifecycle.refresh(refreshed.refreshToken),
    'Compromised refresh-token family rejected',
    authErrors
  );

  await expectDenied(
    () => authorization.authorize(
      refreshed.accessToken,
      'organization.company.read'
    ),
    'Revoked session cannot access protected resources',
    accessErrors
  );

} catch (error) {
  failed++;

  console.error(
    'FAIL:',
    error.code || error.name || 'TEST_ERROR'
  );

      console.error('Error type:', error.constructor?.name);
    console.error('Error status:', error.status ?? 'N/A');
    console.error('Error location:', error.stack?.split('\n')[1]?.trim());

    if (error.name === 'AssertionError') {
    console.error('A verification assertion failed.');
  }

  process.exitCode = 1;

} finally {
  if (lifecycle && activeSession) {
    try {
      await lifecycle.revokeSession(
        activeSession.companyId,
        activeSession.userId,
        activeSession.sessionId
      );

      console.log('Test session cleanup: PASS');
    } catch {
      console.error('Test session cleanup: FAILED');
      failed++;
      process.exitCode = 1;
    }
  }

  rl?.close(); if (runtimePool) await runtimePool.end();

  if (redis) {
    redis.disconnect();
  }

  if (resources) {
    await resources.close();
  }

  console.log('\n--- AUTHENTICATION TEST RESULT ---');
  console.log(`Passed: ${passed}`);
  console.log(`Failed: ${failed}`);
  console.log(
    `Overall: ${failed === 0 ? 'PASS' : 'FAIL'}`
  );
}