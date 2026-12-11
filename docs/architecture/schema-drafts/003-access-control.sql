-- Prime & Press
-- Module 01: Admin and System Settings
-- Batch C: Roles and permissions
-- Status: DRAFT - DO NOT EXECUTE
-- Depends on 001-organization.sql
-- Depends on 002-identity-devices.sql

-- DB-13: Roles

CREATE TABLE access.roles (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,

    code VARCHAR(64) NOT NULL,
    name VARCHAR(100) NOT NULL,
    description TEXT,

    identity_domain VARCHAR(16)
        NOT NULL DEFAULT 'STAFF',

    is_system BOOLEAN NOT NULL DEFAULT FALSE,
    is_privileged BOOLEAN NOT NULL DEFAULT FALSE,

    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT roles_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT roles_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT roles_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT roles_company_code_unique
        UNIQUE (company_id, code),

    CONSTRAINT roles_code_format
        CHECK (code ~ '^[A-Z][A-Z0-9_]{1,63}$'),

    CONSTRAINT roles_name_not_blank
        CHECK (length(btrim(name)) > 0),

    CONSTRAINT roles_identity_domain_valid
        CHECK (
            identity_domain IN ('STAFF', 'CUSTOMER')
        ),

    CONSTRAINT roles_status_valid
        CHECK (
            status IN ('ACTIVE', 'INACTIVE')
        ),

    CONSTRAINT roles_version_valid
        CHECK (version > 0),

    CONSTRAINT roles_customer_not_privileged
        CHECK (
            identity_domain <> 'CUSTOMER'
            OR is_privileged = FALSE
        ),

    CONSTRAINT roles_super_admin_protected
        CHECK (
            code <> 'SUPER_ADMIN'
            OR (
                is_system = TRUE
                AND is_privileged = TRUE
                AND identity_domain = 'STAFF'
                AND status = 'ACTIVE'
            )
        )
);

-- DB-14: Granular permission catalog

CREATE TABLE access.permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    code VARCHAR(128) NOT NULL,

    module_code SMALLINT NOT NULL,

    name VARCHAR(150) NOT NULL,
    description TEXT,

    identity_domain VARCHAR(16)
        NOT NULL DEFAULT 'STAFF',

    is_sensitive BOOLEAN NOT NULL DEFAULT FALSE,

    requires_approval BOOLEAN NOT NULL DEFAULT FALSE,

    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT permissions_code_unique
        UNIQUE (code),

    CONSTRAINT permissions_creator_fk
        FOREIGN KEY (created_by)
        REFERENCES identity.users (id)
        ON DELETE RESTRICT,

    CONSTRAINT permissions_code_format
        CHECK (
            code ~ '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$'
        ),

    CONSTRAINT permissions_module_valid
        CHECK (module_code BETWEEN 1 AND 30),

    CONSTRAINT permissions_name_not_blank
        CHECK (length(btrim(name)) > 0),

    CONSTRAINT permissions_domain_valid
        CHECK (
            identity_domain IN ('STAFF', 'CUSTOMER')
        ),

    CONSTRAINT permissions_status_valid
        CHECK (
            status IN ('ACTIVE', 'INACTIVE')
        ),

    CONSTRAINT permissions_approval_sensitive
        CHECK (
            requires_approval = FALSE
            OR is_sensitive = TRUE
        )
);

-- DB-15: Role permission mappings

CREATE TABLE access.role_permissions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    role_id UUID NOT NULL,
    permission_id UUID NOT NULL,

    granted_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    revoked_at TIMESTAMPTZ,
    revoked_by UUID,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT role_permissions_role_scope_fk
        FOREIGN KEY (company_id, role_id)
        REFERENCES access.roles (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT role_permissions_permission_fk
        FOREIGN KEY (permission_id)
        REFERENCES access.permissions (id)
        ON DELETE RESTRICT,

    CONSTRAINT role_permissions_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT role_permissions_revoker_scope_fk
        FOREIGN KEY (company_id, revoked_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT role_permissions_revocation_valid
        CHECK (
            (
                revoked_at IS NULL
                AND revoked_by IS NULL
            )
            OR
            (
                revoked_at IS NOT NULL
                AND revoked_by IS NOT NULL
                AND revoked_at >= granted_at
            )
        )
);

CREATE UNIQUE INDEX role_permissions_active_unique_idx
    ON access.role_permissions (role_id, permission_id)
    WHERE revoked_at IS NULL;

-- DB-17: Authorized branch assignments

CREATE TABLE access.user_branch_assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    user_id UUID NOT NULL,
    branch_id UUID NOT NULL,

    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',

    assigned_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    revoked_at TIMESTAMPTZ,
    revoked_by UUID,

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT user_branch_user_scope_fk
        FOREIGN KEY (company_id, user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT user_branch_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT user_branch_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT user_branch_revoker_scope_fk
        FOREIGN KEY (company_id, revoked_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT user_branch_status_valid
        CHECK (
            status IN ('ACTIVE', 'REVOKED')
        ),

    CONSTRAINT user_branch_version_valid
        CHECK (version > 0),

    CONSTRAINT user_branch_revocation_valid
        CHECK (
            (
                status = 'ACTIVE'
                AND revoked_at IS NULL
                AND revoked_by IS NULL
            )
            OR
            (
                status = 'REVOKED'
                AND revoked_at IS NOT NULL
                AND revoked_by IS NOT NULL
                AND revoked_at >= assigned_at
            )
        )
);

CREATE UNIQUE INDEX user_branch_active_unique_idx
    ON access.user_branch_assignments (
        company_id,
        user_id,
        branch_id
    )
    WHERE status = 'ACTIVE';

-- DB-16: Scoped role assignments

CREATE TABLE access.user_role_assignments (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    user_id UUID NOT NULL,
    role_id UUID NOT NULL,

    branch_id UUID,

    scope_type VARCHAR(16) NOT NULL,

    granted_by UUID,
    approval_request_id UUID,

    granted_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    revoked_at TIMESTAMPTZ,
    revoked_by UUID,

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT user_roles_user_scope_fk
        FOREIGN KEY (company_id, user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT user_roles_role_scope_fk
        FOREIGN KEY (company_id, role_id)
        REFERENCES access.roles (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT user_roles_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT user_roles_grantor_scope_fk
        FOREIGN KEY (company_id, granted_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT user_roles_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT user_roles_revoker_scope_fk
        FOREIGN KEY (company_id, revoked_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT user_roles_scope_type_valid
        CHECK (
            scope_type IN ('COMPANY', 'BRANCH')
        ),

    CONSTRAINT user_roles_scope_consistent
        CHECK (
            (
                scope_type = 'COMPANY'
                AND branch_id IS NULL
            )
            OR
            (
                scope_type = 'BRANCH'
                AND branch_id IS NOT NULL
            )
        ),

    CONSTRAINT user_roles_version_valid
        CHECK (version > 0),

    CONSTRAINT user_roles_revocation_valid
        CHECK (
            (
                revoked_at IS NULL
                AND revoked_by IS NULL
            )
            OR
            (
                revoked_at IS NOT NULL
                AND revoked_by IS NOT NULL
                AND revoked_at >= granted_at
            )
        )
);

-- Prevent duplicate company-wide role assignments.
-- A NULL branch_id must not bypass uniqueness.

CREATE UNIQUE INDEX user_roles_company_active_unique_idx
    ON access.user_role_assignments (
        company_id,
        user_id,
        role_id
    )
    WHERE scope_type = 'COMPANY'
    AND revoked_at IS NULL;

-- Prevent duplicate branch-specific role assignments.

CREATE UNIQUE INDEX user_roles_branch_active_unique_idx
    ON access.user_role_assignments (
        company_id,
        user_id,
        role_id,
        branch_id
    )
    WHERE scope_type = 'BRANCH'
    AND revoked_at IS NULL;

-- Authorization query indexes

CREATE INDEX roles_company_status_idx
    ON access.roles (company_id, status);

CREATE INDEX permissions_module_status_idx
    ON access.permissions (module_code, status);

CREATE INDEX role_permissions_permission_idx
    ON access.role_permissions (permission_id);

CREATE INDEX user_roles_effective_access_idx
    ON access.user_role_assignments (
        company_id,
        user_id,
        branch_id,
        role_id
    )
    WHERE revoked_at IS NULL;

CREATE INDEX user_roles_role_idx
    ON access.user_role_assignments (role_id);

CREATE INDEX user_roles_branch_idx
    ON access.user_role_assignments (branch_id);

CREATE INDEX user_branch_branch_status_idx
    ON access.user_branch_assignments (
        company_id,
        branch_id,
        status
    );

-- Mandatory authorization requirements:
--
-- RBAC-01: Default deny.
--
-- RBAC-02: Validate active user and session.
--
-- RBAC-03: Validate active role and permission.
--
-- RBAC-04: Validate company scope.
--
-- RBAC-05: Branch-scoped roles require active
-- user_branch_assignments membership.
--
-- RBAC-06: Company-wide roles do not automatically
-- grant unrestricted resource access.
--
-- RBAC-07: Customer roles cannot be assigned to
-- staff identities.
--
-- RBAC-08: Role and permission identity domains
-- must match.
--
-- RBAC-09: Prevent granting permissions beyond
-- the grantor's authorized permission and scope.
--
-- RBAC-10: Sensitive assignments require an
-- independent approved request.
--
-- RBAC-11: Prevent self-approval.
--
-- RBAC-12: Protect system role identifiers,
-- privileged classification and required permissions.
--
-- RBAC-13: SUPER_ADMIN requires company scope.
--
-- RBAC-14: Prevent removal of the last effective
-- active Super Admin.
--
-- RBAC-15: Serialize all operations affecting the
-- last Super Admin invariant using the same
-- company-level transaction lock.
--
-- RBAC-16: Increment affected authorization versions
-- transactionally when access changes.
--
-- RBAC-17: Invalidate authorization caches and
-- revoke affected sessions as required.
--
-- RBAC-18: Preserve historical assignments.
-- Revocation replaces ordinary deletion.
--
-- RBAC-19: Audit all role, permission and branch
-- assignment changes.
--
-- RBAC-20: First administrator bootstrap is the
-- only controlled initial privileged assignment
-- without an existing independent approver.
--
-- RBAC-21: Add the scoped approval_request_id
-- foreign key after Batch E.
--
-- RBAC-22: Apply runtime database grants and
-- protected mutation pathways during final review.
--
-- RBAC-23: Prevent changing immutable identifiers
-- or reactivating historical revoked assignments.
--
-- RBAC-24: Resource-specific authorization remains
-- mandatory for tables, stations, shifts, terminals
-- and employee-owned records in future modules.
--
-- RBAC-25: Cache failures must never grant access.
--
-- RBAC-26: Validate branch status and role scope
-- during every applicable protected operation.
--
-- These requirements need service implementations,
-- additional integrity constraints and tests.
--
-- No migrations or seed records executed.
