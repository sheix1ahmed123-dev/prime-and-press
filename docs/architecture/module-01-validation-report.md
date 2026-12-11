# Module 01 - Isolated Database Validation Report

Date: 2026-12-11
Phase: 2
Step: 2.3.6

## 1. Validation scope

- Database: prime_and_press_validation
- PostgreSQL: 19.0
- Prisma: 7.10.1
- Logical schemas: 6
- Database tables: 43
- Prisma models: 43
- Custom functions: 4
- Custom triggers: 6
- Application database migration: NOT AUTHORIZED

## 2. Verified results

- Cumulative database and related checks: 1921
- Backend regression tests: 16/16 passed
- TypeScript typecheck: PASS
- Backend build: PASS
- Dependency audit: 0 reported vulnerabilities
- Prisma client generation: PASS
- Prisma schema integrity: PASS
- Credential environment cleanup: PASS
- Git ignore protection: PASS
- Git diff validation: PASS

Repeated regression checks are not counted as new
unique database checks.

## 3. Database validation coverage

- Primary keys and foreign keys
- Unique and check constraints
- Identity and credential lifecycle
- Role and branch assignment integrity
- Tax and document numbering constraints
- Approval policy and decision integrity
- Audit history protection
- Outbox and inbox event constraints
- Idempotency records
- Job and worker lease constraints
- Notifications and file metadata
- Backup and recovery metadata
- Restricted database role permissions
- Prisma connectivity and data types
- Authorized writes and transaction rollback
- Concurrent transaction locking
- Conditional token consumption
- Worker lease acquisition and recovery
- Document number allocation
- Statement timeout and connection recovery
- Populated database index performance

## 4. Performance evidence

Synthetic dataset: 5000 users.

- Dataset insertion: 470.809 ms
- Existing user lookup: 0.054 ms
- Missing user lookup: 0.080 ms
- Bounded pagination: 0.082 ms
- Company-scoped email index: selected
- Company-scoped pagination index: selected

These are local SQL execution measurements,
not production API latency or concurrent user capacity.

Configured connection budgets:

- Runtime: 4
- Auth: 1
- Combined API and auth: 5
- Worker: 2
- Validation database: 10

Configured timeouts:

- Statement: 5 seconds
- Lock: 2 seconds
- Idle transaction: 10 seconds

## 5. Final database integrity

- Schemas: 6/6
- Empty tables: 43/43
- Enabled custom triggers: 6/6
- Invalid or unready indexes: 0
- Unvalidated constraints: 0
- Remaining synthetic records: 0
- Other database connections: 0

## 6. Migration approval blockers

The following findings require resolution or an
explicitly approved safe migration design before
application database migration:

- Operation-specific least-privilege grants.
- Sensitive credential column update restrictions.
- Event identity and payload immutability.
- Issued document identity and history immutability.
- Migration ownership and runtime role separation.
- Safe application database migration configuration.
- Authoritative SQL migration and drift protection.
- Review of all 40 mandatory schema validation gates.

No blocking requirement may be silently waived.

## 7. Outstanding validation evidence

- PF09 connection-limit rejection evidence missing.
- Connection recovery was verified.
- Full connection saturation remains unverified.
- PostgreSQL 18 compatibility remains unverified.
- IPv6 authentication remains unverified.
- Hosted CI execution remains unverified.

## 8. Later implementation and release gates

- Argon2id password hashing and authentication.
- JWT and refresh session lifecycle.
- MFA and password recovery.
- Application-level RBAC and branch authorization.
- Independent approval enforcement.
- Actual application idempotency handling.
- Distributed worker execution and fencing.
- Offline synchronization and authority enforcement.
- Protected audit retention and archival.
- Production TLS and credential rotation.
- Encrypted backup and actual restoration.
- Representative concurrent user load testing.
- External provider and fiscal compliance verification.
- All 72 Module 01 acceptance tests.

These requirements remain mandatory at their
appropriate implementation and release gates.

## 9. Conclusion

Controlled isolated database validation execution
is complete with documented outstanding findings.

This report does not certify production readiness,
complete application security, fiscal compliance,
or production performance.

Application migration is not authorized.

Next: Step 2.3.7 migration readiness review
and explicit approval.
