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
        RAISE EXCEPTION 'Unsafe database target';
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
            RAISE EXCEPTION 'Validation database not empty';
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
    brand uuid := gen_random_uuid();
    branch uuid := gen_random_uuid();
    device uuid := gen_random_uuid();
    seq uuid := gen_random_uuid();
    reservation uuid := gen_random_uuid();
    issued uuid := gen_random_uuid();
    taxgroup uuid := gen_random_uuid();
    taxrule uuid := gen_random_uuid();
    permission uuid := gen_random_uuid();
    policy uuid := gen_random_uuid();
    approval uuid := gen_random_uuid();
    backup uuid := gen_random_uuid();
    restore uuid := gen_random_uuid();
    recovery uuid := gen_random_uuid();

    test_case record;
    rejected boolean;
    error_message text;
    affected integer;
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
        (uid, cid, 'history@example.invalid',
         'history@example.invalid',
         'Test User', 'ACTIVE', now());

    INSERT INTO organization.brands
        (id, company_id, name, code)
    VALUES
        (brand, cid, 'Test Brand', 'TEST');

    INSERT INTO organization.branches
        (id, company_id, brand_id, code,
         name, country_code, currency_code)
    VALUES
        (branch, cid, brand, 'TEST',
         'Test Branch', 'PK', 'XTS');

    INSERT INTO identity.devices
        (id, company_id, branch_id,
         device_code, name, device_type)
    VALUES
        (device, cid, branch,
         'TEST_SERVER', 'Test Server', 'BRANCH_SERVER');

    INSERT INTO identity.branch_servers
        (company_id, branch_id, device_id,
         authority_epoch)
    VALUES
        (cid, branch, device, 1);

    INSERT INTO configuration.document_sequences
        (id, company_id, branch_id,
         document_type, series, prefix,
         offline_allowed, next_number)
    VALUES
        (seq, cid, branch,
         'ORDER', 'TEST', 'T-', true, 11);

    INSERT INTO configuration.sequence_reservations
        (id, company_id, branch_id, sequence_id,
         device_id, authority_epoch,
         range_start, range_end, next_number)
    VALUES
        (reservation, cid, branch, seq,
         device, 1, 1, 10, 1);

    INSERT INTO configuration.issued_document_numbers
        (id, company_id, branch_id, sequence_id,
         document_type, is_fiscal,
         number_value, document_number,
         resource_type, resource_id,
         reservation_id, device_id)
    VALUES
        (issued, cid, branch, seq,
         'ORDER', false, 1, 'T-000001',
         'order', gen_random_uuid(),
         reservation, device);

    INSERT INTO configuration.tax_groups
        (id, company_id, code, name)
    VALUES
        (taxgroup, cid, 'TEST', 'Synthetic Tax');

    INSERT INTO configuration.tax_rules
        (id, company_id, tax_group_id,
         tax_code, jurisdiction, rate,
         calculation_mode, effective_from,
         status, verification_status,
         verified_by, verified_at, source_reference)
    VALUES
        (taxrule, cid, taxgroup,
         'TEST_TAX', 'Synthetic test only', 0.10,
         'EXCLUSIVE', now() - interval '1 day',
         'ACTIVE', 'VERIFIED',
         uid, now(), 'SYNTHETIC_TEST_ONLY');

    INSERT INTO access.permissions
        (id, code, module_code, name)
    VALUES
        (permission, 'test.approve', 1, 'Test Approval');

    INSERT INTO audit.approval_policies
        (id, company_id, action_code,
         approver_permission_id,
         approver_identity_domain,
         required_approvals, expiry_minutes,
         conditions_json, is_mandatory,
         version, status)
    VALUES
        (policy, cid, 'test.approve',
         permission, 'STAFF',
         1, 60, '{}'::jsonb, true,
         1, 'ACTIVE');

    INSERT INTO audit.approval_requests
        (id, company_id, policy_id, policy_version,
         requester_user_id, action_code,
         resource_type, operation_payload,
         payload_digest, required_approvals,
         reason, expires_at)
    VALUES
        (approval, cid, policy, 1,
         uid, 'test.approve',
         'backup', '{}'::jsonb,
         decode(repeat('aa',32),'hex'), 1,
         'Synthetic test', now() + interval '1 hour');

    INSERT INTO platform.backup_jobs
        (id, company_id, backup_type, target_scope,
         source_instance_id, trigger_type)
    VALUES
        (backup, cid, 'LOGICAL', 'COMPANY',
         gen_random_uuid(), 'MANUAL');

    INSERT INTO platform.restore_requests
        (id, company_id, backup_id, requested_by,
         approval_request_id, target_environment,
         target_instance_id, reason)
    VALUES
        (restore, cid, backup, uid,
         approval, 'ISOLATED',
         gen_random_uuid(), 'Synthetic test');

    INSERT INTO platform.recovery_verifications
        (id, company_id, backup_id, restore_request_id,
         verification_type, result, duration_ms)
    VALUES
        (recovery, cid, backup, restore,
         'AUTOMATED', 'PARTIAL', 100);

    RAISE NOTICE 'Synthetic fixtures: CREATED';

    -- Negative tests against active history.

    FOR test_case IN
        SELECT * FROM (
            VALUES
            (
                'Tax rate mutation',
                format(
                    'UPDATE configuration.tax_rules SET rate=0.20 WHERE id=%L',
                    taxrule
                ),
                'Published tax rule terms are immutable'
            ),
            (
                'Tax return to draft',
                format(
                    'UPDATE configuration.tax_rules SET status=''DRAFT'' WHERE id=%L',
                    taxrule
                ),
                'Published tax rule cannot return to draft'
            ),
            (
                'Tax deletion',
                format(
                    'DELETE FROM configuration.tax_rules WHERE id=%L',
                    taxrule
                ),
                'Published tax rule cannot be deleted'
            ),
            (
                'Tax period mutation',
                format(
                    'UPDATE configuration.tax_rules SET effective_to=now()+interval ''1 day'' WHERE id=%L',
                    taxrule
                ),
                'Invalid published tax period modification'
            ),
            (
                'Policy terms mutation',
                format(
                    'UPDATE audit.approval_policies SET expiry_minutes=120 WHERE id=%L',
                    policy
                ),
                'Published approval policy terms are immutable'
            ),
            (
                'Policy return to draft',
                format(
                    'UPDATE audit.approval_policies SET status=''DRAFT'' WHERE id=%L',
                    policy
                ),
                'Published approval policy cannot return to draft'
            ),
            (
                'Policy deletion',
                format(
                    'DELETE FROM audit.approval_policies WHERE id=%L',
                    policy
                ),
                'Published approval policy cannot be deleted'
            ),
            (
                'Reservation range mutation',
                format(
                    'UPDATE configuration.sequence_reservations SET range_end=20 WHERE id=%L',
                    reservation
                ),
                'Reservation identity and range are immutable'
            ),
            (
                'Reservation deletion',
                format(
                    'DELETE FROM configuration.sequence_reservations WHERE id=%L',
                    reservation
                ),
                'Reservation history cannot be deleted'
            ),
            (
                'Issued number mutation',
                format(
                    'UPDATE configuration.issued_document_numbers SET document_number=''CHANGED'' WHERE id=%L',
                    issued
                ),
                'Issued document identity is immutable'
            ),
            (
                'Issued number deletion',
                format(
                    'DELETE FROM configuration.issued_document_numbers WHERE id=%L',
                    issued
                ),
                'Issued document history cannot be deleted'
            ),
            (
                'Recovery evidence mutation',
                format(
                    'UPDATE platform.recovery_verifications SET duration_ms=200 WHERE id=%L',
                    recovery
                ),
                'Append-only history cannot be modified'
            ),
            (
                'Recovery evidence deletion',
                format(
                    'DELETE FROM platform.recovery_verifications WHERE id=%L',
                    recovery
                ),
                'Append-only history cannot be modified'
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

    -- Positive lifecycle transitions.

    UPDATE configuration.sequence_reservations
    SET next_number = 2
    WHERE id = reservation;

    GET DIAGNOSTICS affected = ROW_COUNT;
    IF affected <> 1 THEN
        RAISE EXCEPTION 'Reservation allocation failed';
    END IF;

    UPDATE configuration.tax_rules
    SET status = 'RETIRED', effective_to = now()
    WHERE id = taxrule;

    GET DIAGNOSTICS affected = ROW_COUNT;
    IF affected <> 1 THEN
        RAISE EXCEPTION 'Tax retirement failed';
    END IF;

    UPDATE audit.approval_policies
    SET status = 'RETIRED'
    WHERE id = policy;

    GET DIAGNOSTICS affected = ROW_COUNT;
    IF affected <> 1 THEN
        RAISE EXCEPTION 'Policy retirement failed';
    END IF;

    UPDATE configuration.issued_document_numbers
    SET status = 'VOIDED',
        voided_at = now(),
        voided_by = uid,
        void_reason = 'Synthetic test'
    WHERE id = issued;

    GET DIAGNOSTICS affected = ROW_COUNT;
    IF affected <> 1 THEN
        RAISE EXCEPTION 'Document void failed';
    END IF;

    -- Verify the counter cannot move backwards.

    rejected := false;

    BEGIN
        UPDATE configuration.sequence_reservations
        SET next_number = 1
        WHERE id = reservation;
    EXCEPTION WHEN SQLSTATE 'P0001' THEN
        GET STACKED DIAGNOSTICS
            error_message = MESSAGE_TEXT;

        IF error_message <>
           'Reservation counter cannot decrease'
        THEN
            RAISE;
        END IF;

        rejected := true;
    END;

    IF NOT rejected THEN
        RAISE EXCEPTION 'Reservation counter reversal accepted';
    END IF;

    passed := passed + 1;

    UPDATE configuration.sequence_reservations
    SET status = 'REVOKED', closed_at = now()
    WHERE id = reservation;

    GET DIAGNOSTICS affected = ROW_COUNT;
    IF affected <> 1 THEN
        RAISE EXCEPTION 'Reservation closure failed';
    END IF;

    -- Terminal history must remain immutable.

    FOR test_case IN
        SELECT * FROM (
            VALUES
            (
                'Retired tax reactivation',
                format(
                    'UPDATE configuration.tax_rules SET status=''ACTIVE'' WHERE id=%L',
                    taxrule
                ),
                'Retired tax rule is immutable'
            ),
            (
                'Retired policy reactivation',
                format(
                    'UPDATE audit.approval_policies SET status=''ACTIVE'' WHERE id=%L',
                    policy
                ),
                'Retired approval policy is immutable'
            ),
            (
                'Closed reservation reactivation',
                format(
                    'UPDATE configuration.sequence_reservations SET status=''ACTIVE'', closed_at=NULL WHERE id=%L',
                    reservation
                ),
                'Closed reservation cannot be modified'
            ),
            (
                'Voided document reactivation',
                format(
                    'UPDATE configuration.issued_document_numbers SET status=''ISSUED'', voided_at=NULL, voided_by=NULL, void_reason=NULL WHERE id=%L',
                    issued
                ),
                'Voided document history is immutable'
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

    IF passed <> 18 THEN
        RAISE EXCEPTION 'Unexpected negative test count';
    END IF;

    RAISE NOTICE 'Positive lifecycle tests: 5/5 PASS';
    RAISE NOTICE 'Negative history tests: 18/18 PASS';
    RAISE NOTICE 'Final history tests: 23/23 PASS';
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

    RAISE NOTICE 'Cleanup: 43/43 tables empty';
END;
$$;

ROLLBACK;
