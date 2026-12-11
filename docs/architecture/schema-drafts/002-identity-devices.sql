-- Prime & Press
-- Module 01: Admin and System Settings
-- Batch B: Identity, authentication and devices
-- Status: DRAFT - DO NOT EXECUTE
-- Depends on 001-organization.sql

-- DB-04: Staff users

CREATE TABLE identity.users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,

    email VARCHAR(254) NOT NULL,
    normalized_email VARCHAR(254) NOT NULL,

    display_name VARCHAR(150) NOT NULL,
    phone VARCHAR(32),

    status VARCHAR(16) NOT NULL DEFAULT 'INVITED',

    auth_version INTEGER NOT NULL DEFAULT 1,
    version INTEGER NOT NULL DEFAULT 1,

    activated_at TIMESTAMPTZ,
    deactivated_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by UUID,

    CONSTRAINT users_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT users_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT users_company_email_unique
        UNIQUE (company_id, normalized_email),

    CONSTRAINT users_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT users_email_normalized
        CHECK (
            normalized_email = lower(btrim(email))
            AND length(normalized_email) > 0
        ),

    CONSTRAINT users_display_name_valid
        CHECK (length(btrim(display_name)) > 0),

    CONSTRAINT users_status_valid
        CHECK (
            status IN ('INVITED', 'ACTIVE', 'INACTIVE')
        ),

    CONSTRAINT users_auth_version_valid
        CHECK (auth_version > 0),

    CONSTRAINT users_version_valid
        CHECK (version > 0)
);

-- DB-05: User credentials

CREATE TABLE identity.user_credentials (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    user_id UUID NOT NULL,

    password_hash TEXT NOT NULL,

    password_changed_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by UUID,

    CONSTRAINT credentials_user_unique
        UNIQUE (user_id),

    CONSTRAINT credentials_user_scope_fk
        FOREIGN KEY (company_id, user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT credentials_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT credentials_argon2id_format
        CHECK (password_hash LIKE '$argon2id$%')
);

-- DB-06: Account invitations

CREATE TABLE identity.user_invitations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    user_id UUID NOT NULL,

    token_digest BYTEA NOT NULL,

    expires_at TIMESTAMPTZ NOT NULL,
    used_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by UUID,

    CONSTRAINT invitations_token_unique
        UNIQUE (token_digest),

    CONSTRAINT invitations_user_scope_fk
        FOREIGN KEY (company_id, user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT invitations_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT invitations_digest_length
        CHECK (octet_length(token_digest) = 32),

    CONSTRAINT invitations_expiry_valid
        CHECK (expires_at > created_at),

    CONSTRAINT invitations_used_time_valid
        CHECK (
            used_at IS NULL
            OR used_at BETWEEN created_at AND expires_at
        ),

    CONSTRAINT invitations_terminal_state_valid
        CHECK (used_at IS NULL OR revoked_at IS NULL)
);

-- DB-18: Registered devices

CREATE TABLE identity.devices (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    device_code VARCHAR(64) NOT NULL,
    name VARCHAR(150) NOT NULL,

    device_type VARCHAR(32) NOT NULL,

    status VARCHAR(16) NOT NULL DEFAULT 'PENDING',

    registered_at TIMESTAMPTZ,
    last_seen_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by UUID,

    CONSTRAINT devices_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT devices_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT devices_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT devices_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT devices_branch_id_unique
        UNIQUE (company_id, branch_id, id),

    CONSTRAINT devices_company_code_unique
        UNIQUE (company_id, device_code),

    CONSTRAINT devices_type_valid
        CHECK (
            device_type IN (
                'POS',
                'WAITER',
                'KDS',
                'KIOSK',
                'BRANCH_SERVER',
                'ADMIN_WORKSTATION'
            )
        ),

    CONSTRAINT devices_status_valid
        CHECK (
            status IN ('PENDING', 'ACTIVE', 'REVOKED')
        ),

    CONSTRAINT devices_branch_required
        CHECK (
            device_type = 'ADMIN_WORKSTATION'
            OR branch_id IS NOT NULL
        ),

    CONSTRAINT devices_revocation_valid
        CHECK (
            (status = 'REVOKED' AND revoked_at IS NOT NULL)
            OR
            (status <> 'REVOKED' AND revoked_at IS NULL)
        ),

    CONSTRAINT devices_activation_valid
        CHECK (
            status <> 'ACTIVE'
            OR registered_at IS NOT NULL
        ),

    CONSTRAINT devices_version_valid
        CHECK (version > 0)
);

-- DB-19: Local branch servers

CREATE TABLE identity.branch_servers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,
    device_id UUID NOT NULL,

    certificate_fingerprint BYTEA,

    status VARCHAR(16) NOT NULL DEFAULT 'PENDING',

    authority_epoch BIGINT NOT NULL DEFAULT 1,

    activated_at TIMESTAMPTZ,
    last_sync_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by UUID,

    CONSTRAINT branch_servers_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT branch_servers_device_scope_fk
        FOREIGN KEY (company_id, branch_id, device_id)
        REFERENCES identity.devices (company_id, branch_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT branch_servers_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT branch_servers_device_unique
        UNIQUE (device_id),

    CONSTRAINT branch_servers_certificate_unique
        UNIQUE (certificate_fingerprint),

    CONSTRAINT branch_servers_epoch_unique
        UNIQUE (company_id, branch_id, authority_epoch),

    CONSTRAINT branch_servers_status_valid
        CHECK (
            status IN (
                'PENDING',
                'ACTIVE',
                'INACTIVE',
                'REVOKED'
            )
        ),

    CONSTRAINT branch_servers_epoch_valid
        CHECK (authority_epoch > 0),

    CONSTRAINT branch_servers_fingerprint_valid
        CHECK (
            certificate_fingerprint IS NULL
            OR octet_length(certificate_fingerprint) = 32
        ),

    CONSTRAINT branch_servers_active_identity_valid
        CHECK (
            status <> 'ACTIVE'
            OR (
                certificate_fingerprint IS NOT NULL
                AND activated_at IS NOT NULL
            )
        ),

    CONSTRAINT branch_servers_revocation_valid
        CHECK (
            (status = 'REVOKED' AND revoked_at IS NOT NULL)
            OR
            (status <> 'REVOKED' AND revoked_at IS NULL)
        )
);

CREATE UNIQUE INDEX branch_servers_one_active_idx
    ON identity.branch_servers (company_id, branch_id)
    WHERE status = 'ACTIVE';

-- DB-07: Authentication sessions

CREATE TABLE identity.sessions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    user_id UUID NOT NULL,
    device_id UUID,

    family_id UUID NOT NULL DEFAULT gen_random_uuid(),

    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',

    auth_version INTEGER NOT NULL,

    authenticated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    mfa_verified_at TIMESTAMPTZ,

    expires_at TIMESTAMPTZ NOT NULL,
    last_seen_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,

    offline_authorized_until TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by UUID,

    CONSTRAINT sessions_user_scope_fk
        FOREIGN KEY (company_id, user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT sessions_device_scope_fk
        FOREIGN KEY (company_id, device_id)
        REFERENCES identity.devices (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT sessions_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT sessions_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT sessions_family_unique
        UNIQUE (family_id),

    CONSTRAINT sessions_status_valid
        CHECK (
            status IN (
                'ACTIVE',
                'EXPIRED',
                'REVOKED',
                'COMPROMISED'
            )
        ),

    CONSTRAINT sessions_expiry_valid
        CHECK (
            expires_at > authenticated_at
            AND expires_at <= authenticated_at + INTERVAL '168 hours'
        ),

    CONSTRAINT sessions_auth_version_valid
        CHECK (auth_version > 0),

    CONSTRAINT sessions_offline_limit
        CHECK (
            offline_authorized_until IS NULL
            OR (
                offline_authorized_until >= authenticated_at
                AND offline_authorized_until <=
                    authenticated_at + INTERVAL '12 hours'
                AND offline_authorized_until <= expires_at
            )
        ),

    CONSTRAINT sessions_revocation_valid
        CHECK (
            (
                status IN ('REVOKED', 'COMPROMISED')
                AND revoked_at IS NOT NULL
            )
            OR
            (
                status IN ('ACTIVE', 'EXPIRED')
                AND revoked_at IS NULL
            )
        )
);

-- DB-08: Rotating refresh tokens

CREATE TABLE identity.refresh_tokens (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    session_id UUID NOT NULL,

    token_digest BYTEA NOT NULL,

    parent_token_id UUID,

    expires_at TIMESTAMPTZ NOT NULL,
    consumed_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT refresh_tokens_digest_unique
        UNIQUE (token_digest),

    CONSTRAINT refresh_tokens_parent_unique
        UNIQUE (parent_token_id),

    CONSTRAINT refresh_tokens_scope_unique
        UNIQUE (company_id, session_id, id),

    CONSTRAINT refresh_tokens_session_scope_fk
        FOREIGN KEY (company_id, session_id)
        REFERENCES identity.sessions (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT refresh_tokens_parent_scope_fk
        FOREIGN KEY (
            company_id,
            session_id,
            parent_token_id
        )
        REFERENCES identity.refresh_tokens (
            company_id,
            session_id,
            id
        )
        ON DELETE RESTRICT,

    CONSTRAINT refresh_tokens_digest_length
        CHECK (octet_length(token_digest) = 32),

    CONSTRAINT refresh_tokens_expiry_valid
        CHECK (expires_at > created_at),

    CONSTRAINT refresh_tokens_not_self_parent
        CHECK (parent_token_id IS DISTINCT FROM id),

    CONSTRAINT refresh_tokens_consumption_valid
        CHECK (
            consumed_at IS NULL
            OR consumed_at BETWEEN created_at AND expires_at
        )
);

CREATE UNIQUE INDEX refresh_tokens_one_root_idx
    ON identity.refresh_tokens (session_id)
    WHERE parent_token_id IS NULL;

-- DB-09: Password reset tokens

CREATE TABLE identity.password_reset_tokens (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    user_id UUID NOT NULL,

    token_digest BYTEA NOT NULL,

    expires_at TIMESTAMPTZ NOT NULL,
    used_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by UUID,

    CONSTRAINT reset_tokens_digest_unique
        UNIQUE (token_digest),

    CONSTRAINT reset_tokens_user_scope_fk
        FOREIGN KEY (company_id, user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT reset_tokens_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT reset_tokens_digest_length
        CHECK (octet_length(token_digest) = 32),

    CONSTRAINT reset_tokens_expiry_valid
        CHECK (
            expires_at > created_at
            AND expires_at <= created_at + INTERVAL '15 minutes'
        ),

    CONSTRAINT reset_tokens_used_time_valid
        CHECK (
            used_at IS NULL
            OR used_at BETWEEN created_at AND expires_at
        ),

    CONSTRAINT reset_tokens_terminal_state_valid
        CHECK (used_at IS NULL OR revoked_at IS NULL)
);

-- DB-10: MFA authenticators

CREATE TABLE identity.mfa_authenticators (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    user_id UUID NOT NULL,

    authenticator_type VARCHAR(16) NOT NULL DEFAULT 'TOTP',

    encrypted_secret BYTEA NOT NULL,
    encryption_nonce BYTEA NOT NULL,
    encryption_tag BYTEA NOT NULL,

    key_version INTEGER NOT NULL,

    last_used_step BIGINT,

    status VARCHAR(16) NOT NULL DEFAULT 'PENDING',

    confirmed_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,
    created_by UUID,

    CONSTRAINT mfa_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT mfa_user_scope_fk
        FOREIGN KEY (company_id, user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT mfa_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT mfa_type_valid
        CHECK (authenticator_type = 'TOTP'),

    CONSTRAINT mfa_status_valid
        CHECK (
            status IN ('PENDING', 'ACTIVE', 'REVOKED')
        ),

    CONSTRAINT mfa_key_version_valid
        CHECK (key_version > 0),

    CONSTRAINT mfa_encryption_metadata_valid
        CHECK (
            octet_length(encrypted_secret) > 0
            AND octet_length(encryption_nonce) = 12
            AND octet_length(encryption_tag) = 16
        ),

    CONSTRAINT mfa_replay_step_valid
        CHECK (
            last_used_step IS NULL
            OR last_used_step >= 0
        ),

    CONSTRAINT mfa_confirmation_valid
        CHECK (
            status <> 'ACTIVE'
            OR confirmed_at IS NOT NULL
        ),

    CONSTRAINT mfa_revocation_valid
        CHECK (
            (status = 'REVOKED' AND revoked_at IS NOT NULL)
            OR
            (status <> 'REVOKED' AND revoked_at IS NULL)
        )
);

CREATE UNIQUE INDEX mfa_one_active_totp_idx
    ON identity.mfa_authenticators (user_id)
    WHERE status = 'ACTIVE';

-- DB-11: MFA recovery codes

CREATE TABLE identity.mfa_recovery_codes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    authenticator_id UUID NOT NULL,

    code_digest BYTEA NOT NULL,

    used_at TIMESTAMPTZ,
    revoked_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT recovery_codes_digest_unique
        UNIQUE (authenticator_id, code_digest),

    CONSTRAINT recovery_codes_authenticator_scope_fk
        FOREIGN KEY (company_id, authenticator_id)
        REFERENCES identity.mfa_authenticators (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT recovery_codes_digest_length
        CHECK (octet_length(code_digest) = 32),

    CONSTRAINT recovery_codes_terminal_state_valid
        CHECK (used_at IS NULL OR revoked_at IS NULL)
);

-- DB-12: Login attempts

CREATE TABLE identity.login_attempts (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    user_id UUID,

    identifier_digest BYTEA NOT NULL,
    protected_ip BYTEA,

    result VARCHAR(32) NOT NULL,

    request_id UUID,

    attempted_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT login_attempts_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT login_attempts_user_scope_fk
        FOREIGN KEY (company_id, user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT login_attempts_identifier_length
        CHECK (octet_length(identifier_digest) = 32),

    CONSTRAINT login_attempts_ip_length
        CHECK (
            protected_ip IS NULL
            OR octet_length(protected_ip) = 32
        ),

    CONSTRAINT login_attempts_result_valid
        CHECK (
            result IN (
                'SUCCESS',
                'INVALID_CREDENTIALS',
                'INACTIVE_ACCOUNT',
                'THROTTLED',
                'MFA_REQUIRED',
                'MFA_FAILED'
            )
        )
);

-- Authentication and device indexes

CREATE INDEX users_company_status_idx
    ON identity.users (company_id, status);

CREATE INDEX invitations_user_expiry_idx
    ON identity.user_invitations (user_id, expires_at);

CREATE INDEX devices_branch_status_idx
    ON identity.devices (company_id, branch_id, status);

CREATE INDEX sessions_user_status_expiry_idx
    ON identity.sessions (user_id, status, expires_at);

CREATE INDEX sessions_device_idx
    ON identity.sessions (device_id);

CREATE INDEX refresh_tokens_session_expiry_idx
    ON identity.refresh_tokens (session_id, expires_at);

CREATE INDEX reset_tokens_user_expiry_idx
    ON identity.password_reset_tokens (user_id, expires_at);

CREATE INDEX mfa_user_status_idx
    ON identity.mfa_authenticators (user_id, status);

CREATE INDEX login_attempts_identifier_time_idx
    ON identity.login_attempts (
        company_id,
        identifier_digest,
        attempted_at DESC
    );

CREATE INDEX login_attempts_user_time_idx
    ON identity.login_attempts (user_id, attempted_at DESC);

CREATE INDEX login_attempts_time_idx
    ON identity.login_attempts (attempted_at);

-- Deferred organization creator foreign keys

ALTER TABLE organization.companies
    ADD CONSTRAINT companies_creator_scope_fk
    FOREIGN KEY (id, created_by)
    REFERENCES identity.users (company_id, id)
    ON DELETE RESTRICT;

ALTER TABLE organization.brands
    ADD CONSTRAINT brands_creator_scope_fk
    FOREIGN KEY (company_id, created_by)
    REFERENCES identity.users (company_id, id)
    ON DELETE RESTRICT;

ALTER TABLE organization.branches
    ADD CONSTRAINT branches_creator_scope_fk
    FOREIGN KEY (company_id, created_by)
    REFERENCES identity.users (company_id, id)
    ON DELETE RESTRICT;

ALTER TABLE configuration.currencies
    ADD CONSTRAINT currencies_creator_fk
    FOREIGN KEY (created_by)
    REFERENCES identity.users (id)
    ON DELETE RESTRICT;

-- Mandatory service and final integrity requirements:
--
-- 1. Validate email addresses before normalization.
-- 2. Enforce approved password policy before hashing.
-- 3. Use cryptographically secure random token generation.
-- 4. Store token digests, never raw authentication tokens.
-- 5. Use keyed digests for protected identifiers and recovery codes.
-- 6. Store MFA encryption keys outside the database.
-- 7. Consume tokens and recovery codes atomically.
-- 8. Detect refresh token reuse and revoke the session family.
-- 9. Prevent refresh expiry beyond the parent session expiry.
-- 10. Reject expired sessions regardless of stored status.
-- 11. Revoke sessions after account deactivation.
-- 12. Invalidate authorization after privilege changes.
-- 13. Prevent reactivation of terminal authentication sessions.
-- 14. Validate branch server device type and active status.
-- 15. Allocate authority epochs monotonically under a branch lock.
-- 16. Reject stale authority epochs during synchronization.
-- 17. Enforce Redis-based authentication throttling.
-- 18. Apply bounded login attempt retention and cleanup.
-- 19. Restrict access to credential and MFA tables.
-- 20. Never expose internal authentication failure reasons publicly.
-- 21. Verify offline authorization and device identity.
-- 22. Prevent concurrent last Super Admin removal in Batch C.
-- 23. Enforce monotonic TOTP replay counters atomically.
-- 24. Use authenticated encryption with unique nonces per key.
-- 25. Finalize audit integration and runtime database grants.
-- 26. Validate request identifier compatibility with the existing API.
-- 27. Enforce state transitions and timestamp consistency.
--
-- No migrations or seed records executed in this draft.
