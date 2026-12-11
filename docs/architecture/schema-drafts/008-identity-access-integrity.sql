-- Prime & Press
-- Module 01: Identity and access integrity corrections
-- Status: DRAFT - DO NOT EXECUTE
-- Apply after initial schema definitions.

-- INT-B01: Account lifecycle consistency.

ALTER TABLE identity.users
    ADD CONSTRAINT users_lifecycle_valid
    CHECK (
        (
            status = 'INVITED'
            AND activated_at IS NULL
            AND deactivated_at IS NULL
        )
        OR (
            status = 'ACTIVE'
            AND activated_at IS NOT NULL
            AND deactivated_at IS NULL
        )
        OR (
            status = 'INACTIVE'
            AND deactivated_at IS NOT NULL
        )
    );

ALTER TABLE identity.users
    ADD CONSTRAINT users_lifecycle_times_valid
    CHECK (
        (activated_at IS NULL OR activated_at >= created_at)
        AND
        (deactivated_at IS NULL OR deactivated_at >= created_at)
        AND
        (
            activated_at IS NULL
            OR deactivated_at IS NULL
            OR deactivated_at >= activated_at
        )
    );

-- INT-B02: Invitation and reset-token consistency.

ALTER TABLE identity.user_invitations
    ADD CONSTRAINT invitations_revocation_time_valid
    CHECK (
        revoked_at IS NULL
        OR revoked_at >= created_at
    );

ALTER TABLE identity.password_reset_tokens
    ADD CONSTRAINT reset_tokens_revocation_time_valid
    CHECK (
        revoked_at IS NULL
        OR revoked_at >= created_at
    );

CREATE UNIQUE INDEX invitations_one_open_per_user_idx
    ON identity.user_invitations (user_id)
    WHERE used_at IS NULL AND revoked_at IS NULL;

CREATE UNIQUE INDEX reset_tokens_one_open_per_user_idx
    ON identity.password_reset_tokens (user_id)
    WHERE used_at IS NULL AND revoked_at IS NULL;

-- Expired open tokens must be revoked transactionally
-- before replacement. Expiration is checked at use time.

-- INT-B03: Session device binding and timestamps.

ALTER TABLE identity.sessions
    ADD CONSTRAINT sessions_offline_device_required
    CHECK (
        offline_authorized_until IS NULL
        OR device_id IS NOT NULL
    );

ALTER TABLE identity.sessions
    ADD CONSTRAINT sessions_mfa_time_valid
    CHECK (
        mfa_verified_at IS NULL
        OR (
            mfa_verified_at >= authenticated_at
            AND mfa_verified_at <= expires_at
        )
    );

ALTER TABLE identity.sessions
    ADD CONSTRAINT sessions_revocation_time_valid
    CHECK (
        revoked_at IS NULL
        OR revoked_at >= authenticated_at
    );

ALTER TABLE identity.sessions
    ADD CONSTRAINT sessions_last_seen_valid
    CHECK (
        last_seen_at IS NULL
        OR last_seen_at >= authenticated_at
    );

-- INT-B04: Refresh-token rotation integrity.

ALTER TABLE identity.refresh_tokens
    ADD CONSTRAINT refresh_tokens_revocation_time_valid
    CHECK (
        revoked_at IS NULL
        OR revoked_at >= created_at
    );

CREATE UNIQUE INDEX refresh_tokens_one_open_idx
    ON identity.refresh_tokens (session_id)
    WHERE consumed_at IS NULL AND revoked_at IS NULL;

-- Rotation must consume the parent before inserting
-- its replacement within the same transaction.
-- Session expiry and parent-chain integrity require
-- transactional validation.

-- INT-B05: MFA encryption and replay metadata.

CREATE UNIQUE INDEX mfa_key_nonce_unique_idx
    ON identity.mfa_authenticators (
        key_version,
        encryption_nonce
    );

ALTER TABLE identity.mfa_authenticators
    ADD CONSTRAINT mfa_lifecycle_times_valid
    CHECK (
        (confirmed_at IS NULL OR confirmed_at >= created_at)
        AND
        (revoked_at IS NULL OR revoked_at >= created_at)
        AND
        (
            confirmed_at IS NULL
            OR revoked_at IS NULL
            OR revoked_at >= confirmed_at
        )
    );

ALTER TABLE identity.mfa_recovery_codes
    ADD CONSTRAINT recovery_codes_times_valid
    CHECK (
        (used_at IS NULL OR used_at >= created_at)
        AND
        (revoked_at IS NULL OR revoked_at >= created_at)
    );

-- INT-B06: Device lifecycle integrity.

ALTER TABLE identity.devices
    ADD CONSTRAINT devices_lifecycle_times_valid
    CHECK (
        (registered_at IS NULL OR registered_at >= created_at)
        AND
        (revoked_at IS NULL OR revoked_at >= created_at)
        AND
        (
            registered_at IS NULL
            OR revoked_at IS NULL
            OR revoked_at >= registered_at
        )
    );

ALTER TABLE identity.branch_servers
    ADD CONSTRAINT branch_servers_lifecycle_times_valid
    CHECK (
        (activated_at IS NULL OR activated_at >= created_at)
        AND
        (revoked_at IS NULL OR revoked_at >= created_at)
        AND
        (
            activated_at IS NULL
            OR revoked_at IS NULL
            OR revoked_at >= activated_at
        )
    );

-- INT-B07: Role and permission identity-domain matching.

ALTER TABLE access.roles
    ADD CONSTRAINT roles_domain_scope_unique
    UNIQUE (company_id, id, identity_domain);

ALTER TABLE access.permissions
    ADD CONSTRAINT permissions_domain_id_unique
    UNIQUE (id, identity_domain);

ALTER TABLE access.role_permissions
    ADD COLUMN identity_domain VARCHAR(16)
        NOT NULL DEFAULT 'STAFF';

ALTER TABLE access.role_permissions
    ADD CONSTRAINT role_permissions_domain_valid
    CHECK (
        identity_domain IN ('STAFF', 'CUSTOMER')
    );

ALTER TABLE access.role_permissions
    ADD CONSTRAINT role_permissions_role_domain_fk
    FOREIGN KEY (company_id, role_id, identity_domain)
    REFERENCES access.roles (
        company_id, id, identity_domain
    )
    ON DELETE RESTRICT;

ALTER TABLE access.role_permissions
    ADD CONSTRAINT role_permissions_permission_domain_fk
    FOREIGN KEY (permission_id, identity_domain)
    REFERENCES access.permissions (id, identity_domain)
    ON DELETE RESTRICT;

-- INT-B08: Staff-only role assignments.

ALTER TABLE access.user_role_assignments
    ADD COLUMN identity_domain VARCHAR(16)
        NOT NULL DEFAULT 'STAFF';

ALTER TABLE access.user_role_assignments
    ADD CONSTRAINT user_roles_staff_domain_only
    CHECK (identity_domain = 'STAFF');

ALTER TABLE access.user_role_assignments
    ADD CONSTRAINT user_roles_identity_domain_fk
    FOREIGN KEY (company_id, role_id, identity_domain)
    REFERENCES access.roles (
        company_id, id, identity_domain
    )
    ON DELETE RESTRICT;

-- INT-B09: Exact branch membership reference.

ALTER TABLE access.user_branch_assignments
    ADD CONSTRAINT user_branch_membership_scope_unique
    UNIQUE (company_id, user_id, branch_id, id);

ALTER TABLE access.user_role_assignments
    ADD COLUMN branch_membership_id UUID;

ALTER TABLE access.user_role_assignments
    ADD CONSTRAINT user_roles_membership_required
    CHECK (
        (
            scope_type = 'COMPANY'
            AND branch_membership_id IS NULL
        )
        OR
        (
            scope_type = 'BRANCH'
            AND branch_membership_id IS NOT NULL
        )
    );

ALTER TABLE access.user_role_assignments
    ADD CONSTRAINT user_roles_membership_scope_fk
    FOREIGN KEY (
        company_id,
        user_id,
        branch_id,
        branch_membership_id
    )
    REFERENCES access.user_branch_assignments (
        company_id,
        user_id,
        branch_id,
        id
    )
    ON DELETE RESTRICT;

CREATE INDEX user_roles_membership_lookup_idx
    ON access.user_role_assignments (branch_membership_id)
    WHERE branch_membership_id IS NOT NULL;

-- Active membership must still be checked transactionally.
-- Historical revoked memberships remain referenced.

-- INT-B10: Super Admin role scope.

ALTER TABLE access.roles
    ADD CONSTRAINT roles_code_scope_unique
    UNIQUE (company_id, id, code);

ALTER TABLE access.user_role_assignments
    ADD COLUMN role_code VARCHAR(64) NOT NULL;

ALTER TABLE access.user_role_assignments
    ADD CONSTRAINT user_roles_code_scope_fk
    FOREIGN KEY (company_id, role_id, role_code)
    REFERENCES access.roles (company_id, id, code)
    ON DELETE RESTRICT;

ALTER TABLE access.user_role_assignments
    ADD CONSTRAINT user_roles_super_admin_company_scope
    CHECK (
        role_code <> 'SUPER_ADMIN'
        OR scope_type = 'COMPANY'
    );

-- INT-B11: Request identifier compatibility.
-- Use the same bounded storage type as audit events.
-- Middleware format and trust boundary still require review.

ALTER TABLE identity.login_attempts
    ALTER COLUMN request_id TYPE VARCHAR(128)
    USING request_id::TEXT;

-- Mandatory transactional implementation requirements:

-- AUTHINT-01: Lock the user during invitation activation,
-- password reset, deactivation and credential replacement.

-- AUTHINT-02: Atomically consume authentication tokens.

-- AUTHINT-03: Revoke expired open invitations and reset
-- tokens before creating replacements.

-- AUTHINT-04: Lock the session during refresh rotation.

-- AUTHINT-05: Persist family revocation after token reuse
-- detection even when the HTTP response rejects the request.

-- AUTHINT-06: Never extend refresh expiry beyond session expiry.

-- AUTHINT-07: Prevent terminal session reactivation.

-- AUTHINT-08: Verify active user, auth version and session
-- expiration before accepting protected requests.

-- AUTHINT-09: Require trusted registered devices for offline use.

-- AUTHINT-10: Offline renewal cannot extend the deadline
-- beyond the last successful central authorization.

-- AUTHINT-11: Enforce monotonic TOTP replay counters atomically.

-- AUTHINT-12: Never reuse an MFA encryption key and nonce pair.
-- Key versions must identify distinct keys globally.
-- Preserve encryption history and handle key rotation safely.

-- AUTHINT-13: Consume MFA recovery codes atomically.

-- AUTHINT-14: Validate branch server device type and status.

-- AUTHINT-15: Allocate authority epochs under a branch lock.

-- AUTHINT-16: Reject stale authority epochs.

-- AUTHINT-17: Revoke dependent branch roles when branch
-- membership is revoked, in the same transaction.

-- AUTHINT-18: Lock membership during branch role assignment.

-- AUTHINT-19: Serialize all mutations affecting the last
-- effective Super Admin using a company-level lock.

-- AUTHINT-20: Protect system role codes and classifications.

-- AUTHINT-21: Require independent approval for privileged grants,
-- except the controlled first administrator bootstrap.

-- AUTHINT-22: Prevent grants exceeding the grantor's authority.

-- AUTHINT-23: Increment affected authorization versions
-- transactionally and invalidate authorization caches.

-- AUTHINT-24: Never reactivate historical revoked assignments.

-- AUTHINT-25: Keep authentication throttling bounded and
-- fail securely when required security dependencies fail.

-- AUTHINT-26: Restrict direct database access to credentials,
-- MFA secrets, token digests and security event records.

-- AUTHINT-27: Validate actual state transitions and protect
-- immutable identifiers through controlled mutation pathways.

-- AUTHINT-28: Test concurrent role revocation, account
-- deactivation, refresh rotation and branch membership changes.

-- AUTHINT-29: Validate all security controls against real
-- PostgreSQL constraints and application integration tests.

-- AUTHINT-30: Treat request identifiers as untrusted metadata
-- unless generated or validated by trusted middleware.

-- No SQL execution authorized.
