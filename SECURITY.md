# Prime & Press Security Policy

## Security objectives

Prime & Press is a commercial restaurant management system.

Security, financial integrity, data privacy and operational
availability are mandatory release requirements.

Deadline pressure must not justify bypassing critical controls.

## Authentication

- Use Argon2id for password hashing.
- Never store plaintext passwords.
- No hardcoded production credentials.
- No authentication bypass or fake login.
- Implement secure session expiration and revocation.
- Protect authentication endpoints against brute-force attacks.
- Require MFA for privileged production accounts.
- Use secure password reset procedures.

## Authorization

- Enforce role-based access control on the backend.
- Deny access by default.
- Verify permissions on every protected request.
- Enforce company and branch-level data boundaries.
- Customers must not access staff or administrative modules.
- Staff must not access unauthorized branches.
- Test horizontal and vertical privilege escalation.

## Application security

- Validate all untrusted input on the server.
- Use parameterized database queries.
- Prevent SQL injection, XSS, CSRF and SSRF.
- Restrict CORS to explicitly approved origins.
- Apply request size limits and endpoint-specific rate limits.
- Return safe errors without internal stack traces.
- Validate file uploads and restrict file access.
- Never trust client-calculated financial totals.

## Secret management

- Keep environment secrets outside Git.
- Never expose backend secrets through frontend variables.
- Use separate development, CI and production credentials.
- Use managed secret storage in production.
- Rotate compromised credentials immediately.
- Prevent passwords, tokens and payment data from entering logs.
- Run secret scanning before production release.

## Database security

- Use restricted database accounts.
- Separate runtime and migration privileges in production.
- Do not expose database ports publicly.
- Encrypt database connections where required.
- Use transactions and database constraints.
- Maintain encrypted backups.
- Verify backup restoration before production release.

## Payment and financial integrity

- Use verified payment provider integrations.
- Do not store raw card numbers or CVV values.
- Verify payment webhook signatures.
- Use idempotency keys for financial operations.
- Prevent duplicate payments and inventory deductions.
- Preserve immutable financial records.
- Record corrections using authorized reversals.
- Audit refunds, discounts and sensitive financial actions.

## Offline branch security

- Authenticate local branch users and devices.
- Preserve branch-level permissions while offline.
- Protect locally stored operational data.
- Use authenticated and encrypted synchronization.
- Prevent duplicate and replayed synchronization events.
- Reconcile offline transactions with the cloud.
- Do not treat unavailable payment services as successful payments.

## Infrastructure security

- Require HTTPS in production.
- Apply least-privilege infrastructure permissions.
- Restrict network access to internal services.
- Use supported production dependencies.
- Review and pin CI actions to trusted commit SHAs.
- Configure security monitoring and incident response.
- Review dependency vulnerabilities regularly.

## Mandatory release verification

- Authentication and authorization tests.
- Branch isolation tests.
- OWASP-based application security review.
- Dependency and secret scanning.
- Payment integrity and concurrency tests.
- Offline synchronization security tests.
- Backup and recovery verification.
- Load and stress testing.

## Current verification status

Phase 0 foundation only.

Implemented controls must be distinguished from planned controls.

Production security, compliance and attack resistance are
NOT VERIFIED until supported by actual testing evidence.

Report suspected vulnerabilities privately to the project owner.
Do not publish credentials or sensitive vulnerability details.
