-- Prime & Press
-- Module 01: History and terminal-state protection
-- DRAFT - DO NOT EXECUTE WITHOUT APPROVAL
-- Depends on drafts 001 through 013.

CREATE FUNCTION identity.protect_auth_history()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
DECLARE
    old_row jsonb := to_jsonb(OLD);
    new_row jsonb := to_jsonb(NEW);
    field_name text;
BEGIN
    FOREACH field_name IN ARRAY ARRAY[
        'id', 'company_id', 'user_id',
        'session_id', 'authenticator_id',
        'token_digest', 'code_digest',
        'parent_token_id', 'family_id',
        'expires_at', 'created_at', 'created_by'
    ]
    LOOP
        IF old_row -> field_name
           IS DISTINCT FROM new_row -> field_name
        THEN
            RAISE EXCEPTION
                'Authentication history identity is immutable';
        END IF;
    END LOOP;

    FOREACH field_name IN ARRAY ARRAY[
        'used_at', 'consumed_at', 'revoked_at'
    ]
    LOOP
        IF old_row ->> field_name IS NOT NULL
           AND old_row -> field_name
               IS DISTINCT FROM new_row -> field_name
        THEN
            RAISE EXCEPTION
                'Terminal authentication timestamp is immutable';
        END IF;
    END LOOP;

    IF TG_TABLE_NAME = 'sessions' THEN
        IF OLD.status <> 'ACTIVE'
           AND NEW.status = 'ACTIVE'
        THEN
            RAISE EXCEPTION
                'Terminal session cannot be reactivated';
        END IF;
    END IF;

    IF TG_TABLE_NAME = 'mfa_authenticators' THEN
        IF OLD.status = 'REVOKED'
           AND NEW.status <> 'REVOKED'
        THEN
            RAISE EXCEPTION
                'Revoked authenticator cannot be reactivated';
        END IF;

        IF OLD.last_used_step IS NOT NULL
           AND (
               NEW.last_used_step IS NULL
               OR NEW.last_used_step < OLD.last_used_step
           )
        THEN
            RAISE EXCEPTION
                'MFA replay counter cannot decrease';
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_invitation_history
BEFORE UPDATE ON identity.user_invitations
FOR EACH ROW
EXECUTE FUNCTION identity.protect_auth_history();

CREATE TRIGGER protect_session_history
BEFORE UPDATE ON identity.sessions
FOR EACH ROW
EXECUTE FUNCTION identity.protect_auth_history();

CREATE TRIGGER protect_refresh_history
BEFORE UPDATE ON identity.refresh_tokens
FOR EACH ROW
EXECUTE FUNCTION identity.protect_auth_history();

CREATE TRIGGER protect_reset_history
BEFORE UPDATE ON identity.password_reset_tokens
FOR EACH ROW
EXECUTE FUNCTION identity.protect_auth_history();

CREATE TRIGGER protect_mfa_history
BEFORE UPDATE ON identity.mfa_authenticators
FOR EACH ROW
EXECUTE FUNCTION identity.protect_auth_history();

CREATE TRIGGER protect_recovery_code_history
BEFORE UPDATE ON identity.mfa_recovery_codes
FOR EACH ROW
EXECUTE FUNCTION identity.protect_auth_history();

-- Protect immutable event envelopes.

CREATE FUNCTION platform.protect_event_history()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
DECLARE
    mutable_fields text[];
BEGIN
    IF TG_TABLE_NAME = 'outbox_events' THEN
        mutable_fields := ARRAY[
            'status', 'attempts', 'next_attempt_at',
            'lease_owner', 'lease_token',
            'lease_expires_at', 'last_error_code',
            'acknowledged_at', 'updated_at'
        ];
    ELSE
        mutable_fields := ARRAY[
            'status', 'attempts', 'processed_at',
            'last_error_code', 'updated_at'
        ];
    END IF;

    IF (to_jsonb(OLD) - mutable_fields)
       IS DISTINCT FROM
       (to_jsonb(NEW) - mutable_fields)
    THEN
        RAISE EXCEPTION
            'Event identity and payload are immutable';
    END IF;

    IF NEW.attempts < OLD.attempts THEN
        RAISE EXCEPTION
            'Event attempt counter cannot decrease';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_outbox_history
BEFORE UPDATE ON platform.outbox_events
FOR EACH ROW
EXECUTE FUNCTION platform.protect_event_history();

CREATE TRIGGER protect_inbox_history
BEFORE UPDATE ON platform.inbox_events
FOR EACH ROW
EXECUTE FUNCTION platform.protect_event_history();

-- Issued document identity and history.

CREATE FUNCTION configuration.protect_issued_history()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = pg_catalog
AS $$
DECLARE
    mutable_fields text[] := ARRAY[
        'status', 'voided_at', 'voided_by',
        'void_reason', 'updated_at'
    ];
BEGIN
    IF TG_OP = 'DELETE' THEN
        RAISE EXCEPTION
            'Issued document history cannot be deleted';
    END IF;

    IF (to_jsonb(OLD) - mutable_fields)
       IS DISTINCT FROM
       (to_jsonb(NEW) - mutable_fields)
    THEN
        RAISE EXCEPTION
            'Issued document identity is immutable';
    END IF;

    IF OLD.status = 'VOIDED'
       AND NEW IS DISTINCT FROM OLD
    THEN
        RAISE EXCEPTION
            'Voided document history is immutable';
    END IF;

    RETURN NEW;
END;
$$;

CREATE TRIGGER protect_issued_document_history
BEFORE UPDATE OR DELETE
ON configuration.issued_document_numbers
FOR EACH ROW
EXECUTE FUNCTION configuration.protect_issued_history();

-- Recovery verification evidence is append-only.

CREATE TRIGGER protect_recovery_verification_history
BEFORE UPDATE OR DELETE
ON platform.recovery_verifications
FOR EACH ROW
EXECUTE FUNCTION audit.reject_history_mutation();

REVOKE ALL ON FUNCTION
    identity.protect_auth_history()
FROM PUBLIC;

REVOKE ALL ON FUNCTION
    platform.protect_event_history()
FROM PUBLIC;

REVOKE ALL ON FUNCTION
    configuration.protect_issued_history()
FROM PUBLIC;

-- Additional reservation, published tax and approval
-- version protections require lifecycle review.
--
-- No application migration authorized.
