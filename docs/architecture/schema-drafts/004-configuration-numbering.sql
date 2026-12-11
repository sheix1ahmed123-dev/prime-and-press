-- Prime & Press
-- Module 01: Admin and System Settings
-- Batch D: Configuration and document numbering
-- Status: DRAFT - DO NOT EXECUTE
-- Depends on Batches A, B and C.

-- DB-21: System settings

CREATE TABLE configuration.system_settings (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    setting_key VARCHAR(128) NOT NULL,
    value_json JSONB NOT NULL,

    description TEXT,

    is_system BOOLEAN NOT NULL DEFAULT FALSE,

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT system_settings_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT system_settings_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT system_settings_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT system_settings_key_format
        CHECK (
            setting_key ~ '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)*$'
        ),

    CONSTRAINT system_settings_value_size
        CHECK (
            octet_length(value_json::TEXT) <= 16384
        ),

    CONSTRAINT system_settings_version_valid
        CHECK (version > 0)
);

CREATE UNIQUE INDEX system_settings_company_unique_idx
    ON configuration.system_settings (
        company_id,
        setting_key
    )
    WHERE branch_id IS NULL;

CREATE UNIQUE INDEX system_settings_branch_unique_idx
    ON configuration.system_settings (
        company_id,
        branch_id,
        setting_key
    )
    WHERE branch_id IS NOT NULL;

-- DB-22: Tax groups

CREATE TABLE configuration.tax_groups (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,

    code VARCHAR(64) NOT NULL,
    name VARCHAR(150) NOT NULL,
    description TEXT,

    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT tax_groups_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT tax_groups_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT tax_groups_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT tax_groups_company_code_unique
        UNIQUE (company_id, code),

    CONSTRAINT tax_groups_code_format
        CHECK (code ~ '^[A-Z][A-Z0-9_]{1,63}$'),

    CONSTRAINT tax_groups_name_valid
        CHECK (length(btrim(name)) > 0),

    CONSTRAINT tax_groups_status_valid
        CHECK (status IN ('ACTIVE', 'INACTIVE')),

    CONSTRAINT tax_groups_version_valid
        CHECK (version > 0)
);

-- DB-23: Versioned tax rules

CREATE TABLE configuration.tax_rules (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,
    tax_group_id UUID NOT NULL,

    tax_code VARCHAR(64) NOT NULL,

    jurisdiction VARCHAR(128) NOT NULL,

    rate NUMERIC(9,6) NOT NULL,

    calculation_mode VARCHAR(16) NOT NULL,

    effective_from TIMESTAMPTZ NOT NULL,
    effective_to TIMESTAMPTZ,

    verification_status VARCHAR(24)
        NOT NULL DEFAULT 'UNVERIFIED',

    verified_by UUID,
    verified_at TIMESTAMPTZ,

    source_reference TEXT,

    status VARCHAR(16) NOT NULL DEFAULT 'DRAFT',

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT tax_rules_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT tax_rules_group_scope_fk
        FOREIGN KEY (company_id, tax_group_id)
        REFERENCES configuration.tax_groups (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT tax_rules_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT tax_rules_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT tax_rules_verifier_scope_fk
        FOREIGN KEY (company_id, verified_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT tax_rules_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT tax_rules_code_format
        CHECK (tax_code ~ '^[A-Z][A-Z0-9_]{1,63}$'),

    CONSTRAINT tax_rules_rate_valid
        CHECK (rate BETWEEN 0 AND 1),

    CONSTRAINT tax_rules_calculation_mode_valid
        CHECK (
            calculation_mode IN (
                'INCLUSIVE',
                'EXCLUSIVE'
            )
        ),

    CONSTRAINT tax_rules_effective_period_valid
        CHECK (
            effective_to IS NULL
            OR effective_to > effective_from
        ),

    CONSTRAINT tax_rules_jurisdiction_valid
        CHECK (length(btrim(jurisdiction)) > 0),

    CONSTRAINT tax_rules_status_valid
        CHECK (
            status IN (
                'DRAFT',
                'ACTIVE',
                'RETIRED'
            )
        ),

    CONSTRAINT tax_rules_verification_status_valid
        CHECK (
            verification_status IN (
                'UNVERIFIED',
                'VERIFIED'
            )
        ),

    CONSTRAINT tax_rules_verification_metadata_valid
        CHECK (
            (
                verification_status = 'UNVERIFIED'
                AND verified_by IS NULL
                AND verified_at IS NULL
            )
            OR
            (
                verification_status = 'VERIFIED'
                AND verified_by IS NOT NULL
                AND verified_at IS NOT NULL
                AND source_reference IS NOT NULL
                AND length(btrim(source_reference)) > 0
            )
        ),

    CONSTRAINT tax_rules_active_requires_verification
        CHECK (
            status <> 'ACTIVE'
            OR verification_status = 'VERIFIED'
        ),

    CONSTRAINT tax_rules_retired_period_valid
        CHECK (
            status <> 'RETIRED'
            OR effective_to IS NOT NULL
        ),

    CONSTRAINT tax_rules_version_valid
        CHECK (version > 0)
);

CREATE UNIQUE INDEX tax_rules_company_version_unique_idx
    ON configuration.tax_rules (
        company_id,
        tax_group_id,
        tax_code,
        version
    )
    WHERE branch_id IS NULL;

CREATE UNIQUE INDEX tax_rules_branch_version_unique_idx
    ON configuration.tax_rules (
        company_id,
        branch_id,
        tax_group_id,
        tax_code,
        version
    )
    WHERE branch_id IS NOT NULL;

CREATE INDEX tax_rules_effective_lookup_idx
    ON configuration.tax_rules (
        company_id,
        tax_group_id,
        branch_id,
        effective_from,
        effective_to
    );

-- DB-24: Feature flags

CREATE TABLE configuration.feature_flags (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    feature_key VARCHAR(128) NOT NULL,

    enabled BOOLEAN NOT NULL DEFAULT FALSE,

    description TEXT,

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT feature_flags_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT feature_flags_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT feature_flags_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT feature_flags_key_format
        CHECK (
            feature_key ~ '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)*$'
        ),

    CONSTRAINT feature_flags_version_valid
        CHECK (version > 0)
);

CREATE UNIQUE INDEX feature_flags_company_unique_idx
    ON configuration.feature_flags (
        company_id,
        feature_key
    )
    WHERE branch_id IS NULL;

CREATE UNIQUE INDEX feature_flags_branch_unique_idx
    ON configuration.feature_flags (
        company_id,
        branch_id,
        feature_key
    )
    WHERE branch_id IS NOT NULL;

-- DB-25: Document numbering sequences

CREATE TABLE configuration.document_sequences (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,

    document_type VARCHAR(32) NOT NULL,
    series VARCHAR(64) NOT NULL,

    prefix VARCHAR(32) NOT NULL,

    number_width SMALLINT NOT NULL DEFAULT 6,

    next_number BIGINT NOT NULL DEFAULT 1,

    is_fiscal BOOLEAN NOT NULL DEFAULT FALSE,

    offline_allowed BOOLEAN NOT NULL DEFAULT FALSE,

    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT document_sequences_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT document_sequences_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT document_sequences_scope_id_unique
        UNIQUE (company_id, branch_id, id),

    CONSTRAINT document_sequences_series_unique
        UNIQUE (
            company_id,
            branch_id,
            document_type,
            series
        ),

    CONSTRAINT document_sequences_type_format
        CHECK (
            document_type ~ '^[A-Z][A-Z0-9_]{1,31}$'
        ),

    CONSTRAINT document_sequences_series_format
        CHECK (
            series ~ '^[A-Z0-9_-]{1,64}$'
        ),

    CONSTRAINT document_sequences_prefix_format
        CHECK (
            prefix ~ '^[A-Z0-9_-]{0,32}$'
        ),

    CONSTRAINT document_sequences_width_valid
        CHECK (number_width BETWEEN 1 AND 18),

    CONSTRAINT document_sequences_counter_valid
        CHECK (next_number > 0),

    CONSTRAINT document_sequences_status_valid
        CHECK (status IN ('ACTIVE', 'INACTIVE')),

    CONSTRAINT document_sequences_version_valid
        CHECK (version > 0)
);

-- DB-26: Reserved offline numbering ranges

CREATE TABLE configuration.sequence_reservations (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,

    sequence_id UUID NOT NULL,
    device_id UUID NOT NULL,

    range_start BIGINT NOT NULL,
    range_end BIGINT NOT NULL,

    next_number BIGINT NOT NULL,

    authority_epoch BIGINT NOT NULL,

    status VARCHAR(16) NOT NULL DEFAULT 'ACTIVE',

    reserved_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    expires_at TIMESTAMPTZ,

    closed_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT sequence_reservations_sequence_scope_fk
        FOREIGN KEY (
            company_id,
            branch_id,
            sequence_id
        )
        REFERENCES configuration.document_sequences (
            company_id,
            branch_id,
            id
        )
        ON DELETE RESTRICT,

    CONSTRAINT sequence_reservations_device_scope_fk
        FOREIGN KEY (
            company_id,
            branch_id,
            device_id
        )
        REFERENCES identity.devices (
            company_id,
            branch_id,
            id
        )
        ON DELETE RESTRICT,

    CONSTRAINT sequence_reservations_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT sequence_reservations_scope_unique
        UNIQUE (
            company_id,
            branch_id,
            sequence_id,
            id
        ),

    CONSTRAINT sequence_reservations_range_valid
        CHECK (
            range_start > 0
            AND range_end >= range_start
            AND range_end < 9223372036854775807
        ),

    CONSTRAINT sequence_reservations_counter_valid
        CHECK (
            next_number >= range_start
            AND next_number - 1 <= range_end
        ),

    CONSTRAINT sequence_reservations_epoch_valid
        CHECK (authority_epoch > 0),

    CONSTRAINT sequence_reservations_status_valid
        CHECK (
            status IN (
                'ACTIVE',
                'EXHAUSTED',
                'EXPIRED',
                'REVOKED'
            )
        ),

    CONSTRAINT sequence_reservations_expiry_valid
        CHECK (
            expires_at IS NULL
            OR expires_at > reserved_at
        ),

    CONSTRAINT sequence_reservations_closed_valid
        CHECK (
            (
                status = 'ACTIVE'
                AND closed_at IS NULL
            )
            OR
            (
                status <> 'ACTIVE'
                AND closed_at IS NOT NULL
                AND closed_at >= reserved_at
            )
        ),

    CONSTRAINT sequence_reservations_exhausted_valid
        CHECK (
            status <> 'EXHAUSTED'
            OR next_number - 1 = range_end
        )
);

CREATE INDEX sequence_reservations_lookup_idx
    ON configuration.sequence_reservations (
        sequence_id,
        range_start,
        range_end
    );

CREATE INDEX sequence_reservations_device_status_idx
    ON configuration.sequence_reservations (
        device_id,
        status
    );

-- DB-27: Issued document numbers

CREATE TABLE configuration.issued_document_numbers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID NOT NULL,

    sequence_id UUID NOT NULL,
    reservation_id UUID,
    device_id UUID,

    number_value BIGINT NOT NULL,
    document_number VARCHAR(128) NOT NULL,

    resource_type VARCHAR(64) NOT NULL,
    resource_id UUID NOT NULL,

    status VARCHAR(16) NOT NULL DEFAULT 'ISSUED',

    issued_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    voided_at TIMESTAMPTZ,
    voided_by UUID,
    void_reason TEXT,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT issued_numbers_sequence_scope_fk
        FOREIGN KEY (
            company_id,
            branch_id,
            sequence_id
        )
        REFERENCES configuration.document_sequences (
            company_id,
            branch_id,
            id
        )
        ON DELETE RESTRICT,

    CONSTRAINT issued_numbers_reservation_scope_fk
        FOREIGN KEY (
            company_id,
            branch_id,
            sequence_id,
            reservation_id
        )
        REFERENCES configuration.sequence_reservations (
            company_id,
            branch_id,
            sequence_id,
            id
        )
        ON DELETE RESTRICT,

    CONSTRAINT issued_numbers_device_scope_fk
        FOREIGN KEY (
            company_id,
            branch_id,
            device_id
        )
        REFERENCES identity.devices (
            company_id,
            branch_id,
            id
        )
        ON DELETE RESTRICT,

    CONSTRAINT issued_numbers_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT issued_numbers_void_actor_scope_fk
        FOREIGN KEY (company_id, voided_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT issued_numbers_counter_unique
        UNIQUE (sequence_id, number_value),

    CONSTRAINT issued_numbers_display_unique
        UNIQUE (sequence_id, document_number),

    CONSTRAINT issued_numbers_resource_unique
        UNIQUE (
            sequence_id,
            resource_type,
            resource_id
        ),

    CONSTRAINT issued_numbers_value_valid
        CHECK (number_value > 0),

    CONSTRAINT issued_numbers_display_valid
        CHECK (length(btrim(document_number)) > 0),

    CONSTRAINT issued_numbers_resource_type_valid
        CHECK (
            resource_type ~ '^[a-z][a-z0-9_]{1,63}$'
        ),

    CONSTRAINT issued_numbers_status_valid
        CHECK (status IN ('ISSUED', 'VOIDED')),

    CONSTRAINT issued_numbers_reservation_device_valid
        CHECK (
            reservation_id IS NULL
            OR device_id IS NOT NULL
        ),

    CONSTRAINT issued_numbers_void_metadata_valid
        CHECK (
            (
                status = 'ISSUED'
                AND voided_at IS NULL
                AND voided_by IS NULL
                AND void_reason IS NULL
            )
            OR
            (
                status = 'VOIDED'
                AND voided_at IS NOT NULL
                AND voided_by IS NOT NULL
                AND voided_at >= issued_at
                AND void_reason IS NOT NULL
                AND length(btrim(void_reason)) > 0
            )
        )
);

CREATE INDEX issued_numbers_branch_time_idx
    ON configuration.issued_document_numbers (
        company_id,
        branch_id,
        issued_at DESC
    );

CREATE INDEX issued_numbers_resource_idx
    ON configuration.issued_document_numbers (
        company_id,
        resource_type,
        resource_id
    );

CREATE INDEX issued_numbers_reservation_idx
    ON configuration.issued_document_numbers (
        reservation_id
    );

-- Mandatory configuration and numbering requirements:
--
-- CFG-01: Validate every setting against an approved
-- typed configuration registry.
--
-- CFG-02: Reject unknown configuration keys.
--
-- CFG-03: Never store credentials or encryption keys
-- in ordinary system settings.
--
-- CFG-04: Branch overrides cannot weaken mandatory
-- security controls.
--
-- CFG-05: Require optimistic version checking.
--
-- CFG-06: Audit configuration changes.
--
-- CFG-07: Invalidate affected configuration caches.
--
-- CFG-08: Feature flags cannot bypass authorization.
--
-- CFG-09: Unimplemented features remain disabled.
--
-- CFG-10: Missing tax configuration must not silently
-- become a zero tax rate.
--
-- CFG-11: Tax rates use fractional representation.
-- Example: 0.15 means 15 percent.
--
-- CFG-12: Tax activation requires verified rules
-- and appropriate authorization.
--
-- CFG-13: Preserve historical tax rule versions.
--
-- CFG-14: Prevent overlapping effective periods
-- for published tax rules within the same scope.
-- Final exclusion constraints or equivalent
-- transactional enforcement required.
--
-- CFG-15: Define deterministic company defaults
-- and branch-specific tax override resolution.
--
-- CFG-16: Snapshot applicable taxes onto sale records
-- when the selling modules are implemented.
--
-- CFG-17: Use exact decimal and integer arithmetic.
--
-- CFG-18: Allocate document numbers transactionally
-- under the document sequence row lock.
--
-- CFG-19: Never decrease the allocated sequence
-- high-water mark.
--
-- CFG-20: Never reuse an issued or reserved number.
--
-- CFG-21: Prevent overlapping reservation ranges
-- including historical and revoked reservations.
--
-- CFG-22: Validate issued numbers against the
-- reservation range and authorized device.
--
-- CFG-23: Verify current branch authority epoch
-- before accepting offline allocations.
--
-- CFG-24: Preserve voided document numbers.
--
-- CFG-25: Fiscal offline numbering requires
-- verified applicable regulatory requirements.
--
-- CFG-26: Do not silently truncate counters
-- when configured display width is exceeded.
--
-- CFG-27: Prevent duplicate rendered fiscal
-- identifiers across applicable fiscal series.
--
-- CFG-28: Prevent deletion or mutation of
-- historical numbering identity fields.
--
-- CFG-29: Validate resource references against
-- the owning business module.
--
-- CFG-30: Finalize database-level exclusion
-- constraints, protected state transitions,
-- audit integration and runtime grants.
--
-- No migrations or seed records executed.
