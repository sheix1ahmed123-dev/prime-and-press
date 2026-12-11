-- Prime & Press
-- Module 01: Security and privileges
-- DRAFT - DO NOT EXECUTE
-- Role provisioning and ownership transfer must occur
-- through an approved deployment procedure.
-- No passwords belong in this file.

-- Remove implicit public access.

REVOKE CREATE ON SCHEMA public FROM PUBLIC;

REVOKE ALL ON SCHEMA
    organization, identity, access,
    configuration, audit, platform
FROM PUBLIC;

REVOKE ALL ON ALL TABLES IN SCHEMA
    organization, identity, access,
    configuration, audit, platform
FROM PUBLIC;

REVOKE ALL ON ALL SEQUENCES IN SCHEMA
    organization, identity, access,
    configuration, audit, platform
FROM PUBLIC;

-- Protect future objects created by the designated owner.

ALTER DEFAULT PRIVILEGES FOR ROLE prime_press_owner
    REVOKE ALL ON TABLES FROM PUBLIC;

ALTER DEFAULT PRIVILEGES FOR ROLE prime_press_owner
    REVOKE ALL ON SEQUENCES FROM PUBLIC;

ALTER DEFAULT PRIVILEGES FOR ROLE prime_press_owner
    REVOKE EXECUTE ON FUNCTIONS FROM PUBLIC;

-- Reset application privileges before explicit grants.

REVOKE ALL ON ALL TABLES IN SCHEMA
    organization, identity, access,
    configuration, audit, platform
FROM prime_press_runtime,
     prime_press_worker,
     prime_press_auth;

-- Explicit schema access.

GRANT USAGE ON SCHEMA
    organization, identity, access,
    configuration, audit, platform
TO prime_press_runtime;

GRANT USAGE ON SCHEMA
    organization, identity, access, audit
TO prime_press_auth;

GRANT USAGE ON SCHEMA
    platform, audit
TO prime_press_worker;

-- Organization and configuration reads.

GRANT SELECT ON
    organization.companies,
    organization.brands,
    organization.branches,
    configuration.currencies,
    configuration.system_settings,
    configuration.tax_groups,
    configuration.tax_rules,
    configuration.feature_flags
TO prime_press_runtime;

-- Authorization reads.

GRANT SELECT ON
    identity.users,
    identity.devices,
    identity.sessions,
    access.roles,
    access.permissions,
    access.role_permissions,
    access.user_branch_assignments,
    access.user_role_assignments
TO prime_press_runtime;

-- Authentication-specific data access.

GRANT SELECT ON
    organization.companies,
    identity.users,
    identity.devices,
    access.roles,
    access.permissions,
    access.role_permissions,
    access.user_branch_assignments,
    access.user_role_assignments
TO prime_press_auth;

GRANT SELECT, INSERT, UPDATE ON
    identity.user_credentials,
    identity.user_invitations,
    identity.sessions,
    identity.refresh_tokens,
    identity.password_reset_tokens,
    identity.mfa_authenticators,
    identity.mfa_recovery_codes
TO prime_press_auth;

GRANT INSERT ON identity.login_attempts
TO prime_press_auth;

-- Append-only audit pathways.

GRANT INSERT ON
    audit.audit_events,
    audit.security_events
TO prime_press_runtime,
   prime_press_worker,
   prime_press_auth;

REVOKE UPDATE, DELETE, TRUNCATE ON
    audit.audit_events,
    audit.security_events,
    audit.approval_decisions
FROM prime_press_runtime,
     prime_press_worker,
     prime_press_auth;

-- Worker processing permissions.

GRANT SELECT, INSERT, UPDATE ON
    platform.outbox_events,
    platform.inbox_events,
    platform.job_runs,
    platform.notification_deliveries
TO prime_press_worker;

-- Remaining business mutations require explicit,
-- operation-specific grants during implementation.
-- Do not use blanket grants on all tables.

-- SECINT-01: Runtime roles must not own database objects.
-- SECINT-02: Runtime roles must not be superusers.
-- SECINT-03: Runtime roles must not bypass RLS.
-- SECINT-04: Runtime roles must not create roles or databases.
-- SECINT-05: Runtime roles must not inherit owner privileges.
-- SECINT-06: Use separate credentials for each trust boundary.
-- SECINT-07: Keep migration credentials outside runtime services.
-- SECINT-08: Use verified TLS for production database connections.
-- SECINT-09: Store credentials in protected secret storage.
-- SECINT-10: Restrict database network access.
-- SECINT-11: Deny access to credential tables from general runtime.
-- SECINT-12: Protect audit records against mutation.
-- SECINT-13: Protect historical financial and numbering records.
-- SECINT-14: Preserve terminal authentication states.
-- SECINT-15: Prevent unauthorized privilege changes.
-- SECINT-16: Protect immutable organization and role identifiers.
-- SECINT-17: Validate nullable foreign-key scope explicitly.
-- SECINT-18: Preserve historical branch authority epochs.
-- SECINT-19: Allocate authority epochs under a branch lock.
-- SECINT-20: Revalidate active authority before new allocations.
-- SECINT-21: Serialize last Super Admin invariant changes.
-- SECINT-22: Enforce transactional approval consumption.
-- SECINT-23: Validate affected resource versions.
-- SECINT-24: Maintain transactional audit and outbox records.
-- SECINT-25: Use parameterized queries.
-- SECINT-26: Enforce branch and resource authorization.
-- SECINT-27: Review query plans before adding indexes.
-- SECINT-28: Avoid redundant indexes and unbounded queries.
-- SECINT-29: Keep API connection pool initially bounded to five.
-- SECINT-30: Include authentication connections in the pool budget.
-- SECINT-31: Keep initial worker concurrency bounded to two.
-- SECINT-32: Use bounded statement and lock timeouts.
-- SECINT-33: Prevent idle transactions from retaining locks.
-- SECINT-34: Use separate limits for controlled backup operations.
-- SECINT-35: Verify PostgreSQL 18 and 19 compatibility.
-- SECINT-36: Preserve custom SQL constraints in Prisma migrations.
-- SECINT-37: Verify generated columns and exclusion constraints.
-- SECINT-38: Use a separate disposable migration test database.
-- SECINT-39: Verify effective privileges and role memberships.
-- SECINT-40: Execute negative security and concurrency tests.

-- This is a restrictive baseline, not a complete
-- application permission implementation.
-- No migrations are authorized by this draft.
