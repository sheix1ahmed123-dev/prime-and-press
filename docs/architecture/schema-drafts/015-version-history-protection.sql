-- Prime & Press
-- Module 01: Final version and reservation history protection
-- DRAFT - DO NOT EXECUTE WITHOUT APPROVAL
-- Depends on drafts 001 through 014.

CREATE FUNCTION configuration.protect_reservation_history()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
DECLARE
    mutable_fields text[] := ARRAY[
        'next_number',
        'status',
        'closed_at',
        'updated_at'
    ];
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Reservation history cannot be deleted';
    END IF;

    IF (to_jsonb(OLD) - mutable_fields)
       IS DISTINCT FROM
       (to_jsonb(NEW) - mutable_fields)
    THEN
        RAISE EXCEPTION
            'Reservation identity and range are immutable';
    END IF;

    IF NEW.next_number < OLD.next_number THEN
        RAISE EXCEPTION
            'Reservation counter cannot decrease';
    END IF;

    IF OLD.status <> 'ACTIVE'
       AND NEW IS DISTINCT FROM OLD
    THEN
        RAISE EXCEPTION
            'Closed reservation cannot be modified';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_reservation_history
BEFORE UPDATE OR DELETE
ON configuration.sequence_reservations
FOR EACH ROW
EXECUTE FUNCTION configuration.protect_reservation_history();


CREATE FUNCTION configuration.protect_tax_rule_history()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
DECLARE
    mutable_fields text[] := ARRAY[
        'status',
        'effective_to',
        'updated_at'
    ];
BEGIN
    IF TG_OP = 'DELETE' THEN
        IF OLD.status <> 'DRAFT' THEN
            RAISE EXCEPTION
                'Published tax rule cannot be deleted';
        END IF;

        RETURN OLD;
    END IF;

    IF OLD.status = 'RETIRED'
       AND NEW IS DISTINCT FROM OLD
    THEN
        RAISE EXCEPTION
            'Retired tax rule is immutable';
    END IF;

    IF OLD.status = 'ACTIVE' THEN
        IF NEW.status NOT IN ('ACTIVE', 'RETIRED') THEN
            RAISE EXCEPTION
                'Published tax rule cannot return to draft';
        END IF;

        IF (to_jsonb(OLD) - mutable_fields)
           IS DISTINCT FROM
           (to_jsonb(NEW) - mutable_fields)
        THEN
            RAISE EXCEPTION
                'Published tax rule terms are immutable';
        END IF;

        IF NEW.effective_to
           IS DISTINCT FROM OLD.effective_to
        THEN
            IF NEW.status <> 'RETIRED'
               OR OLD.effective_to IS NOT NULL
               OR NEW.effective_to IS NULL
               OR NEW.effective_to < CURRENT_TIMESTAMP
            THEN
                RAISE EXCEPTION
                    'Invalid published tax period modification';
            END IF;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_tax_rule_history
BEFORE UPDATE OR DELETE
ON configuration.tax_rules
FOR EACH ROW
EXECUTE FUNCTION configuration.protect_tax_rule_history();


CREATE FUNCTION audit.protect_approval_policy_history()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
DECLARE
    mutable_fields text[] := ARRAY[
        'status',
        'updated_at'
    ];
BEGIN
    IF TG_OP = 'DELETE' THEN
        IF OLD.status <> 'DRAFT' THEN
            RAISE EXCEPTION
                'Published approval policy cannot be deleted';
        END IF;

        RETURN OLD;
    END IF;

    IF OLD.status = 'RETIRED'
       AND NEW IS DISTINCT FROM OLD
    THEN
        RAISE EXCEPTION
            'Retired approval policy is immutable';
    END IF;

    IF OLD.status = 'ACTIVE' THEN
        IF NEW.status NOT IN ('ACTIVE', 'RETIRED') THEN
            RAISE EXCEPTION
                'Published approval policy cannot return to draft';
        END IF;

        IF (to_jsonb(OLD) - mutable_fields)
           IS DISTINCT FROM
           (to_jsonb(NEW) - mutable_fields)
        THEN
            RAISE EXCEPTION
                'Published approval policy terms are immutable';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_approval_policy_history
BEFORE UPDATE OR DELETE
ON audit.approval_policies
FOR EACH ROW
EXECUTE FUNCTION audit.protect_approval_policy_history();


REVOKE ALL ON FUNCTION
    configuration.protect_reservation_history()
FROM PUBLIC;

REVOKE ALL ON FUNCTION
    configuration.protect_tax_rule_history()
FROM PUBLIC;

REVOKE ALL ON FUNCTION
    audit.protect_approval_policy_history()
FROM PUBLIC;

-- Service-level authorization, effective-date validation,
-- historical offline reconciliation and approval consumption
-- remain mandatory implementation requirements.
--
-- No application migration authorized.
