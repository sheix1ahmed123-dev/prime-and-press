-- Prime & Press
-- Module 01: Configuration and approval integrity
-- Status: DRAFT - DO NOT EXECUTE
-- Depends on schema drafts 001 through 008.
-- Extension availability and privileges must be verified
-- before approved migrations.

CREATE EXTENSION IF NOT EXISTS btree_gist;

-- INT-C01: Published tax period integrity.
-- Half-open periods allow adjacent rules without overlap.
-- NULL effective_to represents an unbounded upper limit.

ALTER TABLE configuration.tax_rules
    ADD CONSTRAINT tax_rules_retired_verified
    CHECK (
        status <> 'RETIRED'
        OR verification_status = 'VERIFIED'
    );

ALTER TABLE configuration.tax_rules
    ADD CONSTRAINT tax_rules_company_period_no_overlap
    EXCLUDE USING gist (
        company_id WITH =,
        tax_group_id WITH =,
        tax_code WITH =,
        tstzrange(
            effective_from,
            effective_to,
            '[)'
        ) WITH &&
    )
    WHERE (
        branch_id IS NULL
        AND status IN ('ACTIVE', 'RETIRED')
    );

ALTER TABLE configuration.tax_rules
    ADD CONSTRAINT tax_rules_branch_period_no_overlap
    EXCLUDE USING gist (
        company_id WITH =,
        branch_id WITH =,
        tax_group_id WITH =,
        tax_code WITH =,
        tstzrange(
            effective_from,
            effective_to,
            '[)'
        ) WITH &&
    )
    WHERE (
        branch_id IS NOT NULL
        AND status IN ('ACTIVE', 'RETIRED')
    );

ALTER TABLE configuration.tax_rules
    ADD CONSTRAINT tax_rules_verification_time_valid
    CHECK (
        verified_at IS NULL
        OR verified_at >= created_at
    );

-- INT-C02: Reserved numbering ranges.
-- Include historical reservations to prevent reuse.

ALTER TABLE configuration.sequence_reservations
    ADD CONSTRAINT sequence_reservations_no_overlap
    EXCLUDE USING gist (
        sequence_id WITH =,
        int8range(
            range_start,
            range_end,
            '[]'
        ) WITH &&
    );

-- INT-C03: Bind reservation to a known branch authority.

ALTER TABLE configuration.sequence_reservations
    ADD CONSTRAINT sequence_reservations_authority_fk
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

-- INT-C04: Exact reservation and issuing-device binding.

ALTER TABLE configuration.sequence_reservations
    ADD CONSTRAINT sequence_reservations_device_binding_unique
    UNIQUE (
        company_id,
        branch_id,
        sequence_id,
        id,
        device_id
    );

ALTER TABLE configuration.issued_document_numbers
    ADD CONSTRAINT issued_numbers_reservation_device_fk
    FOREIGN KEY (
        company_id,
        branch_id,
        sequence_id,
        reservation_id,
        device_id
    )
    REFERENCES configuration.sequence_reservations (
        company_id,
        branch_id,
        sequence_id,
        id,
        device_id
    )
    ON DELETE RESTRICT;

-- INT-C05: Bind fiscal classification and document type
-- to the originating sequence.

ALTER TABLE configuration.document_sequences
    ADD CONSTRAINT document_sequences_identity_unique
    UNIQUE (
        company_id,
        branch_id,
        id,
        document_type,
        is_fiscal
    );

ALTER TABLE configuration.issued_document_numbers
    ADD COLUMN document_type VARCHAR(32) NOT NULL,
    ADD COLUMN is_fiscal BOOLEAN NOT NULL;

ALTER TABLE configuration.issued_document_numbers
    ADD CONSTRAINT issued_numbers_sequence_identity_fk
    FOREIGN KEY (
        company_id,
        branch_id,
        sequence_id,
        document_type,
        is_fiscal
    )
    REFERENCES configuration.document_sequences (
        company_id,
        branch_id,
        id,
        document_type,
        is_fiscal
    )
    ON DELETE RESTRICT;

-- Conservative internal fiscal identifier uniqueness.
-- Applicable regulatory namespaces still require verification.

CREATE UNIQUE INDEX issued_numbers_fiscal_company_unique_idx
    ON configuration.issued_document_numbers (
        company_id,
        document_number
    )
    WHERE is_fiscal = TRUE;

-- One document of each type per business resource.
-- Replacements require a distinct business resource.

CREATE UNIQUE INDEX issued_numbers_resource_type_unique_idx
    ON configuration.issued_document_numbers (
        company_id,
        document_type,
        resource_type,
        resource_id
    );

ALTER TABLE configuration.issued_document_numbers
    ADD CONSTRAINT issued_numbers_void_reason_size
    CHECK (
        void_reason IS NULL
        OR octet_length(void_reason) <= 2048
    );

-- INT-C06: Approval policies must use staff permissions.

ALTER TABLE audit.approval_policies
    ADD COLUMN approver_identity_domain VARCHAR(16)
        NOT NULL DEFAULT 'STAFF';

ALTER TABLE audit.approval_policies
    ADD CONSTRAINT approval_policies_staff_domain_only
    CHECK (
        approver_identity_domain = 'STAFF'
    );

ALTER TABLE audit.approval_policies
    ADD CONSTRAINT approval_policies_permission_domain_fk
    FOREIGN KEY (
        approver_permission_id,
        approver_identity_domain
    )
    REFERENCES access.permissions (
        id,
        identity_domain
    )
    ON DELETE RESTRICT;

-- INT-C07: Bind requests to exact policy identity.

ALTER TABLE audit.approval_policies
    ADD CONSTRAINT approval_policies_exact_version_unique
    UNIQUE (
        company_id,
        id,
        version,
        action_code,
        required_approvals
    );

ALTER TABLE audit.approval_requests
    ADD CONSTRAINT approval_requests_exact_policy_fk
    FOREIGN KEY (
        company_id,
        policy_id,
        policy_version,
        action_code,
        required_approvals
    )
    REFERENCES audit.approval_policies (
        company_id,
        id,
        version,
        action_code,
        required_approvals
    )
    ON DELETE RESTRICT;

-- INT-C08: Bind each approval decision to exact payload.

ALTER TABLE audit.approval_requests
    ADD CONSTRAINT approval_requests_exact_payload_unique
    UNIQUE (
        company_id,
        id,
        requester_user_id,
        payload_digest
    );

ALTER TABLE audit.approval_decisions
    ADD CONSTRAINT approval_decisions_exact_payload_fk
    FOREIGN KEY (
        company_id,
        approval_request_id,
        requester_user_id,
        payload_digest
    )
    REFERENCES audit.approval_requests (
        company_id,
        id,
        requester_user_id,
        payload_digest
    )
    ON DELETE RESTRICT;

-- INT-C09: Prevent approval reuse for role assignments.
-- One approval authorizes one exact role assignment.

CREATE UNIQUE INDEX user_roles_approval_once_idx
    ON access.user_role_assignments (
        approval_request_id
    )
    WHERE approval_request_id IS NOT NULL;

-- INT-C10: Approval resolution timestamps.

ALTER TABLE audit.approval_requests
    ADD CONSTRAINT approval_requests_resolution_expiry_valid
    CHECK (
        status NOT IN ('APPROVED', 'REJECTED', 'EXECUTED')
        OR resolved_at <= expires_at
    );

ALTER TABLE audit.approval_requests
    ADD CONSTRAINT approval_requests_expired_time_valid
    CHECK (
        status <> 'EXPIRED'
        OR resolved_at >= expires_at
    );

-- INT-C11: Audit branch/device relationship.

ALTER TABLE audit.audit_events
    ADD CONSTRAINT audit_events_branch_device_scope_fk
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
    ON DELETE RESTRICT;

-- Mandatory transactional implementation requirements.

-- FININT-01: Validate tax configuration using verified
-- regulatory sources and authorized reviewers.

-- FININT-02: Resolve branch tax overrides deterministically.
-- A missing required tax rule must block finalization.

-- FININT-03: Preserve published tax rule identity, rate,
-- calculation mode and verification evidence.

-- FININT-04: Retire published tax rules only through
-- controlled lifecycle operations.

-- FININT-05: Use half-open tax periods consistently.

-- FININT-06: Snapshot applicable tax versions and
-- calculated amounts onto finalized sales.

-- FININT-07: Use exact decimal and integer money arithmetic.

-- FININT-08: Validate typed configuration values and
-- reject unknown keys and embedded secrets.

-- FININT-09: Prevent branch settings and feature flags
-- from weakening mandatory security controls.

-- FININT-10: Allocate online document numbers under
-- the owning sequence row lock.

-- FININT-11: Reserve offline ranges under the same
-- sequence row lock and advance the high-water mark.

-- FININT-12: Never decrease the high-water mark or
-- recycle expired, revoked or exhausted reservations.

-- FININT-13: Reject reservation ranges intersecting
-- previously issued online document numbers.

-- FININT-14: Validate issued numbers against the exact
-- reservation range, device and authority epoch.

-- FININT-15: Prevent online allocation from using
-- numbers belonging to offline reservations.

-- FININT-16: Reject stale authority for new allocations.
-- Previously legitimate offline issues must be
-- reconciled without silently discarding evidence.

-- FININT-17: Verify device and branch-server authorization
-- before allocating or consuming reserved numbers.

-- FININT-18: Prevent counter overflow and display truncation.

-- FININT-19: Preserve issued and voided numbering identities.
-- Never delete them to make a number reusable.

-- FININT-20: Validate rendered document identifiers.
-- Verify fiscal numbering rules before production use.

-- FININT-21: Keep fiscal offline issuance disabled
-- until applicable regulatory rules are verified.

-- FININT-22: Treat sequence identity and fiscal
-- classification as immutable after allocation.

-- FININT-23: Validate exact approval policy scope,
-- current applicability and required permission.

-- FININT-24: Preserve published approval policy versions.
-- Changes require a new policy version record.

-- FININT-25: Branch policies cannot weaken mandatory
-- company-level approval requirements.

-- FININT-26: Bind canonical payload digest to action,
-- resource, resource version and authorization scope.

-- FININT-27: Prevent approval request payload mutation
-- after submission.

-- FININT-28: Lock the approval request before accepting
-- any decision and verify the decision timestamp.

-- FININT-29: Reject self-approval and count only
-- distinct currently authorized approvers.

-- FININT-30: Revalidate requester and approver
-- authorization before protected execution.

-- FININT-31: Validate approval expiry against trusted
-- server time, not only stored status.

-- FININT-32: Consume the approval atomically with
-- the protected business mutation and audit event.

-- FININT-33: Reject repeated approval execution across
-- different resources or protected operation types.

-- FININT-34: Preserve terminal approval states and
-- append-only approval decisions.

-- FININT-35: Validate resource version before execution.
-- Changed resources require fresh approval.

-- FININT-36: Keep privileged approvals online-only
-- except separately approved emergency procedures.

-- FININT-37: Record successful sensitive operations
-- and their audit events in the same transaction.

-- FININT-38: Persist denied operations through a
-- separate durable security and audit pathway.

-- FININT-39: Protect audit records, approval decisions
-- and numbering history with runtime database grants.

-- FININT-40: Test overlap rejection, concurrent allocation,
-- stale authority, approval reuse, payload mismatch,
-- rollback safety and historical record preservation.

-- SQL execution and migrations are not authorized.
