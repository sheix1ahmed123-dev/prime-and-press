BEGIN;

SET LOCAL statement_timeout = '15min';
SET LOCAL lock_timeout = '15s';
SET LOCAL idle_in_transaction_session_timeout = '5min';

LOCK TABLE migration_control.applied_migrations
IN ACCESS EXCLUSIVE MODE;

LOCK TABLE access.permissions, access.role_permissions
IN SHARE ROW EXCLUSIVE MODE;

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 43 THEN
        RAISE EXCEPTION 'Migration baseline changed';
    END IF;
END;
$$;

CREATE TEMP TABLE phase11_old_permissions AS
SELECT * FROM access.permissions;

CREATE TEMP TABLE phase11_old_roles AS
SELECT * FROM access.role_permissions;

CREATE TEMP TABLE phase11_old_registry AS
SELECT * FROM migration_control.applied_migrations;

CREATE TEMP TABLE phase11_expected_columns (
    table_name text NOT NULL,
    column_name text NOT NULL,
    PRIMARY KEY(table_name,column_name)
);

INSERT INTO phase11_expected_columns
(table_name,column_name)
VALUES
('providers','category'),
('providers','code'),
('providers','company_id'),
('providers','created_at'),
('providers','id'),
('providers','name'),
('providers','status'),
('provider_capabilities','company_id'),
('provider_capabilities','created_at'),
('provider_capabilities','direction'),
('provider_capabilities','id'),
('provider_capabilities','operation_code'),
('provider_capabilities','provider_id'),
('provider_capabilities','status'),
('connections','branch_id'),
('connections','company_id'),
('connections','connection_code'),
('connections','created_at'),
('connections','environment'),
('connections','id'),
('connections','provider_id'),
('connections','status'),
('connections','verification_status'),
('connection_verifications','branch_id'),
('connection_verifications','company_id'),
('connection_verifications','connection_id'),
('connection_verifications','environment'),
('connection_verifications','id'),
('connection_verifications','result'),
('connection_verifications','verified_at'),
('connection_status_history','branch_id'),
('connection_status_history','company_id'),
('connection_status_history','connection_id'),
('connection_status_history','id'),
('connection_status_history','new_status'),
('connection_status_history','occurred_at'),
('connection_status_history','previous_status'),
('webhook_endpoints','branch_id'),
('webhook_endpoints','company_id'),
('webhook_endpoints','connection_id'),
('webhook_endpoints','id'),
('webhook_endpoints','max_payload_bytes'),
('webhook_endpoints','replay_window_seconds'),
('webhook_endpoints','signature_scheme'),
('webhook_endpoints','status'),
('webhook_receipts','branch_id'),
('webhook_receipts','company_id'),
('webhook_receipts','connection_id'),
('webhook_receipts','endpoint_id'),
('webhook_receipts','id'),
('webhook_receipts','processing_status'),
('webhook_receipts','received_at'),
('webhook_receipts','signature_verified'),
('integration_requests','branch_id'),
('integration_requests','capability_id'),
('integration_requests','company_id'),
('integration_requests','connection_id'),
('integration_requests','created_at'),
('integration_requests','id'),
('integration_requests','max_attempts'),
('integration_requests','provider_id'),
('integration_requests','status'),
('integration_requests','timeout_ms'),
('integration_attempts','attempt_number'),
('integration_attempts','branch_id'),
('integration_attempts','company_id'),
('integration_attempts','finished_at'),
('integration_attempts','http_status'),
('integration_attempts','id'),
('integration_attempts','request_id'),
('integration_attempts','result'),
('integration_attempts','started_at'),
('dead_letter_records','branch_id'),
('dead_letter_records','company_id'),
('dead_letter_records','created_at'),
('dead_letter_records','id'),
('dead_letter_records','request_id'),
('dead_letter_records','status'),
('fiscal_submissions','bill_id'),
('fiscal_submissions','branch_id'),
('fiscal_submissions','company_id'),
('fiscal_submissions','connection_id'),
('fiscal_submissions','created_at'),
('fiscal_submissions','id'),
('fiscal_submissions','request_id'),
('fiscal_submissions','status'),
('accounting_exports','branch_id'),
('accounting_exports','company_id'),
('accounting_exports','connection_id'),
('accounting_exports','export_format'),
('accounting_exports','id'),
('accounting_exports','period_end'),
('accounting_exports','period_start'),
('accounting_exports','request_id'),
('accounting_exports','status'),
('api_clients','branch_id'),
('api_clients','client_code'),
('api_clients','company_id'),
('api_clients','created_at'),
('api_clients','id'),
('api_clients','name'),
('api_clients','status');

SET LOCAL ROLE prime_press_owner;

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'integrations'
          AND t.tgname IN (
              'z_phase11_write_gate',
              'z_phase11_truncate_gate'
          )
          AND t.tgenabled = 'O'
    ) <> 30 THEN
        RAISE EXCEPTION 'Integration protection missing';
    END IF;
END;
$$;

GRANT USAGE ON SCHEMA integrations
TO prime_press_runtime;

GRANT SELECT (category, code, company_id, created_at, id, name, status) ON TABLE integrations.providers TO prime_press_runtime;

GRANT SELECT (company_id, created_at, direction, id, operation_code, provider_id, status) ON TABLE integrations.provider_capabilities TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, connection_code, created_at, environment, id, provider_id, status, verification_status) ON TABLE integrations.connections TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, connection_id, environment, id, result, verified_at) ON TABLE integrations.connection_verifications TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, connection_id, id, new_status, occurred_at, previous_status) ON TABLE integrations.connection_status_history TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, connection_id, id, max_payload_bytes, replay_window_seconds, signature_scheme, status) ON TABLE integrations.webhook_endpoints TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, connection_id, endpoint_id, id, processing_status, received_at, signature_verified) ON TABLE integrations.webhook_receipts TO prime_press_runtime;

GRANT SELECT (branch_id, capability_id, company_id, connection_id, created_at, id, max_attempts, provider_id, status, timeout_ms) ON TABLE integrations.integration_requests TO prime_press_runtime;

GRANT SELECT (attempt_number, branch_id, company_id, finished_at, http_status, id, request_id, result, started_at) ON TABLE integrations.integration_attempts TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, created_at, id, request_id, status) ON TABLE integrations.dead_letter_records TO prime_press_runtime;

GRANT SELECT (bill_id, branch_id, company_id, connection_id, created_at, id, request_id, status) ON TABLE integrations.fiscal_submissions TO prime_press_runtime;

GRANT SELECT (branch_id, company_id, connection_id, export_format, id, period_end, period_start, request_id, status) ON TABLE integrations.accounting_exports TO prime_press_runtime;

GRANT SELECT (branch_id, client_code, company_id, created_at, id, name, status) ON TABLE integrations.api_clients TO prime_press_runtime;

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM access.permissions
        WHERE code IN ('integrations.clients.read','integrations.connections.read','integrations.exports.read','integrations.fiscal.read','integrations.providers.read','integrations.requests.read','integrations.verifications.read','integrations.webhooks.read')
          AND module_code = 30
          AND identity_domain = 'STAFF'
          AND status = 'ACTIVE'
          AND requires_approval = false
    ) <> 8 THEN
        RAISE EXCEPTION 'Integration permissions missing';
    END IF;
END;
$$;


RESET ROLE;

DO $$
DECLARE
    item record;
    actual_access boolean;
    expected_access boolean;
    checked_columns integer := 0;
    granted_columns integer := 0;
    checked_tables integer := 0;
BEGIN
    FOR item IN
        SELECT table_name,column_name
        FROM information_schema.columns
        WHERE table_schema = 'integrations'
        ORDER BY table_name,column_name
    LOOP
        actual_access := has_column_privilege(
            'prime_press_runtime',
            format('integrations.%I',item.table_name),
            item.column_name,
            'SELECT'
        );

        expected_access := EXISTS (
            SELECT 1
            FROM phase11_expected_columns e
            WHERE e.table_name = item.table_name
              AND e.column_name = item.column_name
        );

        IF actual_access IS DISTINCT FROM expected_access THEN
            RAISE EXCEPTION
                'Unexpected column privilege: %.%',
                item.table_name,item.column_name;
        END IF;

        IF actual_access THEN
            granted_columns := granted_columns + 1;
        END IF;

        IF has_column_privilege(
            'prime_press_runtime',
            format('integrations.%I',item.table_name),
            item.column_name,
            'INSERT'
        ) OR has_column_privilege(
            'prime_press_runtime',
            format('integrations.%I',item.table_name),
            item.column_name,
            'UPDATE'
        ) OR has_column_privilege(
            'prime_press_runtime',
            format('integrations.%I',item.table_name),
            item.column_name,
            'REFERENCES'
        ) THEN
            RAISE EXCEPTION
                'Unexpected column write/reference privilege';
        END IF;

        checked_columns := checked_columns + 1;
    END LOOP;

    IF granted_columns <> (
        SELECT count(*) FROM phase11_expected_columns
    ) THEN
        RAISE EXCEPTION 'Column grant count mismatch';
    END IF;

    FOR item IN
        SELECT tablename
        FROM pg_tables
        WHERE schemaname = 'integrations'
    LOOP
        IF has_table_privilege(
            'prime_press_runtime',
            format('integrations.%I',item.tablename),
            'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'
        ) THEN
            RAISE EXCEPTION
                'Unexpected table-level privilege: %',
                item.tablename;
        END IF;

        checked_tables := checked_tables + 1;
    END LOOP;

    IF checked_tables <> 15 THEN
        RAISE EXCEPTION 'Unexpected table count';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'integrations'
          AND t.tgname IN (
              'z_phase11_write_gate',
              'z_phase11_truncate_gate'
          )
          AND t.tgenabled = 'O'
    ) <> 30 THEN
        RAISE EXCEPTION 'Operational protection missing';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = 'integrations'
          AND t.tgname = 'a_phase11_immutable_history'
          AND t.tgenabled = 'O'
    ) <> 4 THEN
        RAISE EXCEPTION 'Immutable history protection missing';
    END IF;

    RAISE NOTICE 'EXACT COLUMN PRIVILEGES: PASS';
    RAISE NOTICE 'COLUMNS CHECKED: %',checked_columns;
    RAISE NOTICE 'COLUMN GRANTS: %',granted_columns;
    RAISE NOTICE 'TABLE-LEVEL ACCESS DENIED: 15/15';
    RAISE NOTICE 'WRITE AND TRUNCATE GATES: 30/30';
    RAISE NOTICE 'IMMUTABLE HISTORY TRIGGERS: 4/4';
END;
$$;

SET LOCAL ROLE prime_press_runtime;
SELECT id, code, name, category, status, created_at FROM integrations.providers LIMIT 0;
SELECT id, provider_id, operation_code, direction, status, created_at FROM integrations.provider_capabilities LIMIT 0;
SELECT id, provider_id, connection_code, environment, status, verification_status, created_at FROM integrations.connections LIMIT 0;
SELECT id, connection_id, environment, result, verified_at FROM integrations.connection_verifications LIMIT 0;
SELECT id, connection_id, previous_status, new_status, occurred_at FROM integrations.connection_status_history LIMIT 0;
SELECT id, connection_id, signature_scheme, replay_window_seconds, max_payload_bytes, status FROM integrations.webhook_endpoints LIMIT 0;
SELECT id, connection_id, endpoint_id, signature_verified, processing_status, received_at FROM integrations.webhook_receipts LIMIT 0;
SELECT id, connection_id, provider_id, capability_id, status, max_attempts, timeout_ms, created_at FROM integrations.integration_requests LIMIT 0;
SELECT id, request_id, attempt_number, result, http_status, started_at, finished_at FROM integrations.integration_attempts LIMIT 0;
SELECT id, request_id, status, created_at FROM integrations.dead_letter_records LIMIT 0;
SELECT id, connection_id, request_id, bill_id, status, created_at FROM integrations.fiscal_submissions LIMIT 0;
SELECT id, connection_id, request_id, export_format, period_start, period_end, status FROM integrations.accounting_exports LIMIT 0;
SELECT id, client_code, name, status, created_at FROM integrations.api_clients LIMIT 0;
DO $$
DECLARE
    denied integer := 0;
BEGIN
    BEGIN
        PERFORM secret_reference_id
        FROM integrations.credential_references
        LIMIT 0;

        RAISE EXCEPTION 'Credential reference exposed';
    EXCEPTION WHEN insufficient_privilege THEN
        denied := denied + 1;
    END;

    BEGIN
        PERFORM key_digest
        FROM integrations.api_client_keys
        LIMIT 0;

        RAISE EXCEPTION 'API key digest exposed';
    EXCEPTION WHEN insufficient_privilege THEN
        denied := denied + 1;
    END;

    BEGIN
        PERFORM endpoint_key
        FROM integrations.webhook_endpoints
        LIMIT 0;

        RAISE EXCEPTION 'Webhook endpoint key exposed';
    EXCEPTION WHEN insufficient_privilege THEN
        denied := denied + 1;
    END;

    BEGIN
        PERFORM payload_digest
        FROM integrations.webhook_receipts
        LIMIT 0;

        RAISE EXCEPTION 'Webhook payload digest exposed';
    EXCEPTION WHEN insufficient_privilege THEN
        denied := denied + 1;
    END;

    BEGIN
        PERFORM idempotency_key
        FROM integrations.integration_requests
        LIMIT 0;

        RAISE EXCEPTION 'Idempotency key exposed';
    EXCEPTION WHEN insufficient_privilege THEN
        denied := denied + 1;
    END;

    BEGIN
        INSERT INTO integrations.providers DEFAULT VALUES;

        RAISE EXCEPTION 'Runtime insert accepted';
    EXCEPTION WHEN insufficient_privilege THEN
        denied := denied + 1;
    END;

    BEGIN
        UPDATE integrations.providers
        SET status = 'ACTIVE'
        WHERE false;

        RAISE EXCEPTION 'Runtime update accepted';
    EXCEPTION WHEN insufficient_privilege THEN
        denied := denied + 1;
    END;

    BEGIN
        DELETE FROM integrations.providers
        WHERE false;

        RAISE EXCEPTION 'Runtime delete accepted';
    EXCEPTION WHEN insufficient_privilege THEN
        denied := denied + 1;
    END;

    IF denied <> 8 THEN
        RAISE EXCEPTION 'Runtime denial verification failed';
    END IF;

    RAISE NOTICE 'RUNTIME NEGATIVE CHECKS: 8/8 PASS';
END;
$$;

RESET ROLE;

DO $$
BEGIN
    RAISE NOTICE 'RUNTIME READ PROJECTIONS: 13/13 PASS';
END;
$$;

DO $$
DECLARE
    item record;
    records_found bigint;
BEGIN
    IF EXISTS (
        SELECT * FROM phase11_old_permissions
        EXCEPT
        SELECT * FROM access.permissions
    ) OR EXISTS (
        SELECT * FROM access.permissions
        EXCEPT
        SELECT * FROM phase11_old_permissions
    ) THEN
        RAISE EXCEPTION 'Permission catalog changed';
    END IF;

    IF EXISTS (
        SELECT * FROM phase11_old_roles
        EXCEPT
        SELECT * FROM access.role_permissions
    ) OR EXISTS (
        SELECT * FROM access.role_permissions
        EXCEPT
        SELECT * FROM phase11_old_roles
    ) THEN
        RAISE EXCEPTION 'Role permissions changed';
    END IF;

    IF EXISTS (
        SELECT * FROM phase11_old_registry
        EXCEPT
        SELECT * FROM migration_control.applied_migrations
    ) OR EXISTS (
        SELECT * FROM migration_control.applied_migrations
        EXCEPT
        SELECT * FROM phase11_old_registry
    ) THEN
        RAISE EXCEPTION 'Previous migration registry changed';
    END IF;

    FOR item IN
        SELECT tablename
        FROM pg_tables
        WHERE schemaname = 'integrations'
    LOOP
        EXECUTE format(
            'SELECT count(*) FROM integrations.%I',
            item.tablename
        )
        INTO records_found;

        IF records_found <> 0 THEN
            RAISE EXCEPTION 'Unexpected integration records';
        END IF;
    END LOOP;

    RAISE NOTICE 'PERMISSION CATALOG: PRESERVED';
    RAISE NOTICE 'EXISTING ROLE GRANTS: PRESERVED';
    RAISE NOTICE 'PREVIOUS MIGRATION RECORDS: PRESERVED';
    RAISE NOTICE 'SYNTHETIC RECORDS: NONE';
END;
$$;

INSERT INTO migration_control.applied_migrations (
    migration_name,
    checksum_sha256,
    applied_by
)
VALUES (
    '044-phase-11-restricted-read-access.sql',
    'cfa86538552f70d34284cb07f997580f67d2e8f092d924f1458077944f461bec',
    current_user
);

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 44 THEN
        RAISE EXCEPTION 'Unexpected migration registry count';
    END IF;

    RAISE NOTICE 'MIGRATION REGISTRY: 44';
END;
$$;

COMMIT;
