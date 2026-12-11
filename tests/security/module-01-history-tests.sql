BEGIN;

SET LOCAL statement_timeout = '5s';
SET LOCAL lock_timeout = '2s';
SET LOCAL idle_in_transaction_session_timeout = '10s';

DO $$
DECLARE
    r record;
    occupied boolean;
    checked integer := 0;
BEGIN
    IF current_database() <> 'prime_and_press_validation'
       OR session_user <> 'postgres'
    THEN
        RAISE EXCEPTION 'Unsafe database connection';
    END IF;

    FOR r IN
        SELECT schemaname, tablename
        FROM pg_tables
        WHERE schemaname IN (
            'organization', 'identity', 'access',
            'configuration', 'audit', 'platform'
        )
    LOOP
        EXECUTE format(
            'SELECT EXISTS (SELECT 1 FROM %I.%I)',
            r.schemaname, r.tablename
        ) INTO occupied;

        IF occupied THEN
            RAISE EXCEPTION 'Validation database is not empty';
        END IF;

        checked := checked + 1;
    END LOOP;

    IF checked <> 43 THEN
        RAISE EXCEPTION 'Unexpected table count';
    END IF;
END;
$$;

SET LOCAL ROLE prime_press_owner;

DO $$
DECLARE
    cid uuid := gen_random_uuid();
    uid uuid := gen_random_uuid();
    sid uuid := gen_random_uuid();
    iid uuid := gen_random_uuid();
    rid uuid := gen_random_uuid();
    tid uuid := gen_random_uuid();
    oid uuid := gen_random_uuid();
    inid uuid := gen_random_uuid();
    mid uuid := gen_random_uuid();
    rcid uuid := gen_random_uuid();

    test_case record;
    rejected boolean;
    error_message text;
    passed integer := 0;
BEGIN
    INSERT INTO configuration.currencies
        (code, name, symbol, minor_unit_digits)
    VALUES ('XTS', 'Test currency', 'T', 2);

    INSERT INTO organization.companies
        (id, name, code, country_code, default_currency)
    VALUES
        (cid, 'Security Test', 'SEC_TEST', 'PK', 'XTS');

    INSERT INTO identity.users
        (id, company_id, email, normalized_email,
         display_name, status, activated_at)
    VALUES
        (uid, cid, 'security@example.invalid',
         'security@example.invalid',
         'Test User', 'ACTIVE', now());

    INSERT INTO identity.sessions
        (id, company_id, user_id,
         auth_version, expires_at)
    VALUES
        (sid, cid, uid, 1,
         now() + interval '1 hour');

    INSERT INTO identity.user_invitations
        (id, company_id, user_id,
         token_digest, expires_at)
    VALUES
        (iid, cid, uid,
         decode(repeat('11',32),'hex'),
         now() + interval '1 hour');

    INSERT INTO identity.password_reset_tokens
        (id, company_id, user_id,
         token_digest, expires_at)
    VALUES
        (rid, cid, uid,
         decode(repeat('22',32),'hex'),
         now() + interval '10 minutes');

    INSERT INTO identity.refresh_tokens
        (id, company_id, session_id,
         token_digest, expires_at)
    VALUES
        (tid, cid, sid,
         decode(repeat('33',32),'hex'),
         now() + interval '30 minutes');

    INSERT INTO identity.mfa_authenticators
        (id, company_id, user_id,
         encrypted_secret, encryption_nonce,
         encryption_tag, key_version,
         status, confirmed_at, last_used_step)
    VALUES
        (mid, cid, uid,
         decode(repeat('ab',32),'hex'),
         decode(repeat('44',12),'hex'),
         decode(repeat('55',16),'hex'),
         1, 'ACTIVE', now(), 100);

    INSERT INTO identity.mfa_recovery_codes
        (id, company_id, authenticator_id, code_digest)
    VALUES
        (rcid, cid, mid,
         decode(repeat('66',32),'hex'));

    INSERT INTO platform.outbox_events
        (id, company_id, event_type,
         aggregate_type, aggregate_id,
         aggregate_version, payload, payload_digest)
    VALUES
        (oid, cid, 'test.created', 'test', uid, 1,
         '{}'::jsonb, decode(repeat('77',32),'hex'));

    INSERT INTO platform.inbox_events
        (id, company_id, event_id, consumer_name,
         event_type, schema_version,
         aggregate_type, aggregate_id, aggregate_version,
         occurred_at, payload, payload_digest)
    VALUES
        (inid, cid, oid, 'security-test',
         'test.created', 1,
         'test', uid, 1,
         now(), '{}'::jsonb,
         decode(repeat('77',32),'hex'));

    RAISE NOTICE 'Synthetic fixtures: CREATED';

    -- Allowed operations.

    UPDATE identity.sessions
    SET status = 'REVOKED', revoked_at = now()
    WHERE id = sid;

    UPDATE identity.user_invitations
    SET used_at = now()
    WHERE id = iid;

    UPDATE identity.password_reset_tokens
    SET used_at = now()
    WHERE id = rid;

    UPDATE identity.refresh_tokens
    SET consumed_at = now()
    WHERE id = tid;

    UPDATE identity.mfa_authenticators
    SET last_used_step = 101
    WHERE id = mid;

    UPDATE identity.mfa_recovery_codes
    SET used_at = now()
    WHERE id = rcid;

    UPDATE platform.outbox_events
    SET attempts = 1
    WHERE id = oid;

    UPDATE platform.inbox_events
    SET attempts = 1
    WHERE id = inid;

    IF NOT EXISTS (
        SELECT 1 FROM identity.sessions
        WHERE id = sid AND status = 'REVOKED'
    ) OR NOT EXISTS (
        SELECT 1 FROM identity.user_invitations
        WHERE id = iid AND used_at IS NOT NULL
    ) OR NOT EXISTS (
        SELECT 1 FROM identity.password_reset_tokens
        WHERE id = rid AND used_at IS NOT NULL
    ) OR NOT EXISTS (
        SELECT 1 FROM identity.refresh_tokens
        WHERE id = tid AND consumed_at IS NOT NULL
    ) OR NOT EXISTS (
        SELECT 1 FROM identity.mfa_authenticators
        WHERE id = mid AND last_used_step = 101
    ) OR NOT EXISTS (
        SELECT 1 FROM identity.mfa_recovery_codes
        WHERE id = rcid AND used_at IS NOT NULL
    ) OR NOT EXISTS (
        SELECT 1 FROM platform.outbox_events
        WHERE id = oid AND attempts = 1
    ) OR NOT EXISTS (
        SELECT 1 FROM platform.inbox_events
        WHERE id = inid AND attempts = 1
    ) THEN
        RAISE EXCEPTION 'Positive lifecycle verification failed';
    END IF;

    RAISE NOTICE 'Positive lifecycle checks: 8/8 PASS';

    -- Forbidden operations.

    FOR test_case IN
        SELECT * FROM (
            VALUES
            (
                'Session reactivation',
                format(
                    'UPDATE identity.sessions SET status=''ACTIVE'', revoked_at=NULL WHERE id=%L',
                    sid
                ),
                'Terminal authentication timestamp is immutable'
            ),
            (
                'Invitation reuse',
                format(
                    'UPDATE identity.user_invitations SET used_at=NULL WHERE id=%L',
                    iid
                ),
                'Terminal authentication timestamp is immutable'
            ),
            (
                'Password reset reuse',
                format(
                    'UPDATE identity.password_reset_tokens SET used_at=NULL WHERE id=%L',
                    rid
                ),
                'Terminal authentication timestamp is immutable'
            ),
            (
                'Refresh token reuse',
                format(
                    'UPDATE identity.refresh_tokens SET consumed_at=NULL WHERE id=%L',
                    tid
                ),
                'Terminal authentication timestamp is immutable'
            ),
            (
                'Token expiry extension',
                format(
                    'UPDATE identity.refresh_tokens SET expires_at=expires_at+interval ''1 hour'' WHERE id=%L',
                    tid
                ),
                'Authentication history identity is immutable'
            ),
            (
                'MFA counter reversal',
                format(
                    'UPDATE identity.mfa_authenticators SET last_used_step=99 WHERE id=%L',
                    mid
                ),
                'MFA replay counter cannot decrease'
            ),
            (
                'Recovery code reuse',
                format(
                    'UPDATE identity.mfa_recovery_codes SET used_at=NULL WHERE id=%L',
                    rcid
                ),
                'Terminal authentication timestamp is immutable'
            ),
            (
                'Outbox payload mutation',
                format(
                    'UPDATE platform.outbox_events SET payload=jsonb_build_object(''changed'',true) WHERE id=%L',
                    oid
                ),
                'Event identity and payload are immutable'
            ),
            (
                'Inbox payload mutation',
                format(
                    'UPDATE platform.inbox_events SET payload=jsonb_build_object(''changed'',true) WHERE id=%L',
                    inid
                ),
                'Event identity and payload are immutable'
            ),
            (
                'Outbox attempts reversal',
                format(
                    'UPDATE platform.outbox_events SET attempts=0 WHERE id=%L',
                    oid
                ),
                'Event attempt counter cannot decrease'
            ),
            (
                'Inbox attempts reversal',
                format(
                    'UPDATE platform.inbox_events SET attempts=0 WHERE id=%L',
                    inid
                ),
                'Event attempt counter cannot decrease'
            )
        ) AS tests(test_name, statement_sql, expected_error)
    LOOP
        rejected := false;

        BEGIN
            EXECUTE test_case.statement_sql;

        EXCEPTION WHEN SQLSTATE 'P0001' THEN
            GET STACKED DIAGNOSTICS
                error_message = MESSAGE_TEXT;

            IF error_message IS DISTINCT FROM
               test_case.expected_error
            THEN
                RAISE EXCEPTION
                    'Wrong rejection for %: %',
                    test_case.test_name, error_message;
            END IF;

            rejected := true;
        END;

        IF NOT rejected THEN
            RAISE EXCEPTION
                'Forbidden mutation accepted: %',
                test_case.test_name;
        END IF;

        passed := passed + 1;
    END LOOP;

    IF passed <> 11 THEN
        RAISE EXCEPTION 'Unexpected negative test count';
    END IF;

    RAISE NOTICE 'Negative security checks: 11/11 PASS';
    RAISE NOTICE 'Behavioral security checks: 19/19 PASS';
END;
$$;

ROLLBACK;

BEGIN TRANSACTION READ ONLY;

DO $$
DECLARE
    r record;
    occupied boolean;
    checked integer := 0;
BEGIN
    FOR r IN
        SELECT schemaname, tablename
        FROM pg_tables
        WHERE schemaname IN (
            'organization', 'identity', 'access',
            'configuration', 'audit', 'platform'
        )
    LOOP
        EXECUTE format(
            'SELECT EXISTS (SELECT 1 FROM %I.%I)',
            r.schemaname, r.tablename
        ) INTO occupied;

        IF occupied THEN
            RAISE EXCEPTION 'Test cleanup failed';
        END IF;

        checked := checked + 1;
    END LOOP;

    IF checked <> 43 THEN
        RAISE EXCEPTION 'Unexpected table count';
    END IF;

    RAISE NOTICE 'Test data cleanup: 43/43 tables empty';
END;
$$;

ROLLBACK;
