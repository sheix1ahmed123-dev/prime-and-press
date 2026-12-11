-- Prime & Press
-- Module 01: Admin and System Settings
-- Batch E: Audit and approval engine
-- Status: DRAFT - DO NOT EXECUTE
-- Depends on Batches A through D.

-- DB-28: Audit events

CREATE TABLE audit.audit_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    actor_user_id UUID,
    device_id UUID,

    actor_type VARCHAR(16) NOT NULL,

    action VARCHAR(128) NOT NULL,

    resource_type VARCHAR(64) NOT NULL,
    resource_id UUID,

    request_id VARCHAR(128),

    result VARCHAR(16) NOT NULL,

    reason TEXT,

    before_data JSONB,
    after_data JSONB,
    metadata JSONB,

    occurred_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    recorded_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT audit_events_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT audit_events_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT audit_events_actor_scope_fk
        FOREIGN KEY (company_id, actor_user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT audit_events_device_scope_fk
        FOREIGN KEY (company_id, device_id)
        REFERENCES identity.devices (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT audit_events_actor_type_valid
        CHECK (
            actor_type IN (
                'STAFF',
                'SYSTEM',
                'DEVICE',
                'ANONYMOUS'
            )
        ),

    CONSTRAINT audit_events_actor_consistent
        CHECK (
            (
                actor_type = 'STAFF'
                AND actor_user_id IS NOT NULL
            )
            OR
            (
                actor_type <> 'STAFF'
                AND actor_user_id IS NULL
            )
        ),

    CONSTRAINT audit_events_device_actor_valid
        CHECK (
            actor_type <> 'DEVICE'
            OR device_id IS NOT NULL
        ),

    CONSTRAINT audit_events_action_format
        CHECK (
            action ~ '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$'
        ),

    CONSTRAINT audit_events_resource_type_valid
        CHECK (
            length(btrim(resource_type)) > 0
        ),

    CONSTRAINT audit_events_result_valid
        CHECK (
            result IN (
                'SUCCESS',
                'DENIED',
                'FAILED'
            )
        ),

    CONSTRAINT audit_events_before_size
        CHECK (
            before_data IS NULL
            OR octet_length(before_data::TEXT) <= 32768
        ),

    CONSTRAINT audit_events_after_size
        CHECK (
            after_data IS NULL
            OR octet_length(after_data::TEXT) <= 32768
        ),

    CONSTRAINT audit_events_metadata_size
        CHECK (
            metadata IS NULL
            OR octet_length(metadata::TEXT) <= 8192
        ),

    CONSTRAINT audit_events_reason_size
        CHECK (
            reason IS NULL
            OR octet_length(reason) <= 2048
        )
);

CREATE INDEX audit_events_company_time_idx
    ON audit.audit_events (
        company_id,
        occurred_at DESC,
        id
    );

CREATE INDEX audit_events_branch_time_idx
    ON audit.audit_events (
        company_id,
        branch_id,
        occurred_at DESC,
        id
    );

CREATE INDEX audit_events_actor_time_idx
    ON audit.audit_events (
        company_id,
        actor_user_id,
        occurred_at DESC
    );

CREATE INDEX audit_events_resource_idx
    ON audit.audit_events (
        company_id,
        resource_type,
        resource_id,
        occurred_at DESC
    );

CREATE INDEX audit_events_request_idx
    ON audit.audit_events (request_id)
    WHERE request_id IS NOT NULL;


-- DB-29: Dedicated security events
-- Architecture revision approved on 2026-12-10.

CREATE TABLE audit.security_events (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    actor_user_id UUID,
    affected_user_id UUID,

    device_id UUID,

    actor_type VARCHAR(16) NOT NULL,

    event_type VARCHAR(128) NOT NULL,

    severity VARCHAR(16) NOT NULL,

    outcome VARCHAR(24) NOT NULL,

    request_id VARCHAR(128),
    correlation_id UUID,

    source_ip_digest BYTEA,
    identifier_digest BYTEA,

    safe_reason_code VARCHAR(128),

    safe_metadata JSONB
        NOT NULL DEFAULT '{}'::JSONB,

    occurred_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    recorded_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT security_events_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT security_events_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT security_events_actor_scope_fk
        FOREIGN KEY (company_id, actor_user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT security_events_affected_user_scope_fk
        FOREIGN KEY (company_id, affected_user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT security_events_device_scope_fk
        FOREIGN KEY (company_id, device_id)
        REFERENCES identity.devices (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT security_events_branch_device_scope_fk
        FOREIGN KEY (company_id, branch_id, device_id)
        REFERENCES identity.devices (
            company_id,
            branch_id,
            id
        )
        ON DELETE RESTRICT,

    CONSTRAINT security_events_actor_type_valid
        CHECK (
            actor_type IN (
                'STAFF',
                'SYSTEM',
                'DEVICE',
                'ANONYMOUS'
            )
        ),

    CONSTRAINT security_events_actor_consistent
        CHECK (
            (
                actor_type = 'STAFF'
                AND actor_user_id IS NOT NULL
            )
            OR
            (
                actor_type <> 'STAFF'
                AND actor_user_id IS NULL
            )
        ),

    CONSTRAINT security_events_device_actor_valid
        CHECK (
            actor_type <> 'DEVICE'
            OR device_id IS NOT NULL
        ),

    CONSTRAINT security_events_type_valid
        CHECK (
            event_type ~ '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$'
        ),

    CONSTRAINT security_events_severity_valid
        CHECK (
            severity IN (
                'INFO',
                'LOW',
                'MEDIUM',
                'HIGH',
                'CRITICAL'
            )
        ),

    CONSTRAINT security_events_outcome_valid
        CHECK (
            outcome IN (
                'DETECTED',
                'BLOCKED',
                'FAILED',
                'SUCCEEDED',
                'REVIEW_REQUIRED'
            )
        ),

    CONSTRAINT security_events_ip_digest_valid
        CHECK (
            source_ip_digest IS NULL
            OR octet_length(source_ip_digest) = 32
        ),

    CONSTRAINT security_events_identifier_digest_valid
        CHECK (
            identifier_digest IS NULL
            OR octet_length(identifier_digest) = 32
        ),

    CONSTRAINT security_events_metadata_valid
        CHECK (
            jsonb_typeof(safe_metadata) = 'object'
            AND octet_length(safe_metadata::TEXT) <= 8192
        )
);

CREATE INDEX security_events_company_time_idx
    ON audit.security_events (
        company_id,
        occurred_at DESC,
        id
    );

CREATE INDEX security_events_branch_time_idx
    ON audit.security_events (
        company_id,
        branch_id,
        occurred_at DESC
    );

CREATE INDEX security_events_severity_time_idx
    ON audit.security_events (
        company_id,
        severity,
        occurred_at DESC
    );

CREATE INDEX security_events_affected_user_idx
    ON audit.security_events (
        company_id,
        affected_user_id,
        occurred_at DESC
    )
    WHERE affected_user_id IS NOT NULL;

CREATE INDEX security_events_request_idx
    ON audit.security_events (request_id)
    WHERE request_id IS NOT NULL;

-- Dedicated security event requirements:
--
-- SECLOG-01: Security events are append-only.
--
-- SECLOG-02: Restrict UPDATE, DELETE and TRUNCATE
-- for ordinary application identities.
--
-- SECLOG-03: Never store raw passwords, session tokens,
-- refresh tokens, recovery codes or MFA secrets.
--
-- SECLOG-04: Use keyed HMAC digests for protected
-- IP addresses and authentication identifiers.
--
-- SECLOG-05: Keep digest keys outside the database.
--
-- SECLOG-06: Use explicit metadata allowlists.
--
-- SECLOG-07: Record refresh-token reuse detection.
--
-- SECLOG-08: Record privilege escalation attempts.
--
-- SECLOG-09: Record unauthorized branch access attempts.
--
-- SECLOG-10: Record invalid and revoked device activity.
--
-- SECLOG-11: Record suspicious authentication activity.
--
-- SECLOG-12: Record MFA failures and replay detection.
--
-- SECLOG-13: Apply bounded security-event ingestion.
--
-- SECLOG-14: Preserve critical security evidence.
--
-- SECLOG-15: Prevent logging from becoming an
-- uncontrolled denial-of-service amplification path.
--
-- SECLOG-16: Use indexed and paginated security queries.
--
-- SECLOG-17: Restrict security-event access and exports.
--
-- SECLOG-18: Monitor security-event persistence failures.
--
-- SECLOG-19: Apply approved retention and legal holds.
--
-- SECLOG-20: Preserve incident resolution history
-- through additional events rather than rewriting evidence.
--
-- Runtime grants, service enforcement and tests pending.
-- DRAFT - DO NOT EXECUTE.

-- DB-43: Approval policies

CREATE TABLE audit.approval_policies (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    action_code VARCHAR(128) NOT NULL,

    approver_permission_id UUID NOT NULL,

    required_approvals SMALLINT NOT NULL DEFAULT 1,

    expiry_minutes INTEGER NOT NULL DEFAULT 60,

    conditions_json JSONB NOT NULL DEFAULT '{}'::JSONB,

    is_mandatory BOOLEAN NOT NULL DEFAULT FALSE,

    status VARCHAR(16) NOT NULL DEFAULT 'DRAFT',

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_by UUID,

    CONSTRAINT approval_policies_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT approval_policies_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT approval_policies_permission_fk
        FOREIGN KEY (approver_permission_id)
        REFERENCES access.permissions (id)
        ON DELETE RESTRICT,

    CONSTRAINT approval_policies_creator_scope_fk
        FOREIGN KEY (company_id, created_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT approval_policies_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT approval_policies_action_valid
        CHECK (
            action_code ~ '^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$'
        ),

    CONSTRAINT approval_policies_count_valid
        CHECK (required_approvals BETWEEN 1 AND 5),

    CONSTRAINT approval_policies_expiry_valid
        CHECK (expiry_minutes BETWEEN 1 AND 10080),

    CONSTRAINT approval_policies_conditions_valid
        CHECK (
            jsonb_typeof(conditions_json) = 'object'
            AND octet_length(conditions_json::TEXT) <= 16384
        ),

    CONSTRAINT approval_policies_status_valid
        CHECK (
            status IN ('DRAFT', 'ACTIVE', 'RETIRED')
        ),

    CONSTRAINT approval_policies_version_valid
        CHECK (version > 0)
);

CREATE UNIQUE INDEX approval_policies_company_version_idx
    ON audit.approval_policies (
        company_id,
        action_code,
        version
    )
    WHERE branch_id IS NULL;

CREATE UNIQUE INDEX approval_policies_branch_version_idx
    ON audit.approval_policies (
        company_id,
        branch_id,
        action_code,
        version
    )
    WHERE branch_id IS NOT NULL;

CREATE UNIQUE INDEX approval_policies_company_active_idx
    ON audit.approval_policies (
        company_id,
        action_code
    )
    WHERE branch_id IS NULL
    AND status = 'ACTIVE';

CREATE UNIQUE INDEX approval_policies_branch_active_idx
    ON audit.approval_policies (
        company_id,
        branch_id,
        action_code
    )
    WHERE branch_id IS NOT NULL
    AND status = 'ACTIVE';

-- DB-30: Approval requests

CREATE TABLE audit.approval_requests (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,
    branch_id UUID,

    policy_id UUID NOT NULL,
    policy_version INTEGER NOT NULL,

    requester_user_id UUID NOT NULL,

    action_code VARCHAR(128) NOT NULL,

    resource_type VARCHAR(64) NOT NULL,
    resource_id UUID,

    resource_version BIGINT,

    operation_payload JSONB NOT NULL,

    payload_digest BYTEA NOT NULL,

    required_approvals SMALLINT NOT NULL,

    status VARCHAR(16) NOT NULL DEFAULT 'PENDING',

    reason TEXT NOT NULL,

    requested_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    expires_at TIMESTAMPTZ NOT NULL,

    resolved_at TIMESTAMPTZ,

    executed_at TIMESTAMPTZ,
    executed_by UUID,

    execution_reference UUID,

    version INTEGER NOT NULL DEFAULT 1,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    updated_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT approval_requests_company_fk
        FOREIGN KEY (company_id)
        REFERENCES organization.companies (id)
        ON DELETE RESTRICT,

    CONSTRAINT approval_requests_branch_scope_fk
        FOREIGN KEY (company_id, branch_id)
        REFERENCES organization.branches (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT approval_requests_policy_scope_fk
        FOREIGN KEY (company_id, policy_id)
        REFERENCES audit.approval_policies (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT approval_requests_requester_scope_fk
        FOREIGN KEY (company_id, requester_user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT approval_requests_executor_scope_fk
        FOREIGN KEY (company_id, executed_by)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT approval_requests_company_id_unique
        UNIQUE (company_id, id),

    CONSTRAINT approval_requests_requester_identity_unique
        UNIQUE (company_id, id, requester_user_id),

    CONSTRAINT approval_requests_execution_unique
        UNIQUE (execution_reference),

    CONSTRAINT approval_requests_digest_valid
        CHECK (octet_length(payload_digest) = 32),

    CONSTRAINT approval_requests_payload_valid
        CHECK (
            jsonb_typeof(operation_payload) = 'object'
            AND octet_length(operation_payload::TEXT) <= 32768
        ),

    CONSTRAINT approval_requests_count_valid
        CHECK (required_approvals BETWEEN 1 AND 5),

    CONSTRAINT approval_requests_policy_version_valid
        CHECK (policy_version > 0),

    CONSTRAINT approval_requests_resource_version_valid
        CHECK (
            resource_version IS NULL
            OR resource_version > 0
        ),

    CONSTRAINT approval_requests_version_valid
        CHECK (version > 0),

    CONSTRAINT approval_requests_reason_valid
        CHECK (
            length(btrim(reason)) > 0
            AND octet_length(reason) <= 2048
        ),

    CONSTRAINT approval_requests_expiry_valid
        CHECK (
            expires_at > requested_at
            AND expires_at <=
                requested_at + INTERVAL '168 hours'
        ),

    CONSTRAINT approval_requests_status_valid
        CHECK (
            status IN (
                'PENDING',
                'APPROVED',
                'REJECTED',
                'EXPIRED',
                'CANCELLED',
                'EXECUTED'
            )
        ),

    CONSTRAINT approval_requests_resolution_valid
        CHECK (
            (
                status = 'PENDING'
                AND resolved_at IS NULL
            )
            OR
            (
                status <> 'PENDING'
                AND resolved_at IS NOT NULL
                AND resolved_at >= requested_at
            )
        ),

    CONSTRAINT approval_requests_execution_valid
        CHECK (
            (
                status = 'EXECUTED'
                AND executed_at IS NOT NULL
                AND executed_by IS NOT NULL
                AND execution_reference IS NOT NULL
                AND executed_at >= resolved_at
                AND executed_at <= expires_at
            )
            OR
            (
                status <> 'EXECUTED'
                AND executed_at IS NULL
                AND executed_by IS NULL
                AND execution_reference IS NULL
            )
        )
);

CREATE INDEX approval_requests_pending_idx
    ON audit.approval_requests (
        company_id,
        branch_id,
        requested_at
    )
    WHERE status = 'PENDING';

CREATE INDEX approval_requests_expiry_idx
    ON audit.approval_requests (expires_at)
    WHERE status IN ('PENDING', 'APPROVED');

CREATE INDEX approval_requests_requester_idx
    ON audit.approval_requests (
        company_id,
        requester_user_id,
        requested_at DESC
    );

CREATE INDEX approval_requests_policy_idx
    ON audit.approval_requests (policy_id);

CREATE INDEX approval_requests_resource_idx
    ON audit.approval_requests (
        company_id,
        resource_type,
        resource_id
    );

-- DB-31: Approval decisions

CREATE TABLE audit.approval_decisions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),

    company_id UUID NOT NULL,

    approval_request_id UUID NOT NULL,

    requester_user_id UUID NOT NULL,
    approver_user_id UUID NOT NULL,

    decision VARCHAR(16) NOT NULL,

    payload_digest BYTEA NOT NULL,

    reason TEXT,

    decided_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    created_at TIMESTAMPTZ
        NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT approval_decisions_request_scope_fk
        FOREIGN KEY (
            company_id,
            approval_request_id,
            requester_user_id
        )
        REFERENCES audit.approval_requests (
            company_id,
            id,
            requester_user_id
        )
        ON DELETE RESTRICT,

    CONSTRAINT approval_decisions_approver_scope_fk
        FOREIGN KEY (company_id, approver_user_id)
        REFERENCES identity.users (company_id, id)
        ON DELETE RESTRICT,

    CONSTRAINT approval_decisions_independent_actor
        CHECK (
            approver_user_id <> requester_user_id
        ),

    CONSTRAINT approval_decisions_one_vote_unique
        UNIQUE (
            approval_request_id,
            approver_user_id
        ),

    CONSTRAINT approval_decisions_value_valid
        CHECK (
            decision IN ('APPROVED', 'REJECTED')
        ),

    CONSTRAINT approval_decisions_digest_valid
        CHECK (octet_length(payload_digest) = 32),

    CONSTRAINT approval_decisions_reason_valid
        CHECK (
            (
                decision <> 'REJECTED'
                OR (
                    reason IS NOT NULL
                    AND length(btrim(reason)) > 0
                )
            )
            AND (
                reason IS NULL
                OR octet_length(reason) <= 2048
            )
        )
);

CREATE INDEX approval_decisions_approver_idx
    ON audit.approval_decisions (
        company_id,
        approver_user_id,
        decided_at DESC
    );

-- Complete deferred approval relationship from Batch C.

ALTER TABLE access.user_role_assignments
    ADD CONSTRAINT user_roles_approval_scope_fk
    FOREIGN KEY (company_id, approval_request_id)
    REFERENCES audit.approval_requests (company_id, id)
    ON DELETE RESTRICT;

-- Mandatory audit and approval requirements:
--
-- AUD-01: Audit records are append-only for runtime roles.
--
-- AUD-02: Deny ordinary UPDATE, DELETE and TRUNCATE.
--
-- AUD-03: Never log passwords, raw tokens, MFA secrets,
-- encryption keys or payment card credentials.
--
-- AUD-04: Use explicit allowlists for audit snapshots.
--
-- AUD-05: Audit successful sensitive mutations in the
-- same transaction as the business operation.
--
-- AUD-06: Record denied and failed sensitive operations
-- through a separate durable audit pathway.
--
-- AUD-07: Enforce company, branch and resource scope.
--
-- AUD-08: Restrict audit access and exports.
--
-- AUD-09: Protect exported CSV against formula injection.
--
-- AUD-10: Use bounded pagination and indexed filters.
--
-- AUD-11: Apply approved retention and legal-hold policies.
--
-- AUD-12: Restrict retention operations to authorized
-- maintenance identities.
--
-- AUD-13: Never silently truncate essential audit evidence.
--
-- AUD-14: Preserve original offline occurrence timestamps
-- and distinguish central recording timestamps.
--
-- AUD-15: Validate request identifiers against API contracts.
--
-- AUD-16: Use monitoring for audit persistence failures.
--
-- APR-01: Independent approval is mandatory for
-- operations classified as requiring approval.
--
-- APR-02: Requesters cannot approve their own requests.
--
-- APR-03: Approvers require current active permission
-- and matching resource scope.
--
-- APR-04: Count only distinct authorized approvers.
--
-- APR-05: Validate policy version and applicability.
--
-- APR-06: Branch overrides cannot weaken mandatory
-- company approval requirements.
--
-- APR-07: Missing mandatory policy blocks execution.
--
-- APR-08: Bind approval to canonical operation payload,
-- resource identity, scope and resource version.
--
-- APR-09: Reject decisions with mismatched payload digests.
--
-- APR-10: Prevent mutation of approved request payloads.
--
-- APR-11: Reject expired approval requests.
--
-- APR-12: Serialize decisions under the request row lock.
--
-- APR-13: A rejection terminates the pending request.
--
-- APR-14: Revalidate approval count, approver eligibility
-- and requester authorization before execution.
--
-- APR-15: Reject execution if resource state changed.
--
-- APR-16: Consume approval atomically with the
-- protected business mutation.
--
-- APR-17: Prevent duplicate execution through
-- transaction locking and idempotency.
--
-- APR-18: Preserve terminal approval history.
--
-- APR-19: Do not reactivate rejected, expired,
-- cancelled or executed requests.
--
-- APR-20: Single-administrator deployments cannot bypass
-- independent approval requirements.
--
-- APR-21: Controlled initial administrator bootstrap
-- remains separately authorized and audited.
--
-- APR-22: Privileged approvals require online authorization.
--
-- APR-23: Approval decisions are append-only.
--
-- APR-24: Audit policy changes, requests, decisions
-- and execution outcomes.
--
-- APR-25: Approval references must match the exact
-- protected action and resource, not merely exist.
--
-- APR-26: External operations require durable execution
-- records and provider-specific idempotency handling.
--
-- APR-27: Policy versions referenced by requests must
-- remain immutable except controlled lifecycle changes.
--
-- APR-28: Finalize protected mutation pathways,
-- runtime grants and concurrency tests.
--
-- No migrations or seed records executed.

