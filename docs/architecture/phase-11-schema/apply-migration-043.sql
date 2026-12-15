BEGIN;
SET LOCAL statement_timeout = '15min';
SET LOCAL lock_timeout = '15s';
SET LOCAL idle_in_transaction_session_timeout = '5min';

SHOW statement_timeout;
SHOW lock_timeout;
LOCK TABLE migration_control.applied_migrations
IN ACCESS EXCLUSIVE MODE;

LOCK TABLE access.permissions, access.role_permissions
IN SHARE ROW EXCLUSIVE MODE;

CREATE TEMP TABLE phase11_before_registry AS
SELECT * FROM migration_control.applied_migrations;

CREATE TEMP TABLE phase11_before_data (
    schema_name text NOT NULL,
    table_name text NOT NULL,
    row_count bigint NOT NULL,
    data_digest text NOT NULL,
    PRIMARY KEY(schema_name,table_name)
);

DO $$
DECLARE
    item record;
    total_rows bigint;
    digest_value text;
BEGIN
    FOR item IN
        SELECT schemaname,tablename
        FROM pg_tables
        WHERE schemaname NOT IN (
            'pg_catalog','information_schema'
        )
        AND schemaname NOT LIKE 'pg_temp%'
        AND schemaname NOT LIKE 'pg_toast%'
        ORDER BY schemaname,tablename
    LOOP
        EXECUTE format(
            'LOCK TABLE %I.%I IN SHARE MODE',
            item.schemaname,item.tablename
        );

        EXECUTE format(
            'SELECT count(*),
             md5(COALESCE(
                 string_agg(
                     md5(to_jsonb(t)::text),
                     '''' ORDER BY md5(to_jsonb(t)::text)
                 ),
                 ''''
             ))
             FROM %I.%I t',
            item.schemaname,item.tablename
        )
        INTO total_rows,digest_value;

        INSERT INTO phase11_before_data
        VALUES (
            item.schemaname,
            item.tablename,
            total_rows,
            digest_value
        );
    END LOOP;
END;
$$;

SELECT count(*) AS original_datasets
FROM phase11_before_data;


DO $$
BEGIN
    IF (SELECT count(*) FROM migration_control.applied_migrations) <> 42 THEN
        RAISE EXCEPTION 'Unexpected migration registry count';
    END IF;

    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname = 'integrations'
    ) THEN
        RAISE EXCEPTION 'Integrations schema already exists';
    END IF;

    IF EXISTS (
        SELECT 1 FROM access.permissions
        WHERE code LIKE 'integrations.%'
    ) THEN
        RAISE EXCEPTION 'Integration permissions already exist';
    END IF;
END;
$$;

CREATE TEMP TABLE phase11_old_permissions AS
SELECT * FROM access.permissions;

CREATE TEMP TABLE phase11_old_roles AS
SELECT * FROM access.role_permissions;

SET LOCAL ROLE prime_press_owner;
CREATE SCHEMA integrations AUTHORIZATION prime_press_owner;

CREATE TABLE integrations.providers (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL REFERENCES organization.companies(id),
    code varchar(64) NOT NULL CHECK (code ~ '^[A-Z][A-Z0-9_]{1,63}$'),
    name varchar(160) NOT NULL CHECK (length(trim(name)) > 0),
    category varchar(32) NOT NULL CHECK (
        category IN (
            'TAX','PAYMENT','WALLET','DELIVERY',
            'COMMUNICATION','BIOMETRIC','PRINTER',
            'PMS','ACCOUNTING','MAPS'
        )
    ),
    status varchar(20) NOT NULL DEFAULT 'DISABLED'
        CHECK (status IN ('DISABLED','ACTIVE','RETIRED')),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,code)
);

CREATE TABLE integrations.provider_capabilities (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    provider_id uuid NOT NULL,
    operation_code varchar(100) NOT NULL
        CHECK (operation_code ~ '^[a-z][a-z0-9_.]{1,99}$'),
    direction varchar(10) NOT NULL
        CHECK (direction IN ('INBOUND','OUTBOUND')),
    status varchar(20) NOT NULL DEFAULT 'DISABLED'
        CHECK (status IN ('DISABLED','ACTIVE','RETIRED')),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(company_id,id),
    UNIQUE(company_id,provider_id,operation_code,direction),
    UNIQUE(company_id,provider_id,id),
    FOREIGN KEY(company_id,provider_id)
        REFERENCES integrations.providers(company_id,id)
);

CREATE TABLE integrations.connections (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    provider_id uuid NOT NULL,
    connection_code varchar(80) NOT NULL,
    environment varchar(12) NOT NULL
        CHECK (environment IN ('SANDBOX','PRODUCTION')),
    status varchar(20) NOT NULL DEFAULT 'DISABLED'
        CHECK (status IN ('DISABLED','RETIRED')),
    verification_status varchar(20) NOT NULL DEFAULT 'NOT_VERIFIED'
        CHECK (verification_status = 'NOT_VERIFIED'),
    version bigint NOT NULL DEFAULT 1 CHECK (version > 0),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    CHECK (updated_at >= created_at),
    UNIQUE(company_id,id),
    UNIQUE(company_id,branch_id,id),
    UNIQUE(company_id,branch_id,id,provider_id),
    UNIQUE(company_id,branch_id,id,environment),
    UNIQUE(company_id,branch_id,connection_code,environment),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id),
    FOREIGN KEY(company_id,provider_id)
        REFERENCES integrations.providers(company_id,id)
);

CREATE TABLE integrations.credential_references (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    connection_id uuid NOT NULL,
    credential_kind varchar(32) NOT NULL CHECK (
        credential_kind IN (
            'API_KEY','CLIENT_SECRET','SIGNING_KEY',
            'CERTIFICATE','ACCESS_TOKEN'
        )
    ),
    secret_reference_id uuid NOT NULL,
    credential_version integer NOT NULL CHECK (credential_version > 0),
    status varchar(20) NOT NULL DEFAULT 'DISABLED'
        CHECK (status IN ('DISABLED','REVOKED')),
    created_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz,
    CHECK (expires_at IS NULL OR expires_at > created_at),
    UNIQUE(company_id,branch_id,id),
    UNIQUE(company_id,branch_id,connection_id,
           credential_kind,credential_version),
    FOREIGN KEY(company_id,branch_id,connection_id)
        REFERENCES integrations.connections(company_id,branch_id,id)
);

CREATE TABLE integrations.connection_verifications (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    connection_id uuid NOT NULL,
    environment varchar(12) NOT NULL DEFAULT 'SANDBOX'
        CHECK (environment = 'SANDBOX'),
    verification_event_id uuid NOT NULL,
    result varchar(20) NOT NULL
        CHECK (result IN ('PASS','FAIL','BLOCKED')),
    evidence_digest bytea,
    verified_by uuid NOT NULL,
    verified_at timestamptz NOT NULL DEFAULT now(),
    CHECK (
        evidence_digest IS NULL
        OR octet_length(evidence_digest) = 32
    ),
    CHECK (result <> 'PASS' OR evidence_digest IS NOT NULL),
    UNIQUE(company_id,verification_event_id),
    UNIQUE(company_id,branch_id,id),
    FOREIGN KEY(company_id,branch_id,connection_id,environment)
        REFERENCES integrations.connections(
            company_id,branch_id,id,environment
        ),
    FOREIGN KEY(company_id,verified_by)
        REFERENCES identity.users(company_id,id)
);

CREATE TABLE integrations.connection_status_history (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    connection_id uuid NOT NULL,
    event_id uuid NOT NULL,
    previous_status varchar(20) CHECK (
        previous_status IN ('DISABLED','RETIRED')
    ),
    new_status varchar(20) NOT NULL CHECK (
        new_status IN ('DISABLED','RETIRED')
    ),
    reason_code varchar(80) NOT NULL,
    occurred_at timestamptz NOT NULL DEFAULT now(),
    CHECK (previous_status IS DISTINCT FROM new_status),
    UNIQUE(company_id,event_id),
    UNIQUE(company_id,branch_id,id),
    FOREIGN KEY(company_id,branch_id,connection_id)
        REFERENCES integrations.connections(company_id,branch_id,id)
);

CREATE TABLE integrations.webhook_endpoints (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    connection_id uuid NOT NULL,
    endpoint_key uuid NOT NULL DEFAULT gen_random_uuid(),
    signature_scheme varchar(30) NOT NULL CHECK (
        signature_scheme IN (
            'HMAC_SHA256','ASYMMETRIC','MTLS','UNCONFIGURED'
        )
    ),
    replay_window_seconds integer NOT NULL DEFAULT 300
        CHECK (replay_window_seconds BETWEEN 30 AND 900),
    max_payload_bytes integer NOT NULL DEFAULT 262144
        CHECK (max_payload_bytes BETWEEN 1024 AND 1048576),
    status varchar(20) NOT NULL DEFAULT 'DISABLED'
        CHECK (status IN ('DISABLED','RETIRED')),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(endpoint_key),
    UNIQUE(company_id,branch_id,id),
    UNIQUE(company_id,branch_id,connection_id,id),
    FOREIGN KEY(company_id,branch_id,connection_id)
        REFERENCES integrations.connections(company_id,branch_id,id)
);

CREATE TABLE integrations.webhook_receipts (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    connection_id uuid NOT NULL,
    endpoint_id uuid NOT NULL,
    external_event_id varchar(200) NOT NULL
        CHECK (length(trim(external_event_id)) > 0),
    payload_digest bytea NOT NULL
        CHECK (octet_length(payload_digest) = 32),
    signature_verified boolean NOT NULL DEFAULT false,
    processing_status varchar(20) NOT NULL DEFAULT 'REJECTED'
        CHECK (processing_status IN ('REJECTED','QUARANTINED')),
    received_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(company_id,branch_id,id),
    UNIQUE(company_id,branch_id,connection_id,external_event_id),
    FOREIGN KEY(company_id,branch_id,connection_id,endpoint_id)
        REFERENCES integrations.webhook_endpoints(
            company_id,branch_id,connection_id,id
        )
);

CREATE TABLE integrations.integration_requests (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    connection_id uuid NOT NULL,
    provider_id uuid NOT NULL,
    capability_id uuid NOT NULL,
    idempotency_key varchar(128) NOT NULL
        CHECK (length(trim(idempotency_key)) > 0),
    request_digest bytea NOT NULL
        CHECK (octet_length(request_digest) = 32),
    status varchar(20) NOT NULL DEFAULT 'BLOCKED'
        CHECK (status IN ('BLOCKED','CANCELLED')),
    max_attempts smallint NOT NULL DEFAULT 3
        CHECK (max_attempts BETWEEN 1 AND 10),
    timeout_ms integer NOT NULL DEFAULT 10000
        CHECK (timeout_ms BETWEEN 1000 AND 60000),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(company_id,branch_id,id),
    UNIQUE(company_id,branch_id,connection_id,id),
    UNIQUE(company_id,branch_id,connection_id,idempotency_key),
    FOREIGN KEY(company_id,branch_id,connection_id,provider_id)
        REFERENCES integrations.connections(
            company_id,branch_id,id,provider_id
        ),
    FOREIGN KEY(company_id,provider_id,capability_id)
        REFERENCES integrations.provider_capabilities(
            company_id,provider_id,id
        )
);

CREATE TABLE integrations.integration_attempts (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    request_id uuid NOT NULL,
    attempt_number smallint NOT NULL
        CHECK (attempt_number BETWEEN 1 AND 10),
    result varchar(20) NOT NULL CHECK (
        result IN ('BLOCKED','FAILED','TIMEOUT','SUCCEEDED')
    ),
    http_status smallint CHECK (http_status BETWEEN 100 AND 599),
    safe_error_code varchar(80),
    started_at timestamptz NOT NULL,
    finished_at timestamptz NOT NULL,
    CHECK (finished_at >= started_at),
    UNIQUE(company_id,branch_id,id),
    UNIQUE(company_id,branch_id,request_id,attempt_number),
    FOREIGN KEY(company_id,branch_id,request_id)
        REFERENCES integrations.integration_requests(
            company_id,branch_id,id
        )
);

CREATE TABLE integrations.dead_letter_records (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    request_id uuid NOT NULL,
    reason_code varchar(80) NOT NULL,
    status varchar(20) NOT NULL DEFAULT 'OPEN'
        CHECK (status IN ('OPEN','DISMISSED')),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(company_id,branch_id,id),
    UNIQUE(company_id,branch_id,request_id),
    FOREIGN KEY(company_id,branch_id,request_id)
        REFERENCES integrations.integration_requests(
            company_id,branch_id,id
        )
);

CREATE TABLE integrations.fiscal_submissions (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    connection_id uuid NOT NULL,
    request_id uuid NOT NULL,
    bill_id uuid NOT NULL,
    submission_key uuid NOT NULL,
    status varchar(20) NOT NULL DEFAULT 'BLOCKED'
        CHECK (status IN ('BLOCKED','CANCELLED')),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(company_id,branch_id,id),
    UNIQUE(company_id,submission_key),
    UNIQUE(company_id,branch_id,request_id),
    FOREIGN KEY(company_id,branch_id,connection_id,request_id)
        REFERENCES integrations.integration_requests(
            company_id,branch_id,connection_id,id
        ),
    FOREIGN KEY(company_id,branch_id,bill_id)
        REFERENCES billing.bills(company_id,branch_id,id)
);

CREATE TABLE integrations.accounting_exports (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    connection_id uuid NOT NULL,
    request_id uuid NOT NULL,
    export_key uuid NOT NULL,
    export_format varchar(10) NOT NULL
        CHECK (export_format IN ('CSV','API')),
    period_start date NOT NULL,
    period_end date NOT NULL,
    status varchar(20) NOT NULL DEFAULT 'BLOCKED'
        CHECK (status IN ('BLOCKED','CANCELLED')),
    created_at timestamptz NOT NULL DEFAULT now(),
    CHECK (period_end >= period_start),
    UNIQUE(company_id,branch_id,id),
    UNIQUE(company_id,export_key),
    UNIQUE(company_id,branch_id,request_id),
    FOREIGN KEY(company_id,branch_id,connection_id,request_id)
        REFERENCES integrations.integration_requests(
            company_id,branch_id,connection_id,id
        )
);

CREATE TABLE integrations.api_clients (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    client_code varchar(80) NOT NULL,
    name varchar(160) NOT NULL,
    status varchar(20) NOT NULL DEFAULT 'DISABLED'
        CHECK (status IN ('DISABLED','REVOKED')),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE(company_id,branch_id,id),
    UNIQUE(company_id,branch_id,client_code),
    FOREIGN KEY(company_id,branch_id)
        REFERENCES organization.branches(company_id,id)
);

CREATE TABLE integrations.api_client_keys (
    id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
    company_id uuid NOT NULL,
    branch_id uuid NOT NULL,
    client_id uuid NOT NULL,
    key_identifier uuid NOT NULL DEFAULT gen_random_uuid(),
    key_digest bytea NOT NULL
        CHECK (octet_length(key_digest) = 32),
    status varchar(20) NOT NULL DEFAULT 'DISABLED'
        CHECK (status IN ('DISABLED','REVOKED')),
    created_at timestamptz NOT NULL DEFAULT now(),
    expires_at timestamptz NOT NULL,
    revoked_at timestamptz,
    CHECK (expires_at > created_at),
    CHECK (revoked_at IS NULL OR revoked_at >= created_at),
    CHECK ((status = 'REVOKED') = (revoked_at IS NOT NULL)),
    UNIQUE(key_identifier),
    UNIQUE(key_digest),
    UNIQUE(company_id,branch_id,id),
    FOREIGN KEY(company_id,branch_id,client_id)
        REFERENCES integrations.api_clients(company_id,branch_id,id)
);

-- Operational write protection.

CREATE FUNCTION integrations.block_unverified_write()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'Integration operation is disabled pending verification'
        USING ERRCODE = '55000';
END;
$$;

CREATE FUNCTION integrations.protect_history()
RETURNS trigger
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'Integration history is immutable'
        USING ERRCODE = '55000';
END;
$$;

DO $$
DECLARE
    item record;
    history_table text;
    timestamp_column text;
BEGIN
    FOR item IN
        SELECT table_name
        FROM information_schema.tables
        WHERE table_schema = 'integrations'
          AND table_type = 'BASE TABLE'
        ORDER BY table_name
    LOOP
        EXECUTE format(
            'CREATE TRIGGER z_phase11_write_gate
             BEFORE INSERT OR UPDATE OR DELETE
             ON integrations.%I
             FOR EACH ROW
             EXECUTE FUNCTION integrations.block_unverified_write()',
            item.table_name
        );

        EXECUTE format(
            'CREATE TRIGGER z_phase11_truncate_gate
             BEFORE TRUNCATE
             ON integrations.%I
             FOR EACH STATEMENT
             EXECUTE FUNCTION integrations.block_unverified_write()',
            item.table_name
        );

        timestamp_column := CASE item.table_name
            WHEN 'connection_verifications' THEN 'verified_at'
            WHEN 'connection_status_history' THEN 'occurred_at'
            WHEN 'webhook_receipts' THEN 'received_at'
            WHEN 'integration_attempts' THEN 'started_at'
            ELSE 'created_at'
        END;

        IF NOT EXISTS (
            SELECT 1
            FROM information_schema.columns c
            WHERE c.table_schema = 'integrations'
              AND c.table_name = item.table_name
              AND c.column_name = timestamp_column
              AND c.data_type = 'timestamp with time zone'
        ) THEN
            RAISE EXCEPTION
                'Missing timestamp column %.%',
                item.table_name,
                timestamp_column;
        END IF;

        IF item.table_name IN (
            'providers',
            'provider_capabilities'
        ) THEN

            EXECUTE format(
                'CREATE INDEX %I ON integrations.%I
                 (company_id,%I DESC,id)',
                'ix_' || item.table_name || '_scope',
                item.table_name,
                timestamp_column
            );

        ELSE

            EXECUTE format(
                'CREATE INDEX %I ON integrations.%I
                 (company_id,branch_id,%I DESC,id)',
                'ix_' || item.table_name || '_scope',
                item.table_name,
                timestamp_column
            );

        END IF;

        RAISE NOTICE 'SCOPE INDEX: % using %',
            item.table_name,
            timestamp_column;

    END LOOP;

    FOREACH history_table IN ARRAY ARRAY[
        'connection_verifications',
        'connection_status_history',
        'webhook_receipts',
        'integration_attempts'
    ]
    LOOP
        EXECUTE format(
            'CREATE TRIGGER a_phase11_immutable_history
             BEFORE UPDATE OR DELETE
             ON integrations.%I
             FOR EACH ROW
             EXECUTE FUNCTION integrations.protect_history()',
            history_table
        );
    END LOOP;
END;
$$;

REVOKE ALL ON SCHEMA integrations
FROM PUBLIC, prime_press_runtime, prime_press_auth, prime_press_worker;

REVOKE ALL ON ALL TABLES IN SCHEMA integrations
FROM PUBLIC, prime_press_runtime, prime_press_auth, prime_press_worker;

REVOKE ALL ON ALL FUNCTIONS IN SCHEMA integrations
FROM PUBLIC, prime_press_runtime, prime_press_auth, prime_press_worker;

INSERT INTO access.permissions (
    code,module_code,name,description,
    identity_domain,is_sensitive,requires_approval,status
)
SELECT
    code,30,name,
    'Phase 11 restricted integration permission',
    'STAFF',true,requires_approval,'ACTIVE'
FROM (VALUES
    ('integrations.providers.read','Read integration providers',false),
    ('integrations.connections.read','Read connections',false),
    ('integrations.verifications.read','Read verification evidence',false),
    ('integrations.webhooks.read','Read webhook metadata',false),
    ('integrations.requests.read','Read integration requests',false),
    ('integrations.fiscal.read','Read fiscal submissions',false),
    ('integrations.exports.read','Read accounting exports',false),
    ('integrations.clients.read','Read API clients',false),
    ('integrations.providers.manage','Manage providers',true),
    ('integrations.connections.manage','Manage connections',true),
    ('integrations.credentials.rotate','Rotate credentials',true),
    ('integrations.connections.activate','Activate connections',true),
    ('integrations.webhooks.manage','Manage webhooks',true),
    ('integrations.requests.retry','Retry integration requests',true),
    ('integrations.exports.execute','Execute accounting exports',true),
    ('integrations.clients.manage','Manage API clients',true)
) AS p(code,name,requires_approval);

RESET ROLE;

DO $$
DECLARE
    item record;
    n integer;
BEGIN
    SELECT count(*) INTO n
    FROM information_schema.tables
    WHERE table_schema = 'integrations'
      AND table_type = 'BASE TABLE';

    IF n <> 15 THEN
        RAISE EXCEPTION 'Unexpected table count: %', n;
    END IF;

    RAISE NOTICE 'TABLE COUNT: 15/15 PASS';

    SELECT count(*) INTO n
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace s ON s.oid = c.relnamespace
    WHERE s.nspname = 'integrations'
      AND t.tgname IN (
          'z_phase11_write_gate',
          'z_phase11_truncate_gate'
      )
      AND t.tgenabled = 'O';

    IF n <> 30 THEN
        RAISE EXCEPTION 'Unexpected protection gate count: %', n;
    END IF;

    RAISE NOTICE 'WRITE AND TRUNCATE GATES: 30/30 PASS';

    SELECT count(*) INTO n
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace s ON s.oid = c.relnamespace
    WHERE s.nspname = 'integrations'
      AND t.tgname = 'a_phase11_immutable_history'
      AND t.tgenabled = 'O';

    IF n <> 4 THEN
        RAISE EXCEPTION 'Unexpected history trigger count: %', n;
    END IF;

    RAISE NOTICE 'IMMUTABLE HISTORY TRIGGERS: 4/4 PASS';

    IF (
        SELECT count(*) FROM access.permissions
        WHERE module_code = 30
          AND code LIKE 'integrations.%'
          AND identity_domain = 'STAFF'
          AND status = 'ACTIVE'
    ) <> 16 THEN
        RAISE EXCEPTION 'Unexpected integration permissions';
    END IF;

    IF (
        SELECT count(*) FROM access.permissions
        WHERE code LIKE 'integrations.%'
          AND requires_approval
    ) <> 8 THEN
        RAISE EXCEPTION 'Unexpected controlled permission count';
    END IF;

    RAISE NOTICE 'PERMISSIONS: 16/16 PASS';

    IF EXISTS (
        SELECT * FROM phase11_old_permissions
        EXCEPT
        SELECT * FROM access.permissions
    ) THEN
        RAISE EXCEPTION 'Existing permission modified';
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
        RAISE EXCEPTION 'Role assignments modified';
    END IF;

    RAISE NOTICE 'EXISTING PERMISSIONS AND ROLE GRANTS: PRESERVED';

    FOR item IN
        SELECT c.oid, c.relname
        FROM pg_class c
        JOIN pg_namespace s ON s.oid = c.relnamespace
        WHERE s.nspname = 'integrations'
          AND c.relkind = 'r'
    LOOP
        IF has_table_privilege(
            'prime_press_runtime',
            item.oid,
            'SELECT,INSERT,UPDATE,DELETE,TRUNCATE'
        ) OR has_any_column_privilege(
            'prime_press_runtime',
            item.oid,
            'SELECT,INSERT,UPDATE'
        ) THEN
            RAISE EXCEPTION 'Unexpected runtime access: %',
                item.relname;
        END IF;
    END LOOP;

    RAISE NOTICE 'RUNTIME TABLE AND COLUMN ACCESS: DENIED';
END;
$$;

-- Test truncate gates without persisting any records.

DO $$
DECLARE
    item record;
    passed integer := 0;
BEGIN
    FOR item IN
        SELECT table_name
        FROM information_schema.tables
        WHERE table_schema = 'integrations'
          AND table_type = 'BASE TABLE'
    LOOP
        BEGIN
            EXECUTE format(
                'TRUNCATE integrations.%I CASCADE',
                item.table_name
            );

            RAISE EXCEPTION 'Truncate gate failed: %',
                item.table_name;

        EXCEPTION WHEN SQLSTATE '55000' THEN
            passed := passed + 1;
        END;
    END LOOP;

    IF passed <> 15 THEN
        RAISE EXCEPTION 'Unexpected truncate gate results';
    END IF;

    RAISE NOTICE 'TRUNCATE BEHAVIOR CHECKS: 15/15 PASS';
END;
$$;

SELECT count(*) AS constraint_count
FROM pg_constraint c
JOIN pg_namespace n ON n.oid = c.connamespace
WHERE n.nspname = 'integrations';

SELECT count(*) AS foreign_key_count
FROM pg_constraint c
JOIN pg_namespace n ON n.oid = c.connamespace
WHERE n.nspname = 'integrations'
  AND c.contype = 'f';

SELECT count(*) AS index_count
FROM pg_indexes
WHERE schemaname = 'integrations';

DO $$
DECLARE
    item record;
    index_definition text;
    timestamp_column text;
    index_count integer := 0;
    insert_count integer := 0;
BEGIN
    FOR item IN
        SELECT table_name
        FROM information_schema.tables
        WHERE table_schema = 'integrations'
          AND table_type = 'BASE TABLE'
        ORDER BY table_name
    LOOP
        timestamp_column := CASE item.table_name
            WHEN 'connection_verifications' THEN 'verified_at'
            WHEN 'connection_status_history' THEN 'occurred_at'
            WHEN 'webhook_receipts' THEN 'received_at'
            WHEN 'integration_attempts' THEN 'started_at'
            ELSE 'created_at'
        END;

        SELECT indexdef
        INTO index_definition
        FROM pg_indexes
        WHERE schemaname = 'integrations'
          AND tablename = item.table_name
          AND indexname =
              'ix_' || item.table_name || '_scope';

        IF index_definition IS NULL
           OR position(
               timestamp_column || ' DESC'
               IN index_definition
           ) = 0
        THEN
            RAISE EXCEPTION 'Invalid scope index: %',
                item.table_name;
        END IF;

        index_count := index_count + 1;

        BEGIN
            EXECUTE format(
                'INSERT INTO integrations.%I DEFAULT VALUES',
                item.table_name
            );

            RAISE EXCEPTION 'Insert gate failed: %',
                item.table_name;

        EXCEPTION WHEN SQLSTATE '55000' THEN
            insert_count := insert_count + 1;
        END;
    END LOOP;

    IF index_count <> 15 THEN
        RAISE EXCEPTION 'Unexpected scope index count';
    END IF;

    IF insert_count <> 15 THEN
        RAISE EXCEPTION 'Unexpected insert gate count';
    END IF;

    RAISE NOTICE 'SCOPE INDEX VERIFICATION: 15/15 PASS';
    RAISE NOTICE 'INSERT GATE BEHAVIOR: 15/15 PASS';
END;
$$;


DO $$
DECLARE
    test_company uuid;
    test_provider uuid;
    passed integer := 0;
BEGIN
    SELECT id INTO test_company
    FROM organization.companies
    ORDER BY id
    LIMIT 1;

    IF test_company IS NULL THEN
        RAISE EXCEPTION 'No existing company for constraint tests';
    END IF;

    -- All temporary records and trigger changes are
    -- rolled back by the enclosing subtransaction.

    BEGIN
        ALTER TABLE integrations.providers
        DISABLE TRIGGER z_phase11_write_gate;

        ALTER TABLE integrations.provider_capabilities
        DISABLE TRIGGER z_phase11_write_gate;

        INSERT INTO integrations.providers (
            company_id,code,name,category
        )
        VALUES (
            test_company,
            'PHASE11_TEST',
            'Temporary rollback test',
            'PAYMENT'
        )
        RETURNING id INTO test_provider;

        -- 1. Invalid provider category.

        BEGIN
            INSERT INTO integrations.providers (
                company_id,code,name,category
            )
            VALUES (
                test_company,'INVALID_CATEGORY',
                'Temporary test','INVALID'
            );

            RAISE EXCEPTION 'Invalid category accepted';

        EXCEPTION WHEN check_violation THEN
            passed := passed + 1;
        END;

        -- 2. Duplicate provider code.

        BEGIN
            INSERT INTO integrations.providers (
                company_id,code,name,category
            )
            VALUES (
                test_company,'PHASE11_TEST',
                'Duplicate test','PAYMENT'
            );

            RAISE EXCEPTION 'Duplicate provider accepted';

        EXCEPTION WHEN unique_violation THEN
            passed := passed + 1;
        END;

        -- 3. Invalid provider code.

        BEGIN
            INSERT INTO integrations.providers (
                company_id,code,name,category
            )
            VALUES (
                test_company,'invalid code',
                'Temporary test','PAYMENT'
            );

            RAISE EXCEPTION 'Invalid provider code accepted';

        EXCEPTION WHEN check_violation THEN
            passed := passed + 1;
        END;

        -- 4. Missing provider foreign key.

        BEGIN
            INSERT INTO integrations.provider_capabilities (
                company_id,provider_id,
                operation_code,direction
            )
            VALUES (
                test_company,gen_random_uuid(),
                'payment.test','OUTBOUND'
            );

            RAISE EXCEPTION 'Missing provider accepted';

        EXCEPTION WHEN foreign_key_violation THEN
            passed := passed + 1;
        END;

        -- 5. Invalid operation direction.

        BEGIN
            INSERT INTO integrations.provider_capabilities (
                company_id,provider_id,
                operation_code,direction
            )
            VALUES (
                test_company,test_provider,
                'payment.test','INVALID'
            );

            RAISE EXCEPTION 'Invalid direction accepted';

        EXCEPTION WHEN check_violation THEN
            passed := passed + 1;
        END;

        -- 6. Duplicate provider capability.

        INSERT INTO integrations.provider_capabilities (
            company_id,provider_id,
            operation_code,direction
        )
        VALUES (
            test_company,test_provider,
            'payment.test','OUTBOUND'
        );

        BEGIN
            INSERT INTO integrations.provider_capabilities (
                company_id,provider_id,
                operation_code,direction
            )
            VALUES (
                test_company,test_provider,
                'payment.test','OUTBOUND'
            );

            RAISE EXCEPTION 'Duplicate capability accepted';

        EXCEPTION WHEN unique_violation THEN
            passed := passed + 1;
        END;

        RAISE EXCEPTION USING
            ERRCODE = 'PZ111',
            MESSAGE = 'Rollback temporary verification data';

    EXCEPTION WHEN SQLSTATE 'PZ111' THEN
        NULL;
    END;

    IF passed <> 6 THEN
        RAISE EXCEPTION
            'Constraint behavior checks failed: %',passed;
    END IF;

    RAISE NOTICE 'SELECTED CONSTRAINT CHECKS: 6/6 PASS';
END;
$$;
DO $$
DECLARE
    item record;
    total_rows bigint;
    digest_value text;
    unchanged integer := 0;
    expected_changes integer := 0;
BEGIN
    FOR item IN
        SELECT * FROM phase11_before_data
        ORDER BY schema_name,table_name
    LOOP
        EXECUTE format(
            'SELECT count(*),
             md5(COALESCE(
                 string_agg(
                     md5(to_jsonb(t)::text),
                     '''' ORDER BY md5(to_jsonb(t)::text)
                 ),
                 ''''
             ))
             FROM %I.%I t',
            item.schema_name,item.table_name
        )
        INTO total_rows,digest_value;

        IF item.schema_name = 'access'
           AND item.table_name = 'permissions'
        THEN
            IF total_rows <> item.row_count + 16 THEN
                RAISE EXCEPTION 'Unexpected permission changes';
            END IF;

            expected_changes := expected_changes + 1;

        ELSE
            IF total_rows <> item.row_count
               OR digest_value <> item.data_digest
            THEN
                RAISE EXCEPTION
                    'Existing dataset changed: %.%',
                    item.schema_name,item.table_name;
            END IF;

            unchanged := unchanged + 1;
        END IF;
    END LOOP;

    IF expected_changes <> 1 THEN
        RAISE EXCEPTION 'Unexpected changed dataset count';
    END IF;

    IF EXISTS (
        SELECT * FROM phase11_old_permissions
        EXCEPT
        SELECT * FROM access.permissions
    ) THEN
        RAISE EXCEPTION 'Existing permissions changed';
    END IF;

    IF EXISTS (
        SELECT * FROM phase11_before_registry
        EXCEPT
        SELECT * FROM migration_control.applied_migrations
    ) THEN
        RAISE EXCEPTION 'Previous migration records changed';
    END IF;

    RAISE NOTICE 'UNCHANGED EXISTING DATASETS: %',unchanged;
    RAISE NOTICE 'EXPECTED DATASET CHANGES: 1';

    FOR item IN
        SELECT tablename
        FROM pg_tables
        WHERE schemaname = 'integrations'
    LOOP
        EXECUTE format(
            'SELECT count(*) FROM integrations.%I',
            item.tablename
        )
        INTO total_rows;

        IF total_rows <> 0 THEN
            RAISE EXCEPTION
                'Unexpected synthetic data in %',
                item.tablename;
        END IF;
    END LOOP;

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
        RAISE EXCEPTION 'Operational gates not restored';
    END IF;

    RAISE NOTICE 'EXISTING DATA PRESERVATION: PASS';
    RAISE NOTICE 'SYNTHETIC RECORDS: NONE';
    RAISE NOTICE 'OPERATIONAL GATES RESTORED: 30/30';
END;
$$;
INSERT INTO migration_control.applied_migrations (
    migration_name,
    checksum_sha256,
    applied_by
)
VALUES (
    '043-phase-11-integrations.sql',
    '51d88cd77ceb93962abe2bd36537ac706de2ab5bfe87d1f5ca885021a55aad1e',
    current_user
);

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 43 THEN
        RAISE EXCEPTION 'Migration registry verification failed';
    END IF;

    RAISE NOTICE 'MIGRATION REGISTRY: 43';
END;
$$;

COMMIT;
