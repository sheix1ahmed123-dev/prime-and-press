DO $$
DECLARE
    item record;
    role_name text;
    actual_tables integer;
BEGIN
    SELECT count(*) INTO actual_tables
    FROM pg_tables
    WHERE schemaname IN ('branch_network','production','hospitality');

    IF actual_tables <> 38 THEN
        RAISE EXCEPTION 'Expected 38 tables, got %',actual_tables;
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN ('branch_network','production','hospitality')
          AND t.tgname = 'z_phase09_write_gate'
          AND t.tgenabled = 'O'
    ) <> 38 THEN
        RAISE EXCEPTION 'Missing write gates';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN ('branch_network','production','hospitality')
          AND t.tgname = 'a_phase09_immutable_history'
          AND t.tgenabled = 'O'
    ) <> 7 THEN
        RAISE EXCEPTION 'Missing immutable history protections';
    END IF;

    FOR item IN
        SELECT schemaname,tablename
        FROM pg_tables
        WHERE schemaname IN ('branch_network','production','hospitality')
    LOOP
        FOREACH role_name IN ARRAY ARRAY[
            'prime_press_runtime',
            'prime_press_auth',
            'prime_press_worker'
        ]
        LOOP
            IF has_table_privilege(
                role_name,
                format('%I.%I',item.schemaname,item.tablename),
                'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'
            ) OR has_any_column_privilege(
                role_name,
                format('%I.%I',item.schemaname,item.tablename),
                'SELECT,INSERT,UPDATE,REFERENCES'
            ) THEN
                RAISE EXCEPTION 'Unexpected runtime privilege';
            END IF;
        END LOOP;
    END LOOP;

    IF EXISTS (
        SELECT 1
        FROM pg_proc p
        JOIN pg_namespace n ON n.oid = p.pronamespace
        CROSS JOIN unnest(ARRAY[
            'prime_press_runtime',
            'prime_press_auth',
            'prime_press_worker'
        ]) AS roles(role_name)
        WHERE n.nspname IN ('branch_network','production','hospitality')
        AND has_function_privilege(roles.role_name,p.oid,'EXECUTE')
    ) THEN
        RAISE EXCEPTION 'Unexpected function privilege';
    END IF;

    RAISE NOTICE 'TABLE COUNT: 38/38 PASS';
    RAISE NOTICE 'WRITE GATES: 38/38 PASS';
    RAISE NOTICE 'IMMUTABLE HISTORY: 7/7 PASS';
    RAISE NOTICE 'DATABASE PRIVILEGES: PASS';
END;
$$;

-- Targeted behavioral tests using synthetic records.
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

SELECT schemaname,count(*) AS tables
FROM pg_tables
WHERE schemaname IN ('branch_network','production','hospitality')
GROUP BY schemaname ORDER BY schemaname;

SELECT count(*) AS physical_constraints
FROM pg_constraint c
JOIN pg_namespace n ON n.oid = c.connamespace
WHERE n.nspname IN ('branch_network','production','hospitality');

SELECT count(*) AS physical_indexes
FROM pg_indexes
WHERE schemaname IN ('branch_network','production','hospitality');

SELECT count(*) AS foreign_keys
FROM pg_constraint c
JOIN pg_namespace n ON n.oid = c.connamespace
WHERE n.nspname IN ('branch_network','production','hospitality')
AND c.contype = 'f';

RESET ROLE;

ROLLBACK;

DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM pg_namespace
        WHERE nspname IN ('branch_network','production','hospitality')
    ) THEN
        RAISE EXCEPTION 'Rollback verification failed';
    END IF;

    IF (
        SELECT count(*) FROM migration_control.applied_migrations
    ) <> 36 THEN
        RAISE EXCEPTION 'Migration ledger changed';
    END IF;

    RAISE NOTICE 'ROLLBACK VERIFIED: PASS';
END;
$$;
