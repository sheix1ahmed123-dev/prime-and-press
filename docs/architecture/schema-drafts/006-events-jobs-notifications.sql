-- Prime & Press
-- Module 01: Admin and System Settings
-- Batch F: Events, jobs and notifications
-- Status: DRAFT - DO NOT EXECUTE
-- Depends on Batches A through E.

-- DB-32: Transactional outbox

CREATE TABLE platform.outbox_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    actor_user_id UUID,
    device_id UUID,

    event_type VARCHAR(128) NOT NULL,
    schema_version INTEGER NOT NULL DEFAULT 1,

    aggregate_type VARCHAR(64) NOT NULL,
    aggregate_id UUID NOT NULL,
    aggregate_version BIGINT NOT NULL,

    branch_sequence BIGINT,
    authority_epoch BIGINT,

    payload JSONB NOT NULL,
    payload_digest BYTEA NOT NULL,

    request_id VARCHAR(128),
    correlation_id UUID,

    status VARCHAR(24) NOT NULL DEFAULT 'PENDING',

    attempts INTEGER NOT NULL DEFAULT 0,
    next_attempt_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    lease_owner VARCHAR(128),
    lease_token UUID,
    lease_expires_at TIMESTAMPTZ,

    last_error_code VARCHAR(128),

    occurred_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    acknowledged_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT outbox_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT outbox_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT outbox_actor_scope_fk
        FOREIGN KEY (company_id, actor_user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT outbox_device_scope_fk
        FOREIGN KEY (company_id, device_id)
        REFERENCES identity.devices (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT outbox_branch_device_scope_fk
        FOREIGN KEY (company_id, branch_id, device_id)
        REFERENCES identity.devices (company_id, branch_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT outbox_event_type_valid
        CHECK (
            event_type ~ '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$'
        ),

    CONSTRAINT outbox_versions_valid
        CHECK (
            schema_version > 0
            AND aggregate_version > 0
        ),

    CONSTRAINT outbox_branch_sequence_valid
        CHECK (
            branch_sequence IS NULL
            OR (
                branch_id IS NOT NULL
                AND branch_sequence > 0
                AND authority_epoch IS NOT NULL
                AND authority_epoch > 0
            )
        ),

    CONSTRAINT outbox_epoch_valid
        CHECK (
            authority_epoch IS NULL
            OR (
                branch_id IS NOT NULL
                AND authority_epoch > 0
            )
        ),

    CONSTRAINT outbox_payload_valid
        CHECK (
            jsonb_typeof(payload) = 'object'
            AND octet_length(payload::TEXT) <= 65536
        ),

    CONSTRAINT outbox_digest_valid
        CHECK (octet_length(payload_digest) = 32),

    CONSTRAINT outbox_attempts_valid
        CHECK (attempts >= 0),

    CONSTRAINT outbox_status_valid
        CHECK (
            status IN (
                'PENDING',
                'PROCESSING',
                'ACKNOWLEDGED',
                'RETRY_PENDING',
                'CONFLICT',
                'REVIEW_REQUIRED'
            )
        ),

    CONSTRAINT outbox_lease_valid
        CHECK (
            (
                status = 'PROCESSING'
                AND lease_owner IS NOT NULL
                AND lease_token IS NOT NULL
                AND lease_expires_at IS NOT NULL
            )
            OR
            (
                status <> 'PROCESSING'
                AND lease_owner IS NULL
                AND lease_token IS NULL
                AND lease_expires_at IS NULL
            )
        ),

    CONSTRAINT outbox_acknowledgement_valid
        CHECK (
            (
                status = 'ACKNOWLEDGED'
                AND acknowledged_at IS NOT NULL
            )
            OR
            (
                status <> 'ACKNOWLEDGED'
                AND acknowledged_at IS NULL
            )
        )
);

CREATE UNIQUE INDEX outbox_branch_sequence_unique_idx
    ON platform.outbox_events (
        company_id,
        branch_id,
        authority_epoch,
        branch_sequence
    )
    WHERE branch_sequence IS NOT NULL;

CREATE INDEX outbox_pending_dispatch_idx
    ON platform.outbox_events (
        next_attempt_at,
        created_at,
        id
    )
    WHERE status IN ('PENDING', 'RETRY_PENDING');

CREATE INDEX outbox_expired_lease_idx
    ON platform.outbox_events (lease_expires_at)
    WHERE status = 'PROCESSING';

CREATE INDEX outbox_aggregate_idx
    ON platform.outbox_events (
        company_id,
        aggregate_type,
        aggregate_id,
        aggregate_version
    );

CREATE INDEX outbox_branch_status_idx
    ON platform.outbox_events (
        company_id,
        branch_id,
        status
    );

-- DB-33: Durable consumer inbox

CREATE TABLE platform.inbox_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    event_id UUID NOT NULL,
    consumer_name VARCHAR(128) NOT NULL,

    event_type VARCHAR(128) NOT NULL,
    schema_version INTEGER NOT NULL,

    payload_digest BYTEA NOT NULL,
    payload JSONB NOT NULL,

    branch_sequence BIGINT,
    authority_epoch BIGINT,

    status VARCHAR(24) NOT NULL DEFAULT 'RECEIVED',

    attempts INTEGER NOT NULL DEFAULT 0,

    received_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    processed_at TIMESTAMPTZ,

    last_error_code VARCHAR(128),

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT inbox_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT inbox_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT inbox_event_consumer_unique
        UNIQUE (event_id, consumer_name),

    CONSTRAINT inbox_schema_version_valid
        CHECK (schema_version > 0),

    CONSTRAINT inbox_payload_valid
        CHECK (
            jsonb_typeof(payload) = 'object'
            AND octet_length(payload::TEXT) <= 65536
        ),

    CONSTRAINT inbox_digest_valid
        CHECK (octet_length(payload_digest) = 32),

    CONSTRAINT inbox_attempts_valid
        CHECK (attempts >= 0),

    CONSTRAINT inbox_branch_sequence_valid
        CHECK (
            branch_sequence IS NULL
            OR (
                branch_id IS NOT NULL
                AND branch_sequence > 0
                AND authority_epoch IS NOT NULL
                AND authority_epoch > 0
            )
        ),

    CONSTRAINT inbox_epoch_valid
        CHECK (
            authority_epoch IS NULL
            OR (
                branch_id IS NOT NULL
                AND authority_epoch > 0
            )
        ),

    CONSTRAINT inbox_status_valid
        CHECK (
            status IN (
                'RECEIVED',
                'PROCESSED',
                'RETRY_PENDING',
                'CONFLICT',
                'REVIEW_REQUIRED'
            )
        ),

    CONSTRAINT inbox_processed_valid
        CHECK (
            (
                status = 'PROCESSED'
                AND processed_at IS NOT NULL
                AND processed_at >= received_at
            )
            OR
            (
                status <> 'PROCESSED'
                AND processed_at IS NULL
            )
        )
);

CREATE INDEX inbox_pending_idx
    ON platform.inbox_events (
        consumer_name,
        received_at,
        id
    )
    WHERE status IN ('RECEIVED', 'RETRY_PENDING');

CREATE INDEX inbox_branch_sequence_idx
    ON platform.inbox_events (
        company_id,
        branch_id,
        authority_epoch,
        branch_sequence
    );

-- DB-34: Request idempotency

CREATE TABLE platform.idempotency_records (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    actor_user_id UUID,

    principal_type VARCHAR(16) NOT NULL,
    principal_id UUID NOT NULL,

    operation VARCHAR(128) NOT NULL,
    idempotency_key VARCHAR(128) NOT NULL,

    request_digest BYTEA NOT NULL,

    status VARCHAR(16) NOT NULL DEFAULT 'PROCESSING',

    response_status SMALLINT,
    response_reference UUID,

    response_metadata JSONB,

    lease_token UUID,
    lease_expires_at TIMESTAMPTZ,

    completed_at TIMESTAMPTZ,

    expires_at TIMESTAMPTZ NOT NULL,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT idempotency_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT idempotency_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT idempotency_actor_scope_fk
        FOREIGN KEY (company_id, actor_user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT idempotency_request_unique
        UNIQUE (
            company_id,
            principal_type,
            principal_id,
            operation,
            idempotency_key
        ),

    CONSTRAINT idempotency_principal_type_valid
        CHECK (
            principal_type IN ('STAFF', 'DEVICE', 'SYSTEM')
        ),

    CONSTRAINT idempotency_staff_principal_valid
        CHECK (
            principal_type <> 'STAFF'
            OR (
                actor_user_id IS NOT NULL
                AND principal_id = actor_user_id
            )
        ),

    CONSTRAINT idempotency_key_valid
        CHECK (
            length(btrim(idempotency_key)) > 0
            AND length(btrim(operation)) > 0
        ),

    CONSTRAINT idempotency_digest_valid
        CHECK (octet_length(request_digest) = 32),

    CONSTRAINT idempotency_status_valid
        CHECK (
            status IN (
                'PROCESSING',
                'COMPLETED',
                'FAILED'
            )
        ),

    CONSTRAINT idempotency_response_status_valid
        CHECK (
            response_status IS NULL
            OR response_status BETWEEN 100 AND 599
        ),

    CONSTRAINT idempotency_response_metadata_valid
        CHECK (
            response_metadata IS NULL
            OR (
                jsonb_typeof(response_metadata) = 'object'
                AND octet_length(response_metadata::TEXT) <= 8192
            )
        ),

    CONSTRAINT idempotency_lease_valid
        CHECK (
            (
                status = 'PROCESSING'
                AND lease_token IS NOT NULL
                AND lease_expires_at IS NOT NULL
            )
            OR
            (
                status <> 'PROCESSING'
                AND lease_token IS NULL
                AND lease_expires_at IS NULL
            )
        ),

    CONSTRAINT idempotency_completion_valid
        CHECK (
            (
                status = 'PROCESSING'
                AND completed_at IS NULL
            )
            OR
            (
                status <> 'PROCESSING'
                AND completed_at IS NOT NULL
                AND response_status IS NOT NULL
            )
        ),

    CONSTRAINT idempotency_expiry_valid
        CHECK (expires_at > created_at)
);

CREATE INDEX idempotency_expiry_idx
    ON platform.idempotency_records (expires_at)
    WHERE status IN ('COMPLETED', 'FAILED');

CREATE INDEX idempotency_processing_lease_idx
    ON platform.idempotency_records (lease_expires_at)
    WHERE status = 'PROCESSING';

-- DB-35: Background job execution records

CREATE TABLE platform.job_runs (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    job_type VARCHAR(128) NOT NULL,

    queue_name VARCHAR(64) NOT NULL,
    external_job_id VARCHAR(128) NOT NULL,

    source_event_id UUID,

    status VARCHAR(24) NOT NULL DEFAULT 'QUEUED',

    attempts INTEGER NOT NULL DEFAULT 0,
    max_attempts INTEGER NOT NULL DEFAULT 5,

    scheduled_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    next_attempt_at TIMESTAMPTZ,

    started_at TIMESTAMPTZ,
    finished_at TIMESTAMPTZ,

    lease_token UUID,
    lease_expires_at TIMESTAMPTZ,

    safe_error_code VARCHAR(128),

    result_reference UUID,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT job_runs_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT job_runs_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT job_runs_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT job_runs_queue_identity_unique
        UNIQUE (queue_name, external_job_id),

    CONSTRAINT job_runs_attempts_valid
        CHECK (
            attempts >= 0
            AND max_attempts BETWEEN 1 AND 20
            AND attempts <= max_attempts
        ),

    CONSTRAINT job_runs_status_valid
        CHECK (
            status IN (
                'QUEUED',
                'RUNNING',
                'RETRY_PENDING',
                'COMPLETED',
                'FAILED',
                'CANCELLED',
                'REVIEW_REQUIRED'
            )
        ),

    CONSTRAINT job_runs_lease_valid
        CHECK (
            (
                status = 'RUNNING'
                AND lease_token IS NOT NULL
                AND lease_expires_at IS NOT NULL
                AND started_at IS NOT NULL
            )
            OR
            (
                status <> 'RUNNING'
                AND lease_token IS NULL
                AND lease_expires_at IS NULL
            )
        ),

    CONSTRAINT job_runs_completion_valid
        CHECK (
            (
                status IN (
                    'COMPLETED',
                    'FAILED',
                    'CANCELLED'
                )
                AND finished_at IS NOT NULL
            )
            OR
            (
                status NOT IN (
                    'COMPLETED',
                    'FAILED',
                    'CANCELLED'
                )
                AND finished_at IS NULL
            )
        ),

    CONSTRAINT job_runs_time_order_valid
        CHECK (
            finished_at IS NULL
            OR started_at IS NULL
            OR finished_at >= started_at
        )
);

CREATE INDEX job_runs_pending_idx
    ON platform.job_runs (
        scheduled_at,
        next_attempt_at
    )
    WHERE status IN ('QUEUED', 'RETRY_PENDING');

CREATE INDEX job_runs_lease_idx
    ON platform.job_runs (lease_expires_at)
    WHERE status = 'RUNNING';

CREATE INDEX job_runs_company_status_idx
    ON platform.job_runs (
        company_id,
        status,
        created_at DESC
    );

-- DB-36: Staff notifications

CREATE TABLE platform.notifications (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    recipient_user_id UUID NOT NULL,

    notification_type VARCHAR(128) NOT NULL,

    title VARCHAR(200) NOT NULL,
    body TEXT NOT NULL,

    resource_type VARCHAR(64),
    resource_id UUID,

    source_event_id UUID,
    deduplication_key VARCHAR(128),

    priority VARCHAR(16) NOT NULL DEFAULT 'NORMAL',

    status VARCHAR(16) NOT NULL DEFAULT 'UNREAD',

    read_at TIMESTAMPTZ,
    archived_at TIMESTAMPTZ,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT notifications_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT notifications_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT notifications_recipient_scope_fk
        FOREIGN KEY (company_id, recipient_user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT notifications_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT notifications_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT notifications_title_valid
        CHECK (length(btrim(title)) > 0),

    CONSTRAINT notifications_body_valid
        CHECK (
            length(btrim(body)) > 0
            AND octet_length(body) <= 8192
        ),

    CONSTRAINT notifications_priority_valid
        CHECK (
            priority IN ('LOW', 'NORMAL', 'HIGH')
        ),

    CONSTRAINT notifications_status_valid
        CHECK (
            status IN ('UNREAD', 'READ', 'ARCHIVED')
        ),

    CONSTRAINT notifications_resource_valid
        CHECK (
            (resource_type IS NULL AND resource_id IS NULL)
            OR
            (resource_type IS NOT NULL AND resource_id IS NOT NULL)
        ),

    CONSTRAINT notifications_read_state_valid
        CHECK (
            (status = 'UNREAD' AND read_at IS NULL)
            OR
            (status = 'READ' AND read_at IS NOT NULL)
            OR
            status = 'ARCHIVED'
        ),

    CONSTRAINT notifications_archive_state_valid
        CHECK (
            (status = 'ARCHIVED' AND archived_at IS NOT NULL)
            OR
            (status <> 'ARCHIVED' AND archived_at IS NULL)
        )
);

CREATE UNIQUE INDEX notifications_deduplication_idx
    ON platform.notifications (
        company_id,
        recipient_user_id,
        deduplication_key
    )
    WHERE deduplication_key IS NOT NULL;

CREATE INDEX notifications_recipient_time_idx
    ON platform.notifications (
        company_id,
        recipient_user_id,
        created_at DESC,
        id
    );

CREATE INDEX notifications_unread_idx
    ON platform.notifications (
        company_id,
        recipient_user_id,
        created_at DESC
    )
    WHERE status = 'UNREAD';

-- DB-37: Notification delivery tracking

CREATE TABLE platform.notification_deliveries (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    notification_id UUID NOT NULL,

    channel VARCHAR(16) NOT NULL,

    provider_name VARCHAR(64),
    provider_reference VARCHAR(200),

    delivery_key UUID NOT NULL DEFAULT gen_random_uuid(),

    status VARCHAR(24) NOT NULL DEFAULT 'PENDING',

    attempts INTEGER NOT NULL DEFAULT 0,

    next_attempt_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    lease_token UUID,
    lease_expires_at TIMESTAMPTZ,

    submitted_at TIMESTAMPTZ,
    delivered_at TIMESTAMPTZ,

    safe_error_code VARCHAR(128),

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT notification_deliveries_scope_fk
        FOREIGN KEY (company_id, notification_id)
        REFERENCES platform.notifications (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT notification_deliveries_channel_unique
        UNIQUE (notification_id, channel),

    CONSTRAINT notification_deliveries_key_unique
        UNIQUE (delivery_key),

    CONSTRAINT notification_deliveries_channel_valid
        CHECK (
            channel IN (
                'IN_APP',
                'EMAIL',
                'SMS',
                'WHATSAPP',
                'PUSH'
            )
        ),

    CONSTRAINT notification_deliveries_status_valid
        CHECK (
            status IN (
                'PENDING',
                'PROCESSING',
                'SUBMITTED',
                'DELIVERED',
                'RETRY_PENDING',
                'FAILED',
                'REVIEW_REQUIRED'
            )
        ),

    CONSTRAINT notification_deliveries_attempts_valid
        CHECK (attempts >= 0),

    CONSTRAINT notification_deliveries_lease_valid
        CHECK (
            (
                status = 'PROCESSING'
                AND lease_token IS NOT NULL
                AND lease_expires_at IS NOT NULL
            )
            OR
            (
                status <> 'PROCESSING'
                AND lease_token IS NULL
                AND lease_expires_at IS NULL
            )
        ),

    CONSTRAINT notification_deliveries_submitted_valid
        CHECK (
            status <> 'SUBMITTED'
            OR submitted_at IS NOT NULL
        ),

    CONSTRAINT notification_deliveries_delivered_valid
        CHECK (
            (
                status = 'DELIVERED'
                AND delivered_at IS NOT NULL
            )
            OR
            (
                status <> 'DELIVERED'
                AND delivered_at IS NULL
            )
        )
);

CREATE INDEX notification_deliveries_pending_idx
    ON platform.notification_deliveries (
        next_attempt_at,
        id
    )
    WHERE status IN ('PENDING', 'RETRY_PENDING');

CREATE INDEX notification_deliveries_lease_idx
    ON platform.notification_deliveries (lease_expires_at)
    WHERE status = 'PROCESSING';

-- Mandatory reliability requirements:
--
-- REL-01: Write business changes and outbox events
-- in the same PostgreSQL transaction.
--
-- REL-02: PostgreSQL is the durable source of truth.
--
-- REL-03: Redis loss must not silently lose business events.
--
-- REL-04: Validate versioned event schemas.
--
-- REL-05: Never include secrets in event payloads.
--
-- REL-06: Claim work using bounded batches and
-- row locking with SKIP LOCKED where appropriate.
--
-- REL-07: Recover expired processing leases.
--
-- REL-08: Require matching lease tokens for completion.
--
-- REL-09: Use bounded exponential retry delays and jitter.
--
-- REL-10: Preserve unresolved failures for manual review.
--
-- REL-11: Acknowledge only after durable consumer commit.
--
-- REL-12: Deduplicate by event ID and consumer.
--
-- REL-13: Reject duplicate event IDs with changed payloads
-- or mismatched company and source identity.
--
-- REL-14: Commit consumer effects and inbox completion
-- atomically.
--
-- REL-15: Enforce aggregate ordering and dependencies.
--
-- REL-16: Reject unauthorized branch authority epochs.
--
-- REL-17: Preserve original event occurrence timestamps.
--
-- REL-18: Bind idempotency to authenticated principal,
-- operation, scope and canonical request digest.
--
-- REL-19: Reject reused request keys with changed payloads.
--
-- REL-20: Concurrent identical requests cannot create
-- duplicate business effects.
--
-- REL-21: Idempotency expiry must not remove permanent
-- financial and stock uniqueness guarantees.
--
-- REL-22: Do not store credentials or sensitive tokens
-- in cached response metadata.
--
-- REL-23: Recover interrupted background jobs.
--
-- REL-24: Start with worker concurrency of two.
--
-- REL-25: Bound worker queues, database connections,
-- processing batches and execution time.
--
-- REL-26: Use authorized recipient and branch filtering.
--
-- REL-27: Notification links require fresh authorization.
--
-- REL-28: Deduplicate notifications and deliveries.
--
-- REL-29: Never report external delivery success
-- without verified provider evidence.
--
-- REL-30: Do not blindly retry uncertain external outcomes.
--
-- REL-31: Apply consent and communication preferences.
--
-- REL-32: Keep customer identity and staff identity separate.
--
-- REL-33: Unverified provider integrations remain disabled.
--
-- REL-34: Monitor backlog age, retry counts and failures.
--
-- REL-35: Apply approved retention and archival policies.
--
-- REL-36: Finalize state transitions, runtime privileges,
-- recovery pathways and concurrency tests.
--
-- REL-37: Validate DEVICE and SYSTEM principal identities
-- against trusted authentication context.
--
-- REL-38: Use authenticated source identity, durable
-- synchronization checkpoints and sequence-gap handling
-- in the Phase 4 offline implementation.
--
-- REL-39: Treat queue publication and durable consumer
-- acknowledgement as distinct operations.
--
-- REL-40: Reconcile uncertain external job outcomes before
-- retrying or recording terminal success.
--
-- No migrations or seed records executed.
