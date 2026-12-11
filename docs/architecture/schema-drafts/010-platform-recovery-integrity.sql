-- Prime & Press
-- Module 01: Platform and recovery integrity
-- Status: DRAFT - DO NOT EXECUTE
-- Depends on schema drafts 001 through 009.

-- INT-D01: Single-company deployment invariant.

CREATE UNIQUE INDEX companies_single_deployment_idx
    ON organization.companies ((1));

-- INT-D02: Company-scoped brand logo.

ALTER TABLE organization.brands
    ADD CONSTRAINT brands_logo_file_scope_fk
    FOREIGN KEY (company_id, logo_file_id)
    REFERENCES platform.stored_files (company_id, id)
    ON DELETE RESTRICT;

CREATE INDEX brands_logo_file_lookup_idx
    ON organization.brands (logo_file_id)
    WHERE logo_file_id IS NOT NULL;

-- INT-D03: Outbox branch authority binding.

ALTER TABLE platform.outbox_events
    ADD CONSTRAINT outbox_authority_scope_fk
    FOREIGN KEY (
        company_id,
        branch_id,
        authority_epoch
    )
    REFERENCES identity.branch_servers (
        company_id,
        branch_id,
        authority_epoch
    )
    ON DELETE RESTRICT;

ALTER TABLE platform.outbox_events
    ADD CONSTRAINT outbox_sequence_epoch_pair_valid
    CHECK (
        (branch_sequence IS NULL)
        =
        (authority_epoch IS NULL)
    );

-- INT-D04: Inbox source identity and event envelope.

ALTER TABLE platform.inbox_events
    ADD COLUMN source_device_id UUID,
    ADD COLUMN actor_user_id UUID,
    ADD COLUMN aggregate_type VARCHAR(64) NOT NULL,
    ADD COLUMN aggregate_id UUID NOT NULL,
    ADD COLUMN aggregate_version BIGINT NOT NULL,
    ADD COLUMN occurred_at TIMESTAMPTZ NOT NULL,
    ADD COLUMN request_id VARCHAR(128),
    ADD COLUMN correlation_id UUID;

ALTER TABLE platform.inbox_events
    ADD CONSTRAINT inbox_source_device_scope_fk
    FOREIGN KEY (company_id, source_device_id)
    REFERENCES identity.devices (company_id, id)
    ON DELETE RESTRICT;

ALTER TABLE platform.inbox_events
    ADD CONSTRAINT inbox_source_branch_scope_fk
    FOREIGN KEY (
        company_id,
        branch_id,
        source_device_id
    )
    REFERENCES identity.devices (
        company_id,
        branch_id,
        id
    )
    ON DELETE RESTRICT;

ALTER TABLE platform.inbox_events
    ADD CONSTRAINT inbox_actor_scope_fk
    FOREIGN KEY (company_id, actor_user_id)
    REFERENCES identity.users (company_id, id)
    ON DELETE RESTRICT;

ALTER TABLE platform.inbox_events
    ADD CONSTRAINT inbox_authority_scope_fk
    FOREIGN KEY (
        company_id,
        branch_id,
        authority_epoch
    )
    REFERENCES identity.branch_servers (
        company_id,
        branch_id,
        authority_epoch
    )
    ON DELETE RESTRICT;

ALTER TABLE platform.inbox_events
    ADD CONSTRAINT inbox_sequence_epoch_pair_valid
    CHECK (
        (branch_sequence IS NULL)
        =
        (authority_epoch IS NULL)
    );

ALTER TABLE platform.inbox_events
    ADD CONSTRAINT inbox_offline_source_required
    CHECK (
        branch_sequence IS NULL
        OR source_device_id IS NOT NULL
    );

ALTER TABLE platform.inbox_events
    ADD CONSTRAINT inbox_aggregate_version_valid
    CHECK (aggregate_version > 0);

ALTER TABLE platform.inbox_events
    ADD CONSTRAINT inbox_event_type_format
    CHECK (
        event_type ~ '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$'
    );

CREATE UNIQUE INDEX inbox_consumer_sequence_unique_idx
    ON platform.inbox_events (
        company_id,
        branch_id,
        authority_epoch,
        branch_sequence,
        consumer_name
    )
    WHERE branch_sequence IS NOT NULL;

CREATE INDEX inbox_aggregate_order_idx
    ON platform.inbox_events (
        company_id,
        consumer_name,
        aggregate_type,
        aggregate_id,
        aggregate_version
    );

-- INT-D05: Idempotency device principal binding.

ALTER TABLE platform.idempotency_records
    ADD COLUMN principal_device_id UUID;

ALTER TABLE platform.idempotency_records
    ADD CONSTRAINT idempotency_device_principal_valid
    CHECK (
        (
            principal_type = 'DEVICE'
            AND principal_device_id IS NOT NULL
            AND principal_id = principal_device_id
        )
        OR
        (
            principal_type <> 'DEVICE'
            AND principal_device_id IS NULL
        )
    );

ALTER TABLE platform.idempotency_records
    ADD CONSTRAINT idempotency_device_scope_fk
    FOREIGN KEY (company_id, principal_device_id)
    REFERENCES identity.devices (company_id, id)
    ON DELETE RESTRICT;

ALTER TABLE platform.idempotency_records
    ADD CONSTRAINT idempotency_device_branch_fk
    FOREIGN KEY (
        company_id,
        branch_id,
        principal_device_id
    )
    REFERENCES identity.devices (
        company_id,
        branch_id,
        id
    )
    ON DELETE RESTRICT;

ALTER TABLE platform.idempotency_records
    ADD CONSTRAINT idempotency_completion_time_valid
    CHECK (
        completed_at IS NULL
        OR completed_at >= created_at
    );

ALTER TABLE platform.idempotency_records
    ADD CONSTRAINT idempotency_processing_response_empty
    CHECK (
        status <> 'PROCESSING'
        OR (
            response_status IS NULL
            AND response_reference IS NULL
            AND response_metadata IS NULL
        )
    );

-- INT-D06: Background job retry consistency.

ALTER TABLE platform.job_runs
    ADD CONSTRAINT job_runs_retry_schedule_valid
    CHECK (
        status <> 'RETRY_PENDING'
        OR (
            next_attempt_at IS NOT NULL
            AND attempts < max_attempts
        )
    );

ALTER TABLE platform.job_runs
    ADD CONSTRAINT job_runs_running_attempt_valid
    CHECK (
        status <> 'RUNNING'
        OR attempts > 0
    );

-- INT-D07: Notification lifecycle.

ALTER TABLE platform.notifications
    ADD CONSTRAINT notifications_lifecycle_times_valid
    CHECK (
        (read_at IS NULL OR read_at >= created_at)
        AND
        (archived_at IS NULL OR archived_at >= created_at)
        AND
        (
            read_at IS NULL
            OR archived_at IS NULL
            OR archived_at >= read_at
        )
    );

ALTER TABLE platform.notification_deliveries
    ADD CONSTRAINT notification_delivery_times_valid
    CHECK (
        (submitted_at IS NULL OR submitted_at >= created_at)
        AND
        (delivered_at IS NULL OR delivered_at >= created_at)
        AND
        (
            submitted_at IS NULL
            OR delivered_at IS NULL
            OR delivered_at >= submitted_at
        )
    );

ALTER TABLE platform.notification_deliveries
    ADD CONSTRAINT notification_external_evidence_valid
    CHECK (
        channel = 'IN_APP'
        OR status NOT IN ('SUBMITTED', 'DELIVERED')
        OR (
            provider_name IS NOT NULL
            AND length(btrim(provider_name)) > 0
            AND provider_reference IS NOT NULL
            AND length(btrim(provider_reference)) > 0
            AND submitted_at IS NOT NULL
        )
    );

-- INT-D08: File metadata lifecycle.

ALTER TABLE platform.stored_files
    ADD CONSTRAINT stored_files_lifecycle_times_valid
    CHECK (
        (scanned_at IS NULL OR scanned_at >= created_at)
        AND
        (available_at IS NULL OR available_at >= created_at)
        AND
        (deleted_at IS NULL OR deleted_at >= created_at)
        AND
        (
            available_at IS NULL
            OR (
                scanned_at IS NOT NULL
                AND available_at >= scanned_at
            )
        )
        AND
        (
            deleted_at IS NULL
            OR available_at IS NULL
            OR deleted_at >= available_at
        )
    );

ALTER TABLE platform.stored_files
    ADD CONSTRAINT stored_files_metadata_nonblank
    CHECK (
        length(btrim(storage_provider)) > 0
        AND length(btrim(mime_type)) > 0
        AND length(btrim(purpose)) > 0
    );

-- INT-D09: Expired file grant replacement.
-- Preserve the existing partial unique index.
-- Expired grants must be revoked under a file row lock
-- before inserting replacements.

CREATE INDEX file_grants_expiry_cleanup_idx
    ON platform.file_access_grants (expires_at)
    WHERE revoked_at IS NULL;

-- INT-D10: Backup and restore scope binding.
-- Generated scope keys avoid nullable foreign-key bypass.
-- COMPANY and BRANCH namespaces remain distinct.

ALTER TABLE platform.backup_jobs
    ADD COLUMN scope_key TEXT
    GENERATED ALWAYS AS (
        CASE
            WHEN branch_id IS NULL THEN 'COMPANY'
            ELSE 'BRANCH:' || branch_id::TEXT
        END
    ) STORED;

ALTER TABLE platform.backup_jobs
    ADD CONSTRAINT backup_jobs_exact_scope_unique
    UNIQUE (company_id, id, scope_key);

ALTER TABLE platform.restore_requests
    ADD COLUMN scope_key TEXT
    GENERATED ALWAYS AS (
        CASE
            WHEN branch_id IS NULL THEN 'COMPANY'
            ELSE 'BRANCH:' || branch_id::TEXT
        END
    ) STORED;

ALTER TABLE platform.restore_requests
    ADD CONSTRAINT restore_requests_exact_backup_scope_fk
    FOREIGN KEY (
        company_id,
        backup_id,
        scope_key
    )
    REFERENCES platform.backup_jobs (
        company_id,
        id,
        scope_key
    )
    ON DELETE RESTRICT;

ALTER TABLE platform.restore_requests
    ADD CONSTRAINT restore_requests_exact_pre_backup_scope_fk
    FOREIGN KEY (
        company_id,
        pre_restore_backup_id,
        scope_key
    )
    REFERENCES platform.backup_jobs (
        company_id,
        id,
        scope_key
    )
    ON DELETE RESTRICT;

-- INT-D11: Restore approval requester binding.

ALTER TABLE platform.restore_requests
    ADD CONSTRAINT restore_requests_approval_requester_fk
    FOREIGN KEY (
        company_id,
        approval_request_id,
        requested_by
    )
    REFERENCES audit.approval_requests (
        company_id,
        id,
        requester_user_id
    )
    ON DELETE RESTRICT;

-- Exact action, target, backup, payload digest and
-- approval consumption require transactional validation.

-- INT-D12: Exact recovery evidence relationship.

ALTER TABLE platform.restore_requests
    ADD CONSTRAINT restore_requests_exact_backup_unique
    UNIQUE (company_id, id, backup_id);

ALTER TABLE platform.recovery_verifications
    ADD CONSTRAINT recovery_verifications_exact_restore_fk
    FOREIGN KEY (
        company_id,
        restore_request_id,
        backup_id
    )
    REFERENCES platform.restore_requests (
        company_id,
        id,
        backup_id
    )
    ON DELETE RESTRICT;

ALTER TABLE platform.recovery_verifications
    ADD CONSTRAINT recovery_verifications_evidence_nonblank
    CHECK (
        result <> 'PASS'
        OR (
            evidence_reference IS NOT NULL
            AND length(btrim(evidence_reference)) > 0
        )
    );

ALTER TABLE platform.recovery_verifications
    ADD CONSTRAINT recovery_verifications_manual_actor_required
    CHECK (
        verification_type = 'AUTOMATED'
        OR verified_by IS NOT NULL
    );

-- INT-D13: Backup and restore timestamp consistency.

ALTER TABLE platform.backup_jobs
    ADD CONSTRAINT backup_jobs_execution_times_valid
    CHECK (
        (started_at IS NULL OR started_at >= created_at)
        AND
        (
            completed_at IS NULL
            OR (
                started_at IS NOT NULL
                AND completed_at >= started_at
            )
        )
    );

ALTER TABLE platform.backup_jobs
    ADD CONSTRAINT backup_jobs_completed_metadata_nonblank
    CHECK (
        status <> 'COMPLETED'
        OR (
            length(btrim(storage_provider)) > 0
            AND length(btrim(storage_reference)) > 0
            AND length(btrim(manifest_reference)) > 0
        )
    );

ALTER TABLE platform.restore_requests
    ADD CONSTRAINT restore_requests_execution_times_valid
    CHECK (
        (started_at IS NULL OR started_at >= requested_at)
        AND
        (
            completed_at IS NULL
            OR (
                started_at IS NOT NULL
                AND completed_at >= started_at
            )
        )
    );

-- Mandatory platform implementation requirements.

-- PLATINT-01: Keep PostgreSQL as the durable source of truth.

-- PLATINT-02: Commit business mutations and outbox events atomically.

-- PLATINT-03: Authenticate event source and branch authority.

-- PLATINT-04: Validate canonical event envelope digests,
-- including source, scope, event identity and payload.

-- PLATINT-05: Reject changed payloads for duplicate event IDs.

-- PLATINT-06: Commit inbox completion and consumer effects atomically.

-- PLATINT-07: Preserve original occurrence timestamps.

-- PLATINT-08: Do not assume clocks on different devices are synchronized.

-- PLATINT-09: Enforce aggregate ordering and detect sequence gaps.

-- PLATINT-10: Implement durable synchronization checkpoints
-- before Phase 4 offline operations are enabled.

-- PLATINT-11: Distinguish queue publication from durable acknowledgement.

-- PLATINT-12: Preserve legitimate historical offline events
-- for reconciliation when branch authority changes.

-- PLATINT-13: Use bounded work claims and SKIP LOCKED.

-- PLATINT-14: Require matching lease tokens for completion.

-- PLATINT-15: Fence expired workers before accepting business effects.

-- PLATINT-16: Recover expired leases without duplicate effects.

-- PLATINT-17: Use bounded retries with exponential backoff and jitter.

-- PLATINT-18: Preserve unresolved failures for authorized review.

-- PLATINT-19: Bind idempotency digests to operation, company,
-- branch, authenticated principal and canonical request.

-- PLATINT-20: Reject scope or payload changes for reused keys.

-- PLATINT-21: Authenticate SYSTEM principals through trusted
-- internal service identities, never client-supplied identifiers.

-- PLATINT-22: Revalidate current authorization before returning
-- an idempotent cached response.

-- PLATINT-23: Never expire permanent financial or stock uniqueness.

-- PLATINT-24: Never cache authentication tokens or sensitive secrets.

-- PLATINT-25: Start with worker concurrency two and batch size 25.

-- PLATINT-26: Bound aggregate database connections across all processes.

-- PLATINT-27: Monitor queue age, retry rates and processing latency.

-- PLATINT-28: Authorize notification recipients and linked resources.

-- PLATINT-29: Keep unverified external delivery providers disabled.

-- PLATINT-30: Verify provider evidence before recording delivery.

-- PLATINT-31: Reconcile uncertain external outcomes before retrying.

-- PLATINT-32: Validate file purpose, content, MIME type and size.

-- PLATINT-33: Stream file content using bounded memory.

-- PLATINT-34: Enforce file quotas and quarantine unverified uploads.

-- PLATINT-35: Brand logos must be available, company-scoped,
-- approved image files with an appropriate classification.

-- PLATINT-36: File grants cannot bypass current RBAC or branch scope.

-- PLATINT-37: Revoke expired grants transactionally before replacement.

-- PLATINT-38: Encrypt sensitive production files.

-- PLATINT-39: Prevent deletion of files required by retained records.

-- PLATINT-40: Validate backup source and target instance ownership
-- against trusted deployment configuration.

-- PLATINT-41: Require encrypted and protected offsite production backups.

-- PLATINT-42: Verify backup manifests and checksums before restore.

-- PLATINT-43: Coordinate backup and restore operations using
-- a shared instance-level lock and durable maintenance controls.

-- PLATINT-44: Bind restore approval to exact action, backup,
-- target instance, environment, restore point and requester.

-- PLATINT-45: Consume restore authorization exactly once
-- before controlled external recovery execution.

-- PLATINT-46: Require a completed and verified pre-restore backup
-- of the actual production target before destructive restoration.

-- PLATINT-47: Never execute production restoration in an ordinary
-- application HTTP request handler.

-- PLATINT-48: Keep recovery orchestration, locks and evidence
-- outside the database being restored.

-- PLATINT-49: Mark restoration complete only after matching
-- successful recovery verification and reconciliation.

-- PLATINT-50: Preserve legal holds, recovery dependencies,
-- independent manifests and audit evidence.

-- PLATINT-51: Measure actual RPO and RTO through restore drills.

-- PLATINT-52: Validate PostgreSQL constraints, runtime grants,
-- failure recovery, concurrency and resource limits in tests.

-- SQL execution and migrations are not authorized.
