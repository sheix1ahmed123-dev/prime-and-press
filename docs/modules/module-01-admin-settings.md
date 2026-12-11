# Module 01 - Admin and System Settings

## Document control

- Product: Prime & Press
- Module: 01 of 30
- Priority: MVP
- Phase: 2
- Step: 2.1
- Version: 1.0
- Approved: 10 December 2026
- Specification status: APPROVED
- Database schema status: PENDING
- Implementation status: NOT STARTED
- Working mode: CHAT_ONLY

## 1. Functional scope

1.01 Authentication and password recovery.
1.02 Staff user management.
1.03 Default and custom role management.
1.04 Granular permissions and scoped authorization.
1.05 Company and brand management.
1.06 Branch and outlet management.
1.07 Registered device management.
1.08 Tax configuration.
1.09 Currency configuration.
1.10 Document numbering sequences.
1.11 Protected audit logs.
1.12 Backup and recovery management.
1.13 Feature flags.
1.14 System health and diagnostics.
1.15 Authorized administration dashboard.

All 15 functional areas are mandatory.

## 2. Shared platform libraries

- Authentication and session validation.
- Authorization and branch scope enforcement.
- Integer-based monetary calculations.
- Deterministic tax calculations.
- Protected audit logging.
- Transactional events and outbox.
- Background jobs.
- Notifications.
- Authorized file storage.
- Idempotency.
- Independent approval engine.
- UTC timestamps and branch business dates.

External providers require separate verification.

## 3. Architecture

- Express and TypeScript.
- PostgreSQL and Prisma.
- React, Vite and Tailwind CSS.
- Redis-compatible infrastructure.
- BullMQ background processing.
- Socket.IO real-time communication.
- REST API under /api/v1.
- OpenAPI contracts.
- Modular monolith.
- Central cloud and local branch server architecture.

Preserve the existing Phase 0 foundation.

## 4. Authentication policies

- Password hashing: Argon2id.
- Minimum password length: 15 characters.
- Maximum password length: 128 characters.
- Reject common and known compromised passwords.
- Never transmit plaintext passwords to external checking services.
- Allow password managers and password paste.
- No default administrator credentials.
- No public staff registration.
- Admin-created accounts with single-use activation.
- Secure local first administrator bootstrap.
- Access token lifetime: 15 minutes.
- Refresh session maximum: 7 days.
- Rotating refresh tokens.
- Refresh token reuse detection.
- Offline authorization maximum: 12 hours.
- Progressive throttling after 5 failed login attempts.
- Initial throttling window: 15 minutes.
- Account and IP-based abuse protection.
- Avoid permanent attacker-triggered account lockout.
- Password reset token: single-use, 15 minutes.
- Store reset and activation token digests.
- Generic authentication failure responses.
- Generic password recovery responses to prevent enumeration.
- Secure HttpOnly production cookies.
- Appropriate SameSite and Secure cookie settings.
- Mandatory CSRF protection.
- No authentication tokens in localStorage.
- Session revocation and authorization invalidation.
- Separate staff and customer authentication domains.
- Production HTTPS required.

Password recovery delivery must not be reported
as successful without appropriate provider evidence.

Authorized administrator-assisted recovery must
use a secure, audited, identity-verified procedure.

## 5. Multi-factor authentication

- Mandatory for privileged production accounts.
- TOTP authenticator application.
- Secure enrollment and enrollment confirmation.
- Encrypted TOTP secrets.
- Single-use recovery codes stored as digests.
- Rate-limited verification.
- Replay protection.
- Audited MFA reset and recovery.
- Reauthentication for sensitive account changes.
- No hidden MFA bypass.

Production MFA must be verified before release.

## 6. Authorization

Preserve all 21 previously approved default roles.

Support custom roles and granular permissions.

Initial permission catalog:

- users.read
- users.create
- users.update
- users.deactivate
- roles.read
- roles.manage
- roles.assign
- branches.read
- branches.manage
- settings.manage
- tax.manage
- audit.read
- audit.export
- backups.create
- backups.restore
- devices.manage
- system.health.read

Additional permissions must be explicitly defined
for every protected operation.

Authorization must validate:

- Authenticated identity.
- Active session.
- Account status.
- Required permission.
- Company scope.
- Branch scope.
- Resource ownership or assignment.
- Approval requirements.

Default authorization is deny.

Prevent privilege escalation through custom roles,
role assignment, resource updates and API requests.

Permission changes must invalidate affected
authorization state and cached permissions.

Last active Super Admin protection must remain
correct during concurrent transactions.

## 7. Module-specific business rules

ADM-001: Staff accounts require authorized creation.
ADM-002: Passwords must never be stored in plaintext.
ADM-003: Inactive users cannot authenticate.
ADM-004: Deactivation revokes active sessions.
ADM-005: Authorization defaults to deny.
ADM-006: Users cannot grant permissions beyond their authorized scope.
ADM-007: Cross-branch access requires explicit permission.
ADM-008: The last active Super Admin cannot be deactivated.
ADM-009: Protected system roles cannot be silently deleted.
ADM-010: Sensitive role assignments require independent approval.
ADM-011: Password reset tokens are single-use and expiring.
ADM-012: Authentication failures use generic error messages.
ADM-013: Refresh token reuse triggers session-family revocation.
ADM-014: Permission changes invalidate affected authorization.
ADM-015: Historical user references must be preserved.
ADM-016: Branch codes must be unique within the company.
ADM-017: Branch deactivation must preserve historical transactions.
ADM-018: Currency changes cannot modify historical monetary records.
ADM-019: Tax configuration must be versioned and audited.
ADM-020: Document numbers must be concurrency-safe.
ADM-021: Previously issued fiscal numbers cannot be reused.
ADM-022: Sensitive actions generate protected audit records.
ADM-023: Audit records cannot be edited through ordinary APIs.
ADM-024: Secrets must never enter audit logs.
ADM-025: Feature flags cannot bypass authorization.
ADM-026: Unregistered or revoked devices cannot synchronize.
ADM-027: Backup operations require explicit permissions.
ADM-028: Database restore requires controlled maintenance procedures.
ADM-029: Detailed infrastructure diagnostics require authorization.
ADM-030: Dashboard data must respect role and branch scope.
ADM-031: Concurrent configuration updates require version checks.
ADM-032: Customer identities cannot access staff-only resources.
ADM-033: First administrator bootstrap must be controlled and audited.
ADM-034: Offline authorization cannot extend beyond its approved limit.
ADM-035: Sensitive approvals cannot be self-approved.

These rules extend the 141 previously approved
cross-module business rules.

## 8. Sensitive approval policy

- Independent authorized approver required.
- Approval must bind to exact operation and values.
- Revalidate permission before execution.
- Prevent duplicate execution.
- Audit approval, rejection and execution.
- No self-approval.
- No hidden bypass for single-administrator deployments.

If an independent approver is unavailable,
operations requiring independent approval remain blocked.

Emergency recovery requires a separately approved policy.

## 9. Proposed frontend routes

UI-01: /login
UI-02: /forgot-password
UI-03: /reset-password
UI-04: /dashboard
UI-05: /users
UI-06: /users/:id
UI-07: /roles
UI-08: /company
UI-09: /branches
UI-10: /devices
UI-11: /settings
UI-12: /settings/taxes
UI-13: /settings/currencies
UI-14: /settings/sequences
UI-15: /settings/features
UI-16: /audit-logs
UI-17: /backups
UI-18: /system-health
UI-19: /profile
UI-20: /profile/sessions
UI-21: /403

MFA and account activation may require additional
screens or secure dialogs.

## 10. Frontend design

- White primary background: #FFFFFF.
- Secondary background: #F7F7F5.
- Borders: #E2E2E2.
- Secondary buttons: #E9E9E7.
- Primary buttons: #363636.
- Primary text: #202020.
- Success: #398054.
- Warning: #C28A30.
- Danger: #B94A48.

Preserve the approved centered login layout.

Administration dashboard:

- Responsive sidebar.
- Role-aware navigation.
- Authorized branch selector.
- User profile and logout.
- Active user count.
- Branch count.
- Registered device count.
- Recent authorized audit activity.
- Actual system health indicators.
- Loading, empty and error states.
- Accessible controls.

Do not fabricate sales, revenue or order statistics.

Business analytics become available when the
corresponding modules are implemented.

## 11. Proposed API contracts

Base path: /api/v1

POST /auth/login
POST /auth/refresh
POST /auth/logout
GET /auth/me
POST /auth/forgot-password
POST /auth/reset-password
POST /auth/change-password
GET /auth/sessions
DELETE /auth/sessions/:id

GET /users
POST /users
GET /users/:id
PATCH /users/:id
POST /users/:id/deactivate
POST /users/:id/activate

GET /roles
POST /roles
GET /roles/:id
PATCH /roles/:id
GET /permissions
PUT /roles/:id/permissions
POST /users/:id/role-assignments
DELETE /users/:id/role-assignments/:assignmentId

GET /company
PATCH /company
GET /brands
POST /brands
GET /branches
POST /branches
GET /branches/:id
PATCH /branches/:id

GET /devices
POST /devices
POST /devices/:id/revoke

GET /settings
PATCH /settings
GET /settings/taxes
POST /settings/taxes
GET /settings/currencies
POST /settings/currencies
GET /settings/sequences
PATCH /settings/sequences
GET /settings/features
PATCH /settings/features

GET /audit-logs
POST /audit-logs/exports
GET /backups
POST /backups
POST /backups/:id/restore-requests
GET /system/health
GET /dashboard/overview

Preserve existing /health and /ready endpoints.

Additional MFA, invitation, recovery and configuration
contracts must be finalized before implementation.

Use existing response envelopes, request IDs,
validated schemas and safe error responses.

Never expose authentication secrets in response bodies.

## 12. State machines

Staff accounts:

- INVITED
- ACTIVE
- INACTIVE

Activation and reactivation require authorized
state transitions.

Authentication sessions:

- ACTIVE
- EXPIRED
- REVOKED
- COMPROMISED

Terminal sessions cannot be reactivated.

Backup jobs:

- QUEUED
- RUNNING
- COMPLETED
- FAILED

Successful backup creation does not establish
successful restore verification.

Additional device, approval, invitation and branch
transitions require schema-level design.

## 13. Events

- user.created
- user.deactivated
- user.activated
- user.role_assigned
- user.role_revoked
- role.permissions_changed
- session.revoked
- branch.created
- branch.updated
- settings.updated
- tax.configuration_changed
- device.revoked
- backup.completed
- backup.failed

Events require unique identifiers, schema versions,
actor attribution, company and applicable branch scope,
timestamps and validated payloads.

Never include password hashes, raw tokens,
MFA secrets or credentials.

Use transactional outbox records for durable events.

## 14. Audit logging

Audit relevant:

- Authentication attempts.
- Account creation and deactivation.
- Role and permission changes.
- Session revocation.
- MFA enrollment and recovery.
- Company and branch changes.
- Tax and currency configuration.
- Device registration and revocation.
- Sensitive approval decisions.
- Backup and restore operations.
- Administrator bootstrap.

Audit records must include safe actor, resource,
action, result, timestamp and request identifiers.

Protect audit records from ordinary modification.

Redact credentials, tokens and sensitive fields.

## 15. Backup and recovery

- Daily automated database backup.
- Proposed backup time: 05:00 branch local time.
- Daily retention: 7 days.
- Weekly retention: 4 weeks.
- Monthly retention: 3 months.
- Authorized manual backup requests.
- Encrypted production backups.
- Off-site backup storage.
- Restricted and audited backup access.
- PostgreSQL point-in-time recovery support.
- Isolated database restore verification.
- Controlled maintenance procedures.
- Pre-restore backup where feasible.
- Migration rollback and recovery planning.

Do not expose unrestricted database restore through
the administration dashboard.

Recovery time and recovery point objectives require
deployment-specific approval and verification.

Daily backups alone do not guarantee zero data loss.

## 16. Reports and exports

- Staff accounts and status.
- Role and permission assignments.
- Branches and registered devices.
- Login and security activity.
- Audit records.
- Active and revoked sessions.
- Backup and recovery history.
- System health summary.

CSV export is initially supported.

Require authorization, field filtering,
CSV formula injection protection and bounded exports.

## 17. Performance and security

- Initial concurrent users target: 100.
- Growth testing target: 500.
- Standard API p95 target: <= 300 ms.
- Internal order processing p95 target: <= 500 ms.
- Unexpected server error target: < 0.1%.
- Unauthorized data access target: 0.
- Duplicate financial transaction target: 0.
- Lost committed transaction target: 0.

These are targets, not measured results.

Required controls:

- Bounded database connection pools.
- Indexed authorization and lookup queries.
- Bounded pagination.
- Avoid unbounded queries and N+1 queries.
- Endpoint-specific rate limits.
- Bounded background job concurrency.
- Controlled retry and timeout policies.
- Authorization cache invalidation.
- File upload size and type validation.
- Storage quotas.
- Protected file access.
- CSRF and session hijacking protection.
- Privilege escalation prevention.
- Concurrency-safe configuration updates.
- Transactional financial integrity.
- Safe secret management.

Exact operational limits require implementation
review and representative workload verification.

## 18. Mandatory baseline test scenarios

TST-001: Valid login.
TST-002: Invalid credentials.
TST-003: Inactive account rejection.
TST-004: Password hashing.
TST-005: Expired token rejection.
TST-006: Refresh token rotation.
TST-007: Refresh token reuse detection.
TST-008: Logout and session revocation.
TST-009: Password reset expiry.
TST-010: MFA enforcement.
TST-011: Unauthenticated access rejection.
TST-012: Missing permission rejection.
TST-013: Cross-branch access rejection.
TST-014: Customer identity isolation.
TST-015: Privilege escalation rejection.
TST-016: Custom role enforcement.
TST-017: Role revocation.
TST-018: Protected role restrictions.
TST-019: Last Super Admin protection.
TST-020: Self-approval rejection.
TST-021: Duplicate user prevention.
TST-022: Duplicate branch code prevention.
TST-023: Invalid currency rejection.
TST-024: Invalid tax configuration rejection.
TST-025: Concurrent document numbering.
TST-026: Stale configuration update rejection.
TST-027: Revoked device rejection.
TST-028: Feature flag authorization restrictions.
TST-029: Login audit recording.
TST-030: Role change audit recording.
TST-031: Secret redaction.
TST-032: Audit modification rejection.
TST-033: Backup execution.
TST-034: Isolated restore verification.
TST-035: Frontend real login.
TST-036: Protected frontend routes.
TST-037: Frontend logout.
TST-038: Access denied page.
TST-039: Role-aware navigation.
TST-040: Session expiry handling.
TST-041: Monetary precision.
TST-042: Half-up rounding.
TST-043: Deterministic tax calculations.
TST-044: Transactional outbox atomicity.
TST-045: Duplicate event handling.
TST-046: Background job retry.
TST-047: File access restrictions.
TST-048: Branch business-day cutoff.

## 19. Additional refinement test scenarios

TST-049: Common password rejection.
TST-050: Compromised password rejection.
TST-051: Progressive authentication throttling.
TST-052: Password recovery enumeration prevention.
TST-053: Password delivery failure handling.
TST-054: Audited administrator-assisted recovery.
TST-055: Single-use account activation.
TST-056: MFA enrollment confirmation.
TST-057: TOTP replay rejection.
TST-058: Single-use MFA recovery codes.
TST-059: Secure MFA reset.
TST-060: Concurrent last Super Admin protection.
TST-061: CSRF attack rejection.
TST-062: Session replay and hijacking controls.
TST-063: Permission cache invalidation.
TST-064: CSV formula injection prevention.
TST-065: Unauthorized export field rejection.
TST-066: Independent approver unavailable.
TST-067: File size and type rejection.
TST-068: Storage quota enforcement.
TST-069: Background worker concurrency limits.
TST-070: Pagination limit enforcement.
TST-071: Migration recovery verification.
TST-072: Point-in-time recovery verification.

Total planned scenarios: 72.
Executed Module 1 scenarios: 0.

Additional tests may be required during implementation.

## 20. Definition of done

Module 1 requires:

- Approved detailed specification.
- Approved database schema.
- Verified migrations and seed data.
- Secure administrator bootstrap.
- Implemented backend contracts.
- Implemented frontend screens.
- Shared platform libraries.
- Authorization and branch isolation tests.
- Business-rule and concurrency tests.
- Actual backup and restore verification.
- API documentation.
- Performance verification.
- Updated project state.
- Git checkpoint.

No feature may be declared complete without
appropriate implementation and verification.

## 21. Outstanding verification

- PostgreSQL and Prisma version compatibility.
- Email delivery provider.
- Compromised password checking mechanism.
- Production MFA.
- Production backup storage.
- Point-in-time recovery infrastructure.
- Recovery time and recovery point objectives.
- Applicable tax and fiscal requirements.
- Production server capacity.
- Offline synchronization implementation.
- External integrations.

All remain PENDING or NOT VERIFIED.

## 22. Approval record

The product owner approved:

- All 15 functional areas.
- Shared platform libraries.
- All 21 proposed frontend routes.
- Proposed API architecture.
- All 35 module-specific business rules.
- All 48 baseline test scenarios.
- All nine recommended policies.
- Latest security and performance refinements.

The additional 24 test scenarios document
verification of the approved refinements.

Database schema approval remains mandatory.

No database migration or business implementation
was performed during Step 2.1.
