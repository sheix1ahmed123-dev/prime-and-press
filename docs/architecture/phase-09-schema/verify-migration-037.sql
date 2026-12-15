\set ON_ERROR_STOP on
\pset pager off

BEGIN;

SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '120s';
SET LOCAL search_path = pg_catalog, public;

SELECT pg_advisory_xact_lock(
    hashtext('prime-and-press-migrations')::bigint
);

SET LOCAL ROLE prime_press_owner;

DO $$
DECLARE
    item record;
    role_name text;
    schema_names text[] := ARRAY[
        'branch_network','production','hospitality'
    ];
BEGIN
    IF (
        SELECT count(*)
        FROM pg_namespace
        WHERE nspname = ANY(schema_names)
        AND nspowner = 'prime_press_owner'::regrole
    ) <> 3 THEN
        RAISE EXCEPTION 'Schema count or ownership mismatch';
    END IF;

    IF (
        SELECT count(*) FROM pg_tables
        WHERE schemaname = 'branch_network'
    ) <> 10 THEN
        RAISE EXCEPTION 'Branch Network table count mismatch';
    END IF;

    IF (
        SELECT count(*) FROM pg_tables
        WHERE schemaname = 'production'
    ) <> 14 THEN
        RAISE EXCEPTION 'Production table count mismatch';
    END IF;

    IF (
        SELECT count(*) FROM pg_tables
        WHERE schemaname = 'hospitality'
    ) <> 14 THEN
        RAISE EXCEPTION 'Hospitality table count mismatch';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_constraint c
        JOIN pg_namespace n ON n.oid = c.connamespace
        WHERE n.nspname = ANY(schema_names)
    ) <> 749 THEN
        RAISE EXCEPTION 'Physical constraint count mismatch';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_indexes
        WHERE schemaname = ANY(schema_names)
    ) <> 194 THEN
        RAISE EXCEPTION 'Physical index count mismatch';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_constraint c
        JOIN pg_namespace n ON n.oid = c.connamespace
        WHERE n.nspname = ANY(schema_names)
        AND c.contype = 'f'
    ) <> 122 THEN
        RAISE EXCEPTION 'Foreign key count mismatch';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_constraint c
        JOIN pg_namespace n ON n.oid = c.connamespace
        WHERE n.nspname = ANY(schema_names)
        AND NOT c.convalidated
    ) THEN
        RAISE EXCEPTION 'Unvalidated constraint detected';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_index i
        JOIN pg_class c ON c.oid = i.indexrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = ANY(schema_names)
        AND (NOT i.indisvalid OR NOT i.indisready)
    ) THEN
        RAISE EXCEPTION 'Invalid or incomplete index detected';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = ANY(schema_names)
        AND t.tgname = 'z_phase09_write_gate'
        AND t.tgenabled = 'O'
        AND t.tgfoid =
            'branch_network.block_unverified_write()'::regprocedure
    ) <> 38 THEN
        RAISE EXCEPTION 'Write gate verification failed';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname = ANY(schema_names)
        AND t.tgname = 'a_phase09_immutable_history'
        AND t.tgenabled = 'O'
        AND t.tgfoid =
            'branch_network.protect_history()'::regprocedure
    ) <> 7 THEN
        RAISE EXCEPTION 'Immutable history verification failed';
    END IF;

    FOREACH role_name IN ARRAY ARRAY[
        'prime_press_runtime',
        'prime_press_auth',
        'prime_press_worker'
    ]
    LOOP
        FOR item IN
            SELECT oid
            FROM pg_namespace
            WHERE nspname = ANY(schema_names)
        LOOP
            IF has_schema_privilege(
                role_name,item.oid,'USAGE,CREATE'
            ) THEN
                RAISE EXCEPTION 'Unexpected schema access: %',role_name;
            END IF;
        END LOOP;

        FOR item IN
            SELECT c.oid
            FROM pg_class c
            JOIN pg_namespace n ON n.oid = c.relnamespace
            WHERE n.nspname = ANY(schema_names)
            AND c.relkind IN ('r','p')
        LOOP
            IF has_table_privilege(
                role_name,item.oid,
                'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'
            ) OR has_any_column_privilege(
                role_name,item.oid,
                'SELECT,INSERT,UPDATE,REFERENCES'
            ) THEN
                RAISE EXCEPTION 'Unexpected table access: %',role_name;
            END IF;
        END LOOP;

        FOR item IN
            SELECT p.oid
            FROM pg_proc p
            JOIN pg_namespace n ON n.oid = p.pronamespace
            WHERE n.nspname = ANY(schema_names)
        LOOP
            IF has_function_privilege(
                role_name,item.oid,'EXECUTE'
            ) THEN
                RAISE EXCEPTION 'Unexpected function access: %',role_name;
            END IF;
        END LOOP;
    END LOOP;

    IF (
        SELECT count(*)
        FROM access.permissions
        WHERE split_part(code,'.',1) = ANY(schema_names)
        AND identity_domain = 'STAFF'
        AND is_sensitive = true
    ) <> 16 THEN
        RAISE EXCEPTION 'Restricted permission count mismatch';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM access.role_permissions rp
        JOIN access.permissions p ON p.id = rp.permission_id
        WHERE split_part(p.code,'.',1) = ANY(schema_names)
    ) THEN
        RAISE EXCEPTION 'Unexpected Phase 9 permission assignment';
    END IF;

    RAISE NOTICE 'PHYSICAL SCHEMAS: 3/3 PASS';
    RAISE NOTICE 'PHYSICAL TABLES: 38/38 PASS';
    RAISE NOTICE 'PHYSICAL CONSTRAINTS: 749 PASS';
    RAISE NOTICE 'PHYSICAL INDEXES: 194 PASS';
    RAISE NOTICE 'FOREIGN KEYS: 122 PASS';
    RAISE NOTICE 'WRITE GATES: 38/38 PASS';
    RAISE NOTICE 'IMMUTABLE HISTORY: 7/7 PASS';
    RAISE NOTICE 'RESTRICTED PERMISSIONS: 16 PASS';
    RAISE NOTICE 'RUNTIME PRIVILEGES: DENIED';
END;
$$;
DO $$
DECLARE
    cid uuid;
    bid uuid;
    facility uuid := gen_random_uuid();
    property uuid := gen_random_uuid();
    room_type uuid := gen_random_uuid();
    room uuid := gen_random_uuid();
    blocked boolean;
BEGIN
    SELECT company_id,id INTO STRICT cid,bid
    FROM organization.branches
    ORDER BY id LIMIT 1;

    blocked := false;

    BEGIN
        INSERT INTO branch_network.branch_groups(company_id,code,name)
        VALUES (cid,'P9-TEST','Synthetic group');
    EXCEPTION WHEN SQLSTATE '55000' THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Write gate failed';
    END IF;

    RAISE NOTICE 'BEHAVIOR 1 - WRITE GATE: PASS';

    ALTER TABLE production.production_facilities
        DISABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE production.production_lines
        DISABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.hotel_properties
        DISABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.room_types
        DISABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.hotel_rooms
        DISABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.guest_stays
        DISABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE branch_network.branch_configuration_history
        DISABLE TRIGGER z_phase09_write_gate;

    INSERT INTO production.production_facilities(
        id,company_id,branch_id,code,name
    ) VALUES (facility,cid,bid,'P9-FAC','Synthetic kitchen');

    INSERT INTO production.production_lines(
        company_id,branch_id,facility_id,code,name
    ) VALUES (cid,bid,facility,'P9-LINE','Synthetic line');

    blocked := false;

    BEGIN
        INSERT INTO production.production_lines(
            company_id,branch_id,facility_id,code,name
        ) VALUES (
            cid,bid,gen_random_uuid(),'P9-INVALID','Invalid line'
        );
    EXCEPTION WHEN foreign_key_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Invalid facility accepted';
    END IF;

    RAISE NOTICE 'BEHAVIOR 2 - FACILITY BINDING: PASS';

    INSERT INTO hospitality.hotel_properties(
        id,company_id,branch_id,code,name,timezone
    ) VALUES (
        property,cid,bid,'P9-HOTEL','Synthetic hotel','Asia/Karachi'
    );

    blocked := false;

    BEGIN
        INSERT INTO hospitality.room_types(
            company_id,branch_id,property_id,code,name,capacity
        ) VALUES (
            cid,bid,property,'P9-INVALID','Invalid capacity',0
        );
    EXCEPTION WHEN check_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Invalid room capacity accepted';
    END IF;

    RAISE NOTICE 'BEHAVIOR 3 - POSITIVE CAPACITY: PASS';

    INSERT INTO hospitality.room_types(
        id,company_id,branch_id,property_id,code,name,capacity
    ) VALUES (
        room_type,cid,bid,property,'P9-ROOM','Synthetic type',2
    );

    INSERT INTO hospitality.hotel_rooms(
        id,company_id,branch_id,property_id,room_type_id,room_number
    ) VALUES (room,cid,bid,property,room_type,'P9-101');

    blocked := false;

    BEGIN
        INSERT INTO hospitality.hotel_rooms(
            company_id,branch_id,property_id,room_type_id,room_number
        ) VALUES (cid,bid,property,room_type,'P9-101');
    EXCEPTION WHEN unique_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Duplicate room accepted';
    END IF;

    RAISE NOTICE 'BEHAVIOR 4 - ROOM UNIQUENESS: PASS';

    blocked := false;

    BEGIN
        INSERT INTO hospitality.guest_stays(
            company_id,branch_id,property_id,room_id,
            check_in_at,check_out_at,guest_count
        ) VALUES (
            cid,bid,property,room,
            now(),now()-interval '1 day',1
        );
    EXCEPTION WHEN check_violation THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'Invalid stay dates accepted';
    END IF;

    RAISE NOTICE 'BEHAVIOR 5 - STAY DATE INTEGRITY: PASS';

    INSERT INTO branch_network.branch_configuration_history(
        company_id,branch_id,event_id,configuration_key,reason
    ) VALUES (
        cid,bid,gen_random_uuid(),'synthetic.test','Rehearsal'
    );

    blocked := false;

    BEGIN
        UPDATE branch_network.branch_configuration_history
        SET reason = 'Modified'
        WHERE company_id = cid
          AND configuration_key = 'synthetic.test';
    EXCEPTION WHEN SQLSTATE '55000' THEN
        blocked := true;
    END;

    IF NOT blocked THEN
        RAISE EXCEPTION 'History modification accepted';
    END IF;

    RAISE NOTICE 'BEHAVIOR 6 - IMMUTABLE HISTORY: PASS';

    ALTER TABLE production.production_facilities
        ENABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE production.production_lines
        ENABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.hotel_properties
        ENABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.room_types
        ENABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.hotel_rooms
        ENABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE hospitality.guest_stays
        ENABLE TRIGGER z_phase09_write_gate;

    ALTER TABLE branch_network.branch_configuration_history
        ENABLE TRIGGER z_phase09_write_gate;

    RAISE NOTICE 'ESSENTIAL BEHAVIORAL CHECKS: 6/6 PASS';
END;
$$;

RESET ROLE;

ROLLBACK;

DO $$
DECLARE
    item record;
    actual_rows bigint;
BEGIN
    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 37 THEN
        RAISE EXCEPTION 'Migration registry changed';
    END IF;

    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
        WHERE migration_name LIKE '037%'
    ) <> 1 THEN
        RAISE EXCEPTION 'Migration 037 registration changed';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_tables
        WHERE schemaname IN (
            'branch_network','production','hospitality'
        )
    ) <> 38 THEN
        RAISE EXCEPTION 'Deployed tables missing after rollback';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN (
            'branch_network','production','hospitality'
        )
        AND t.tgname = 'z_phase09_write_gate'
        AND t.tgenabled = 'O'
    ) <> 38 THEN
        RAISE EXCEPTION 'Write gates not fully enabled';
    END IF;

    FOR item IN
        SELECT schemaname,tablename
        FROM pg_tables
        WHERE schemaname IN (
            'branch_network','production','hospitality'
        )
    LOOP
        EXECUTE format(
            'SELECT count(*) FROM %I.%I',
            item.schemaname,item.tablename
        ) INTO actual_rows;

        IF actual_rows <> 0 THEN
            RAISE EXCEPTION
                'Unexpected records in %.%: %',
                item.schemaname,item.tablename,actual_rows;
        END IF;
    END LOOP;

    RAISE NOTICE 'TEST TRANSACTION ROLLBACK: PASS';
    RAISE NOTICE 'DEPLOYED MIGRATION RETAINED: PASS';
    RAISE NOTICE 'ALL WRITE GATES ENABLED: PASS';
    RAISE NOTICE 'SYNTHETIC RECORDS REMAINING: NONE';
END;
$$;
