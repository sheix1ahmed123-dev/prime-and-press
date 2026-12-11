-- Prime & Press
-- Module 01: Final integrity corrections
-- DRAFT - DO NOT EXECUTE
-- Depends on schema drafts 001 through 011.

-- FINAL-01: Preserve historical branch authority epochs.
-- A registered device may receive a new authority epoch.
-- Previous authority records must remain available.

ALTER TABLE identity.branch_servers
    DROP CONSTRAINT branch_servers_device_unique;

CREATE UNIQUE INDEX branch_servers_active_device_unique_idx
    ON identity.branch_servers (device_id)
    WHERE status = 'ACTIVE';

CREATE INDEX branch_servers_device_history_idx
    ON identity.branch_servers (
        device_id,
        authority_epoch DESC
    );

-- FINAL-02: Explicit scope requirements for sequenced events.

ALTER TABLE platform.outbox_events
    ADD CONSTRAINT outbox_authority_branch_required
    CHECK (
        authority_epoch IS NULL
        OR branch_id IS NOT NULL
    );

ALTER TABLE platform.inbox_events
    ADD CONSTRAINT inbox_authority_branch_required
    CHECK (
        authority_epoch IS NULL
        OR branch_id IS NOT NULL
    );

-- FINAL-03: Protect historical currency precision.

CREATE FUNCTION configuration.protect_currency_identity()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $function$
BEGIN
    IF NEW.code IS DISTINCT FROM OLD.code
       OR NEW.minor_unit_digits IS DISTINCT
          FROM OLD.minor_unit_digits THEN
        RAISE EXCEPTION
            'Currency identity and precision are immutable';
    END IF;

    RETURN NEW;
END;
$function$;

CREATE TRIGGER currencies_protect_identity_trigger
BEFORE UPDATE ON configuration.currencies
FOR EACH ROW
EXECUTE FUNCTION configuration.protect_currency_identity();

-- FINAL-04: Protect document numbering identity.

CREATE FUNCTION configuration.protect_sequence_identity()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $function$
BEGIN
    IF NEW.id IS DISTINCT FROM OLD.id
       OR NEW.company_id IS DISTINCT FROM OLD.company_id
       OR NEW.branch_id IS DISTINCT FROM OLD.branch_id
       OR NEW.document_type IS DISTINCT FROM OLD.document_type
       OR NEW.series IS DISTINCT FROM OLD.series
       OR NEW.is_fiscal IS DISTINCT FROM OLD.is_fiscal
       OR NEW.prefix IS DISTINCT FROM OLD.prefix
       OR NEW.number_width IS DISTINCT FROM OLD.number_width
       OR NEW.next_number < OLD.next_number THEN
        RAISE EXCEPTION
            'Invalid document sequence mutation';
    END IF;

    RETURN NEW;
END;
$function$;

CREATE TRIGGER document_sequences_protect_identity_trigger
BEFORE UPDATE ON configuration.document_sequences
FOR EACH ROW
EXECUTE FUNCTION configuration.protect_sequence_identity();

-- FINAL-05: Protect append-only records.

CREATE FUNCTION audit.reject_history_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $function$
BEGIN
    RAISE EXCEPTION
        'Append-only history cannot be modified';
END;
$function$;

CREATE TRIGGER audit_events_append_only_trigger
BEFORE UPDATE OR DELETE ON audit.audit_events
FOR EACH ROW
EXECUTE FUNCTION audit.reject_history_mutation();

CREATE TRIGGER security_events_append_only_trigger
BEFORE UPDATE OR DELETE ON audit.security_events
FOR EACH ROW
EXECUTE FUNCTION audit.reject_history_mutation();

CREATE TRIGGER approval_decisions_append_only_trigger
BEFORE UPDATE OR DELETE ON audit.approval_decisions
FOR EACH ROW
EXECUTE FUNCTION audit.reject_history_mutation();

-- FINAL-06: Protect branch authority identity.

CREATE FUNCTION identity.protect_branch_authority()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $function$
BEGIN
    IF NEW.id IS DISTINCT FROM OLD.id
       OR NEW.company_id IS DISTINCT FROM OLD.company_id
       OR NEW.branch_id IS DISTINCT FROM OLD.branch_id
       OR NEW.device_id IS DISTINCT FROM OLD.device_id
       OR NEW.authority_epoch IS DISTINCT
          FROM OLD.authority_epoch THEN
        RAISE EXCEPTION
            'Branch authority identity is immutable';
    END IF;

    IF OLD.status IN ('INACTIVE', 'REVOKED')
       AND NEW.status IS DISTINCT FROM OLD.status THEN
        RAISE EXCEPTION
            'Terminal branch authority cannot be reactivated';
    END IF;

    RETURN NEW;
END;
$function$;

CREATE TRIGGER branch_servers_protect_authority_trigger
BEFORE UPDATE ON identity.branch_servers
FOR EACH ROW
EXECUTE FUNCTION identity.protect_branch_authority();

-- FINAL-07: Explicit function privilege restrictions.

REVOKE ALL ON FUNCTION
    configuration.protect_currency_identity()
FROM PUBLIC;

REVOKE ALL ON FUNCTION
    configuration.protect_sequence_identity()
FROM PUBLIC;

REVOKE ALL ON FUNCTION
    audit.reject_history_mutation()
FROM PUBLIC;

REVOKE ALL ON FUNCTION
    identity.protect_branch_authority()
FROM PUBLIC;

-- Mandatory implementation and validation gates.

-- GATE-01: Provision owner and migration roles before migrations.
-- GATE-02: Create objects under the designated owner role.
-- GATE-03: Prevent runtime inheritance of owner privileges.
-- GATE-04: Remove unauthorized database and schema privileges.
-- GATE-05: Verify all effective grants and role memberships.
-- GATE-06: Keep authentication credentials isolated.
-- GATE-07: Complete operation-specific write grants.
-- GATE-08: Protect terminal session and token states.
-- GATE-09: Protect issued document and reservation history.
-- GATE-10: Protect published tax and approval policy versions.
-- GATE-11: Enforce active branch membership transactionally.
-- GATE-12: Serialize last Super Admin invariant changes.
-- GATE-13: Consume independent approvals atomically.
-- GATE-14: Validate reservation ranges and issuing authority.
-- GATE-15: Preserve legitimate historical offline events.
-- GATE-16: Validate nullable foreign-key scope and resource access.
-- GATE-17: Verify branch authority replacement concurrency.
-- GATE-18: Enforce permanent financial idempotency.
-- GATE-19: Preserve immutable audit and recovery evidence.
-- GATE-20: Prevent runtime TRUNCATE and unauthorized DELETE.
-- GATE-21: Test all SQL drafts on a disposable database.
-- GATE-22: Verify PostgreSQL 18 and 19 compatibility.
-- GATE-23: Verify Prisma custom migration compatibility.
-- GATE-24: Preserve partial indexes and exclusion constraints.
-- GATE-25: Preserve generated columns and database triggers.
-- GATE-26: Detect schema drift before deployment.
-- GATE-27: Use an explicitly provisioned shadow database.
-- GATE-28: Never grant CREATEDB to application runtime.
-- GATE-29: Keep combined API and auth connections within five.
-- GATE-30: Keep initial worker connections within two.
-- GATE-31: Apply bounded runtime query and lock timeouts.
-- GATE-32: Verify representative query execution plans.
-- GATE-33: Execute negative privilege and authorization tests.
-- GATE-34: Execute concurrent mutation and rollback tests.
-- GATE-35: Execute backup and isolated restore verification.
-- GATE-36: Execute representative server load testing.
-- GATE-37: Verify production TLS and secret management.
-- GATE-38: Document migration recovery procedures.
-- GATE-39: Keep unverified integrations disabled.
-- GATE-40: Do not claim production readiness without evidence.

-- Final approval is required before migration execution.
