-- Prime & Press
-- Module 01: Admin and System Settings
-- Batch G: File storage, backup and recovery
-- Status: DRAFT - DO NOT EXECUTE
-- Depends on Batches A through F.

-- DB-38: Stored file metadata

CREATE TABLE platform.stored_files (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    uploaded_by UUID,

    storage_provider VARCHAR(32) NOT NULL,
    storage_key VARCHAR(512) NOT NULL,

    original_name VARCHAR(255) NOT NULL,
    mime_type VARCHAR(128) NOT NULL,

    size_bytes BIGINT NOT NULL,

    checksum_sha256 BYTEA NOT NULL,

    purpose VARCHAR(64) NOT NULL,

    classification VARCHAR(24)
        NOT NULL DEFAULT 'PRIVATE',

    encryption_key_reference VARCHAR(255),

    status VARCHAR(24)
        NOT NULL DEFAULT 'PENDING',

    scanned_at TIMESTAMPTZ,

    available_at TIMESTAMPTZ,
    deleted_at TIMESTAMPTZ,

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT stored_files_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT stored_files_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT stored_files_uploader_scope_fk
        FOREIGN KEY (company_id, uploaded_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT stored_files_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT stored_files_storage_key_unique
        UNIQUE (storage_provider, storage_key),

    CONSTRAINT stored_files_size_valid
        CHECK (size_bytes > 0),

    CONSTRAINT stored_files_checksum_valid
        CHECK (octet_length(checksum_sha256) = 32),

    CONSTRAINT stored_files_name_valid
        CHECK (length(btrim(original_name)) > 0),

    CONSTRAINT stored_files_key_valid
        CHECK (length(btrim(storage_key)) > 0),

    CONSTRAINT stored_files_classification_valid
        CHECK (
            classification IN (
                'PUBLIC',
                'INTERNAL',
                'PRIVATE',
                'RESTRICTED'
            )
        ),

    CONSTRAINT stored_files_status_valid
        CHECK (
            status IN (
                'PENDING',
                'QUARANTINED',
                'AVAILABLE',
                'REJECTED',
                'DELETED'
            )
        ),

    CONSTRAINT stored_files_available_valid
        CHECK (
            status <> 'AVAILABLE'
            OR (
                available_at IS NOT NULL
                AND scanned_at IS NOT NULL
            )
        ),

    CONSTRAINT stored_files_deleted_valid
        CHECK (
            (status = 'DELETED' AND deleted_at IS NOT NULL)
            OR
            (status <> 'DELETED' AND deleted_at IS NULL)
        ),

    CONSTRAINT stored_files_version_valid
        CHECK (version > 0)
);

CREATE INDEX stored_files_company_purpose_idx
    ON platform.stored_files (
        company_id,
        purpose,
        status,
        created_at DESC
    );

CREATE INDEX stored_files_branch_idx
    ON platform.stored_files (
        company_id,
        branch_id,
        status
    );

CREATE INDEX stored_files_pending_idx
    ON platform.stored_files (created_at)
    WHERE status IN ('PENDING', 'QUARANTINED');

-- DB-39: File access grants

CREATE TABLE platform.file_access_grants (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,

    file_id UUID NOT NULL,
    user_id UUID NOT NULL,

    permission_type VARCHAR(16) NOT NULL,

    granted_by UUID NOT NULL,

    granted_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    expires_at TIMESTAMPTZ NOT NULL,

    revoked_at TIMESTAMPTZ,
    revoked_by UUID,

    reason TEXT NOT NULL,

    CONSTRAINT file_grants_file_scope_fk
        FOREIGN KEY (company_id, file_id)
        REFERENCES platform.stored_files (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT file_grants_user_scope_fk
        FOREIGN KEY (company_id, user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT file_grants_grantor_scope_fk
        FOREIGN KEY (company_id, granted_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT file_grants_revoker_scope_fk
        FOREIGN KEY (company_id, revoked_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT file_grants_permission_valid
        CHECK (
            permission_type IN ('READ', 'DOWNLOAD')
        ),

    CONSTRAINT file_grants_expiry_valid
        CHECK (expires_at > granted_at),

    CONSTRAINT file_grants_reason_valid
        CHECK (
            length(btrim(reason)) > 0
            AND octet_length(reason) <= 2048
        ),

    CONSTRAINT file_grants_revocation_valid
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

CREATE UNIQUE INDEX file_grants_active_unique_idx
    ON platform.file_access_grants (
        file_id,
        user_id,
        permission_type
    )
    WHERE revoked_at IS NULL;

CREATE INDEX file_grants_user_lookup_idx
    ON platform.file_access_grants (
        company_id,
        user_id,
        expires_at
    )
    WHERE revoked_at IS NULL;

-- DB-40: Backup execution records

CREATE TABLE platform.backup_jobs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    requested_by UUID,

    backup_type VARCHAR(24) NOT NULL,
    target_scope VARCHAR(16) NOT NULL,

    source_instance_id UUID NOT NULL,

    trigger_type VARCHAR(16) NOT NULL,

    status VARCHAR(24)
        NOT NULL DEFAULT 'QUEUED',

    storage_provider VARCHAR(32),
    storage_reference VARCHAR(512),

    manifest_reference VARCHAR(512),

    checksum_sha256 BYTEA,

    size_bytes BIGINT,

    is_encrypted BOOLEAN NOT NULL DEFAULT FALSE,
    encryption_key_reference VARCHAR(255),

    is_offsite BOOLEAN NOT NULL DEFAULT FALSE,

    scheduled_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,

    retention_until TIMESTAMPTZ,

    legal_hold BOOLEAN NOT NULL DEFAULT FALSE,

    safe_error_code VARCHAR(128),

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT backup_jobs_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT backup_jobs_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT backup_jobs_requester_scope_fk
        FOREIGN KEY (company_id, requested_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT backup_jobs_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT backup_jobs_type_valid
        CHECK (
            backup_type IN (
                'LOGICAL',
                'PHYSICAL',
                'WAL_ARCHIVE'
            )
        ),

    CONSTRAINT backup_jobs_target_valid
        CHECK (
            (target_scope = 'COMPANY' AND branch_id IS NULL)
            OR
            (target_scope = 'BRANCH' AND branch_id IS NOT NULL)
        ),

    CONSTRAINT backup_jobs_trigger_valid
        CHECK (
            trigger_type IN (
                'SCHEDULED',
                'MANUAL',
                'PRE_RESTORE'
            )
        ),

    CONSTRAINT backup_jobs_status_valid
        CHECK (
            status IN (
                'QUEUED',
                'RUNNING',
                'COMPLETED',
                'FAILED',
                'CANCELLED',
                'REVIEW_REQUIRED'
            )
        ),

    CONSTRAINT backup_jobs_checksum_valid
        CHECK (
            checksum_sha256 IS NULL
            OR octet_length(checksum_sha256) = 32
        ),

    CONSTRAINT backup_jobs_size_valid
        CHECK (
            size_bytes IS NULL
            OR size_bytes > 0
        ),

    CONSTRAINT backup_jobs_encryption_valid
        CHECK (
            NOT is_encrypted
            OR encryption_key_reference IS NOT NULL
        ),

    CONSTRAINT backup_jobs_running_valid
        CHECK (
            status <> 'RUNNING'
            OR started_at IS NOT NULL
        ),

    CONSTRAINT backup_jobs_completed_valid
        CHECK (
            status <> 'COMPLETED'
            OR (
                started_at IS NOT NULL
                AND completed_at IS NOT NULL
                AND completed_at >= started_at
                AND storage_provider IS NOT NULL
                AND storage_reference IS NOT NULL
                AND manifest_reference IS NOT NULL
                AND checksum_sha256 IS NOT NULL
                AND size_bytes IS NOT NULL
                AND retention_until IS NOT NULL
                AND retention_until > completed_at
            )
        )
);

CREATE INDEX backup_jobs_company_time_idx
    ON platform.backup_jobs (
        company_id,
        created_at DESC
    );

CREATE INDEX backup_jobs_pending_idx
    ON platform.backup_jobs (scheduled_at)
    WHERE status = 'QUEUED';

CREATE UNIQUE INDEX backup_jobs_running_instance_idx
    ON platform.backup_jobs (source_instance_id)
    WHERE status = 'RUNNING'
      AND backup_type <> 'WAL_ARCHIVE';

CREATE INDEX backup_jobs_retention_idx
    ON platform.backup_jobs (retention_until)
    WHERE status = 'COMPLETED'
      AND legal_hold = FALSE;

-- DB-41: Controlled restore requests

CREATE TABLE platform.restore_requests (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    backup_id UUID NOT NULL,

    requested_by UUID NOT NULL,

    approval_request_id UUID NOT NULL,

    target_environment VARCHAR(24) NOT NULL,
    target_instance_id UUID NOT NULL,

    restore_point TIMESTAMPTZ,

    pre_restore_backup_id UUID,

    status VARCHAR(24)
        NOT NULL DEFAULT 'PENDING_APPROVAL',

    reason TEXT NOT NULL,

    requested_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    started_at TIMESTAMPTZ,
    completed_at TIMESTAMPTZ,

    executed_by UUID,

    safe_error_code VARCHAR(128),

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT restore_requests_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT restore_requests_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT restore_requests_backup_scope_fk
        FOREIGN KEY (company_id, backup_id)
        REFERENCES platform.backup_jobs (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT restore_requests_pre_backup_scope_fk
        FOREIGN KEY (company_id, pre_restore_backup_id)
        REFERENCES platform.backup_jobs (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT restore_requests_requester_scope_fk
        FOREIGN KEY (company_id, requested_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT restore_requests_executor_scope_fk
        FOREIGN KEY (company_id, executed_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT restore_requests_approval_scope_fk
        FOREIGN KEY (company_id, approval_request_id)
        REFERENCES audit.approval_requests (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT restore_requests_approval_unique
        UNIQUE (approval_request_id),

    CONSTRAINT restore_requests_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT restore_requests_environment_valid
        CHECK (
            target_environment IN (
                'ISOLATED',
                'DISASTER_RECOVERY',
                'PRODUCTION'
            )
        ),

    CONSTRAINT restore_requests_status_valid
        CHECK (
            status IN (
                'PENDING_APPROVAL',
                'APPROVED',
                'REJECTED',
                'RUNNING',
                'VERIFYING',
                'COMPLETED',
                'FAILED',
                'CANCELLED',
                'REVIEW_REQUIRED'
            )
        ),

    CONSTRAINT restore_requests_reason_valid
        CHECK (
            length(btrim(reason)) > 0
            AND octet_length(reason) <= 2048
        ),

    CONSTRAINT restore_requests_execution_valid
        CHECK (
            status NOT IN (
                'RUNNING',
                'VERIFYING',
                'COMPLETED'
            )
            OR (
                started_at IS NOT NULL
                AND executed_by IS NOT NULL
            )
        ),

    CONSTRAINT restore_requests_production_backup_valid
        CHECK (
            target_environment <> 'PRODUCTION'
            OR status NOT IN (
                'RUNNING',
                'VERIFYING',
                'COMPLETED'
            )
            OR pre_restore_backup_id IS NOT NULL
        ),

    CONSTRAINT restore_requests_pre_backup_distinct
        CHECK (
            pre_restore_backup_id IS NULL
            OR pre_restore_backup_id <> backup_id
        ),

    CONSTRAINT restore_requests_completed_valid
        CHECK (
            status <> 'COMPLETED'
            OR (
                completed_at IS NOT NULL
                AND completed_at >= started_at
            )
        ),

    CONSTRAINT restore_requests_version_valid
        CHECK (version > 0)
);

CREATE UNIQUE INDEX restore_requests_active_target_idx
    ON platform.restore_requests (target_instance_id)
    WHERE status IN ('RUNNING', 'VERIFYING');

CREATE INDEX restore_requests_company_status_idx
    ON platform.restore_requests (
        company_id,
        status,
        requested_at DESC
    );

CREATE INDEX restore_requests_backup_idx
    ON platform.restore_requests (backup_id);

-- DB-42: Recovery verification evidence

CREATE TABLE platform.recovery_verifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,

    backup_id UUID NOT NULL,
    restore_request_id UUID NOT NULL,

    verified_by UUID,

    verification_type VARCHAR(24) NOT NULL,

    result VARCHAR(16) NOT NULL,

    checksum_verified BOOLEAN NOT NULL DEFAULT FALSE,
    schema_verified BOOLEAN NOT NULL DEFAULT FALSE,
    data_integrity_verified BOOLEAN NOT NULL DEFAULT FALSE,
    application_verified BOOLEAN NOT NULL DEFAULT FALSE,

    duration_ms BIGINT NOT NULL,

    recovered_through TIMESTAMPTZ,

    evidence_reference VARCHAR(512),

    safe_details JSONB NOT NULL DEFAULT '{}'::JSONB,

    verified_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT recovery_verifications_backup_scope_fk
        FOREIGN KEY (company_id, backup_id)
        REFERENCES platform.backup_jobs (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT recovery_verifications_restore_scope_fk
        FOREIGN KEY (company_id, restore_request_id)
        REFERENCES platform.restore_requests (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT recovery_verifications_actor_scope_fk
        FOREIGN KEY (company_id, verified_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT recovery_verifications_type_valid
        CHECK (
            verification_type IN (
                'AUTOMATED',
                'MANUAL',
                'COMBINED'
            )
        ),

    CONSTRAINT recovery_verifications_result_valid
        CHECK (
            result IN ('PASS', 'FAIL', 'PARTIAL')
        ),

    CONSTRAINT recovery_verifications_duration_valid
        CHECK (duration_ms >= 0),

    CONSTRAINT recovery_verifications_details_valid
        CHECK (
            jsonb_typeof(safe_details) = 'object'
            AND octet_length(safe_details::TEXT) <= 16384
        ),

    CONSTRAINT recovery_verifications_pass_valid
        CHECK (
            result <> 'PASS'
            OR (
                checksum_verified
                AND schema_verified
                AND data_integrity_verified
                AND application_verified
                AND evidence_reference IS NOT NULL
            )
        )
);

CREATE INDEX recovery_verifications_backup_time_idx
    ON platform.recovery_verifications (
        backup_id,
        verified_at DESC
    );

CREATE INDEX recovery_verifications_restore_idx
    ON platform.recovery_verifications (
        restore_request_id,
        verified_at DESC
    );

-- Mandatory file storage requirements:
--
-- STO-01: Store file metadata in PostgreSQL.
--
-- STO-02: Store file content outside ordinary database rows.
--
-- STO-03: Use server-generated opaque storage keys.
--
-- STO-04: Reject path traversal and unsafe filenames.
--
-- STO-05: Validate file extension, MIME type and actual content.
--
-- STO-06: Enforce purpose-specific file size limits.
--
-- STO-07: Enforce storage quotas.
--
-- STO-08: Stream uploads and downloads with bounded memory.
--
-- STO-09: Quarantine unverified uploads.
--
-- STO-10: Require successful content safety validation.
--
-- STO-11: Default sensitive files to private access.
--
-- STO-12: Validate current user, company, branch and resource scope.
--
-- STO-13: File grants cannot bypass RBAC.
--
-- STO-14: Reject expired and revoked grants.
--
-- STO-15: Use short-lived authorized download references.
--
-- STO-16: Never expose raw storage paths or credentials.
--
-- STO-17: Encrypt sensitive production files.
--
-- STO-18: Audit sensitive uploads, downloads and access changes.
--
-- STO-19: Prevent deletion of files required by retained records.
--
-- STO-20: Reconcile interrupted uploads and orphaned objects.
--
-- Mandatory backup and recovery requirements:
--
-- BAK-01: Schedule daily backups at 05:00 local time.
--
-- BAK-02: Retain seven daily, four weekly and three monthly backups.
--
-- BAK-03: Require encrypted production backups.
--
-- BAK-04: Maintain protected offsite backup copies.
--
-- BAK-05: Maintain independent backup manifests.
--
-- BAK-06: Verify backup checksums.
--
-- BAK-07: Separate backup credentials from application credentials.
--
-- BAK-08: Restrict backup storage access.
--
-- BAK-09: Execute backup operations as bounded background work.
--
-- BAK-10: Prevent conflicting backup and restore operations.
--
-- BAK-11: Monitor backup failures and missing schedules.
--
-- BAK-12: Require independent restore approval.
--
-- BAK-13: Bind approval to the exact backup and target instance.
--
-- BAK-14: Verify source backup integrity before restoration.
--
-- BAK-15: Use isolated environments for routine restore tests.
--
-- BAK-16: Never restore production through an ordinary HTTP handler.
--
-- BAK-17: Require maintenance controls for production restoration.
--
-- BAK-18: Require verified pre-restore backup when applicable.
--
-- BAK-19: Preserve recovery evidence outside the restored database.
--
-- BAK-20: Verify schema, data and application integrity after restore.
--
-- BAK-21: Never mark restore successful without verification evidence.
--
-- BAK-22: Measure actual recovery duration.
--
-- BAK-23: Establish approved and tested RPO and RTO.
--
-- BAK-24: Support verified point-in-time recovery for production.
--
-- BAK-25: Preserve legal-hold backups.
--
-- BAK-26: Prevent retention cleanup of required recovery dependencies.
--
-- BAK-27: Audit backup, restore and retention operations.
--
-- BAK-28: Reconcile interrupted backup and restore jobs.
--
-- BAK-29: Validate branch and source-instance ownership.
--
-- BAK-30: Finalize runtime grants, state transitions,
-- independent recovery tooling and integration tests.
--
-- No migrations or seed records executed.
