-- Prime & Press
-- Module 01: Restricted column privileges
-- DRAFT - DO NOT EXECUTE WITHOUT APPROVAL
-- Depends on SQL drafts 001 through 012.
-- Execute under prime_press_owner.

-- Authentication privileges

REVOKE UPDATE ON
    identity.user_credentials,
    identity.user_invitations,
    identity.sessions,
    identity.refresh_tokens,
    identity.password_reset_tokens,
    identity.mfa_authenticators,
    identity.mfa_recovery_codes
FROM prime_press_auth;

GRANT UPDATE (
    password_hash,
    password_changed_at,
    updated_at
)
ON identity.user_credentials
TO prime_press_auth;

GRANT UPDATE (
    used_at,
    revoked_at,
    updated_at
)
ON identity.user_invitations
TO prime_press_auth;

GRANT UPDATE (
    status,
    mfa_verified_at,
    last_seen_at,
    revoked_at,
    updated_at
)
ON identity.sessions
TO prime_press_auth;

GRANT UPDATE (
    consumed_at,
    revoked_at,
    updated_at
)
ON identity.refresh_tokens
TO prime_press_auth;

GRANT UPDATE (
    used_at,
    revoked_at,
    updated_at
)
ON identity.password_reset_tokens
TO prime_press_auth;

GRANT UPDATE (
    last_used_step,
    status,
    confirmed_at,
    revoked_at,
    updated_at
)
ON identity.mfa_authenticators
TO prime_press_auth;

GRANT UPDATE (
    used_at,
    revoked_at
)
ON identity.mfa_recovery_codes
TO prime_press_auth;

-- Worker privileges

REVOKE UPDATE ON
    platform.outbox_events,
    platform.inbox_events,
    platform.job_runs,
    platform.notification_deliveries
FROM prime_press_worker;

GRANT UPDATE (
    status,
    attempts,
    next_attempt_at,
    lease_owner,
    lease_token,
    lease_expires_at,
    last_error_code,
    acknowledged_at,
    updated_at
)
ON platform.outbox_events
TO prime_press_worker;

GRANT UPDATE (
    status,
    attempts,
    processed_at,
    last_error_code,
    updated_at
)
ON platform.inbox_events
TO prime_press_worker;

GRANT UPDATE (
    status,
    attempts,
    next_attempt_at,
    started_at,
    finished_at,
    lease_token,
    lease_expires_at,
    safe_error_code,
    result_reference,
    updated_at
)
ON platform.job_runs
TO prime_press_worker;

GRANT UPDATE (
    provider_name,
    provider_reference,
    status,
    attempts,
    next_attempt_at,
    lease_token,
    lease_expires_at,
    submitted_at,
    delivered_at,
    safe_error_code,
    updated_at
)
ON platform.notification_deliveries
TO prime_press_worker;

-- Preserve default-deny behavior.
-- No new runtime business mutation privileges.
-- No new DELETE or TRUNCATE privileges.
-- No ownership or role membership changes.
-- No additional database connections.
--
-- Terminal-state protection requires integrity triggers.
-- Credential rotation requires a separately authorized
-- and audited mutation pathway.
--
-- Application-specific grants must accompany the
-- corresponding authorized service implementation.
--
-- No application migration authorized by this draft.
