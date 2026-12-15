\set ON_ERROR_STOP on

BEGIN;

SET LOCAL lock_timeout = '5s';
SET LOCAL statement_timeout = '120s';
SET LOCAL search_path = pg_catalog, public;

SELECT pg_advisory_xact_lock(
    hashtext('prime-and-press-migrations')::bigint
);

DO $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM migration_control.applied_migrations
        WHERE migration_name LIKE '038%'
    ) THEN
        RAISE EXCEPTION 'Migration 038 already registered';
    END IF;

    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 37 THEN
        RAISE EXCEPTION 'Incorrect migration baseline';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM migration_control.applied_migrations
        WHERE migration_name LIKE '037%'
        AND upper(checksum_sha256) = '9A73735C886DD2235F11E1A76DC67E035B7F3B1B653E3E8650D928833A56446D'
    ) THEN
        RAISE EXCEPTION 'Migration 037 checksum mismatch';
    END IF;
END;
$$;

SET LOCAL ROLE prime_press_owner;

-- Phase 9 restricted read access.
-- Requires verified Migration 037.
-- Execute only through controlled migration registration.
-- No operational writes or external integrations enabled.

DO $$
BEGIN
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
        RAISE EXCEPTION 'Phase 9 write gates are not intact';
    END IF;
END;
$$;

GRANT USAGE ON SCHEMA branch_network TO prime_press_runtime;
GRANT USAGE ON SCHEMA production TO prime_press_runtime;
GRANT USAGE ON SCHEMA hospitality TO prime_press_runtime;

GRANT SELECT (code,company_id,id,name,status) ON branch_network.branch_groups TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,effective_from,effective_to,group_id,id) ON branch_network.branch_group_members TO prime_press_runtime;
GRANT SELECT (company_id,effective_from,effective_to,id,policy_code,status,version_number) ON branch_network.branch_policy_versions TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,effective_from,effective_to,id,policy_version_id) ON branch_network.branch_policy_assignments TO prime_press_runtime;
GRANT SELECT (company_id,id,partner_code,status) ON branch_network.franchise_partners TO prime_press_runtime;
GRANT SELECT (agreement_number,branch_id,company_id,currency_code,ends_on,id,partner_id,starts_on,status) ON branch_network.franchise_agreements TO prime_press_runtime;
GRANT SELECT (agreement_id,branch_id,company_id,currency_code,effective_from,effective_to,fee_type,id) ON branch_network.franchise_fee_rules TO prime_press_runtime;
GRANT SELECT (branch_id,business_date,company_id,currency_code,id,order_count,refund_minor,sales_minor) ON branch_network.branch_performance_snapshots TO prime_press_runtime;
GRANT SELECT (branch_id,code,company_id,id,name,status) ON production.production_facilities TO prime_press_runtime;
GRANT SELECT (branch_id,code,company_id,facility_id,id,name,status) ON production.production_lines TO prime_press_runtime;
GRANT SELECT (branch_id,business_date,company_id,facility_id,id,plan_number,status) ON production.production_plans TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,plan_id,planned_quantity,recipe_version_id,unit_id) ON production.production_plan_items TO prime_press_runtime;
GRANT SELECT (actual_quantity,batch_number,branch_id,company_id,completed_at,expires_at,facility_id,id,line_id,plan_id,planned_quantity,recipe_version_id,starts_at,status) ON production.production_batches TO prime_press_runtime;
GRANT SELECT (batch_id,branch_id,company_id,consumed_quantity,id,ingredient_id,planned_quantity,unit_id) ON production.batch_ingredients TO prime_press_runtime;
GRANT SELECT (batch_id,branch_id,company_id,expires_at,id,ingredient_id,lot_number,quantity,unit_id) ON production.batch_outputs TO prime_press_runtime;
GRANT SELECT (batch_id,branch_id,check_code,checked_at,company_id,id,result) ON production.batch_quality_checks TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,request_number,required_on,status) ON production.distribution_requests TO prime_press_runtime;
GRANT SELECT (batch_output_id,branch_id,company_id,dispatched_quantity,id,received_quantity,request_id,requested_quantity) ON production.distribution_request_lines TO prime_press_runtime;
GRANT SELECT (branch_id,code,company_id,id,name,status,timezone) ON hospitality.hotel_properties TO prime_press_runtime;
GRANT SELECT (branch_id,capacity,code,company_id,id,name,property_id) ON hospitality.room_types TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,property_id,room_number,room_type_id,status) ON hospitality.hotel_rooms TO prime_press_runtime;
GRANT SELECT (branch_id,check_in_at,check_out_at,company_id,guest_count,id,property_id,room_id,status) ON hospitality.guest_stays TO prime_press_runtime;
GRANT SELECT (branch_id,code,company_id,id,name,property_id,status) ON hospitality.meal_plans TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,daily_quantity,id,meal_plan_id,meal_type) ON hospitality.meal_plan_entitlements TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,ends_on,id,meal_plan_id,property_id,starts_on,stay_id) ON hospitality.stay_meal_plans TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,order_id,property_id,status,stay_id) ON hospitality.room_service_orders TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,currency_code,difference_minor,id,local_minor,posting_request_id,provider_minor,status) ON hospitality.folio_reconciliations TO prime_press_runtime;

-- No write permissions granted.
-- No approval-required permissions assigned.
-- No role permissions assigned automatically.


DO $$
DECLARE
    item record;
    expected_access boolean;
    actual_access boolean;
    role_name text;
    privilege_name text;
BEGIN
    IF (
        SELECT count(*)
        FROM pg_tables
        WHERE schemaname IN (
            'branch_network','production','hospitality'
        )
    ) <> 38 THEN
        RAISE EXCEPTION 'Phase 9 table count changed';
    END IF;

    FOR item IN
        SELECT
            c.oid AS table_oid,
            n.nspname || '.' || c.relname AS table_name,
            a.attname AS column_name,
            a.attnum
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        JOIN pg_attribute a ON a.attrelid = c.oid
        WHERE n.nspname IN (
            'branch_network','production','hospitality'
        )
        AND c.relkind IN ('r','p')
        AND a.attnum > 0
        AND NOT a.attisdropped
    LOOP
        SELECT EXISTS (
            SELECT 1
            FROM (
                VALUES
                ('branch_network.branch_groups','code'),
('branch_network.branch_groups','company_id'),
('branch_network.branch_groups','id'),
('branch_network.branch_groups','name'),
('branch_network.branch_groups','status'),
('branch_network.branch_group_members','branch_id'),
('branch_network.branch_group_members','company_id'),
('branch_network.branch_group_members','effective_from'),
('branch_network.branch_group_members','effective_to'),
('branch_network.branch_group_members','group_id'),
('branch_network.branch_group_members','id'),
('branch_network.branch_policy_versions','company_id'),
('branch_network.branch_policy_versions','effective_from'),
('branch_network.branch_policy_versions','effective_to'),
('branch_network.branch_policy_versions','id'),
('branch_network.branch_policy_versions','policy_code'),
('branch_network.branch_policy_versions','status'),
('branch_network.branch_policy_versions','version_number'),
('branch_network.branch_policy_assignments','branch_id'),
('branch_network.branch_policy_assignments','company_id'),
('branch_network.branch_policy_assignments','effective_from'),
('branch_network.branch_policy_assignments','effective_to'),
('branch_network.branch_policy_assignments','id'),
('branch_network.branch_policy_assignments','policy_version_id'),
('branch_network.franchise_partners','company_id'),
('branch_network.franchise_partners','id'),
('branch_network.franchise_partners','partner_code'),
('branch_network.franchise_partners','status'),
('branch_network.franchise_agreements','agreement_number'),
('branch_network.franchise_agreements','branch_id'),
('branch_network.franchise_agreements','company_id'),
('branch_network.franchise_agreements','currency_code'),
('branch_network.franchise_agreements','ends_on'),
('branch_network.franchise_agreements','id'),
('branch_network.franchise_agreements','partner_id'),
('branch_network.franchise_agreements','starts_on'),
('branch_network.franchise_agreements','status'),
('branch_network.franchise_fee_rules','agreement_id'),
('branch_network.franchise_fee_rules','branch_id'),
('branch_network.franchise_fee_rules','company_id'),
('branch_network.franchise_fee_rules','currency_code'),
('branch_network.franchise_fee_rules','effective_from'),
('branch_network.franchise_fee_rules','effective_to'),
('branch_network.franchise_fee_rules','fee_type'),
('branch_network.franchise_fee_rules','id'),
('branch_network.branch_performance_snapshots','branch_id'),
('branch_network.branch_performance_snapshots','business_date'),
('branch_network.branch_performance_snapshots','company_id'),
('branch_network.branch_performance_snapshots','currency_code'),
('branch_network.branch_performance_snapshots','id'),
('branch_network.branch_performance_snapshots','order_count'),
('branch_network.branch_performance_snapshots','refund_minor'),
('branch_network.branch_performance_snapshots','sales_minor'),
('production.production_facilities','branch_id'),
('production.production_facilities','code'),
('production.production_facilities','company_id'),
('production.production_facilities','id'),
('production.production_facilities','name'),
('production.production_facilities','status'),
('production.production_lines','branch_id'),
('production.production_lines','code'),
('production.production_lines','company_id'),
('production.production_lines','facility_id'),
('production.production_lines','id'),
('production.production_lines','name'),
('production.production_lines','status'),
('production.production_plans','branch_id'),
('production.production_plans','business_date'),
('production.production_plans','company_id'),
('production.production_plans','facility_id'),
('production.production_plans','id'),
('production.production_plans','plan_number'),
('production.production_plans','status'),
('production.production_plan_items','branch_id'),
('production.production_plan_items','company_id'),
('production.production_plan_items','id'),
('production.production_plan_items','plan_id'),
('production.production_plan_items','planned_quantity'),
('production.production_plan_items','recipe_version_id'),
('production.production_plan_items','unit_id'),
('production.production_batches','actual_quantity'),
('production.production_batches','batch_number'),
('production.production_batches','branch_id'),
('production.production_batches','company_id'),
('production.production_batches','completed_at'),
('production.production_batches','expires_at'),
('production.production_batches','facility_id'),
('production.production_batches','id'),
('production.production_batches','line_id'),
('production.production_batches','plan_id'),
('production.production_batches','planned_quantity'),
('production.production_batches','recipe_version_id'),
('production.production_batches','starts_at'),
('production.production_batches','status'),
('production.batch_ingredients','batch_id'),
('production.batch_ingredients','branch_id'),
('production.batch_ingredients','company_id'),
('production.batch_ingredients','consumed_quantity'),
('production.batch_ingredients','id'),
('production.batch_ingredients','ingredient_id'),
('production.batch_ingredients','planned_quantity'),
('production.batch_ingredients','unit_id'),
('production.batch_outputs','batch_id'),
('production.batch_outputs','branch_id'),
('production.batch_outputs','company_id'),
('production.batch_outputs','expires_at'),
('production.batch_outputs','id'),
('production.batch_outputs','ingredient_id'),
('production.batch_outputs','lot_number'),
('production.batch_outputs','quantity'),
('production.batch_outputs','unit_id'),
('production.batch_quality_checks','batch_id'),
('production.batch_quality_checks','branch_id'),
('production.batch_quality_checks','check_code'),
('production.batch_quality_checks','checked_at'),
('production.batch_quality_checks','company_id'),
('production.batch_quality_checks','id'),
('production.batch_quality_checks','result'),
('production.distribution_requests','branch_id'),
('production.distribution_requests','company_id'),
('production.distribution_requests','id'),
('production.distribution_requests','request_number'),
('production.distribution_requests','required_on'),
('production.distribution_requests','status'),
('production.distribution_request_lines','batch_output_id'),
('production.distribution_request_lines','branch_id'),
('production.distribution_request_lines','company_id'),
('production.distribution_request_lines','dispatched_quantity'),
('production.distribution_request_lines','id'),
('production.distribution_request_lines','received_quantity'),
('production.distribution_request_lines','request_id'),
('production.distribution_request_lines','requested_quantity'),
('hospitality.hotel_properties','branch_id'),
('hospitality.hotel_properties','code'),
('hospitality.hotel_properties','company_id'),
('hospitality.hotel_properties','id'),
('hospitality.hotel_properties','name'),
('hospitality.hotel_properties','status'),
('hospitality.hotel_properties','timezone'),
('hospitality.room_types','branch_id'),
('hospitality.room_types','capacity'),
('hospitality.room_types','code'),
('hospitality.room_types','company_id'),
('hospitality.room_types','id'),
('hospitality.room_types','name'),
('hospitality.room_types','property_id'),
('hospitality.hotel_rooms','branch_id'),
('hospitality.hotel_rooms','company_id'),
('hospitality.hotel_rooms','id'),
('hospitality.hotel_rooms','property_id'),
('hospitality.hotel_rooms','room_number'),
('hospitality.hotel_rooms','room_type_id'),
('hospitality.hotel_rooms','status'),
('hospitality.guest_stays','branch_id'),
('hospitality.guest_stays','check_in_at'),
('hospitality.guest_stays','check_out_at'),
('hospitality.guest_stays','company_id'),
('hospitality.guest_stays','guest_count'),
('hospitality.guest_stays','id'),
('hospitality.guest_stays','property_id'),
('hospitality.guest_stays','room_id'),
('hospitality.guest_stays','status'),
('hospitality.meal_plans','branch_id'),
('hospitality.meal_plans','code'),
('hospitality.meal_plans','company_id'),
('hospitality.meal_plans','id'),
('hospitality.meal_plans','name'),
('hospitality.meal_plans','property_id'),
('hospitality.meal_plans','status'),
('hospitality.meal_plan_entitlements','branch_id'),
('hospitality.meal_plan_entitlements','company_id'),
('hospitality.meal_plan_entitlements','daily_quantity'),
('hospitality.meal_plan_entitlements','id'),
('hospitality.meal_plan_entitlements','meal_plan_id'),
('hospitality.meal_plan_entitlements','meal_type'),
('hospitality.stay_meal_plans','branch_id'),
('hospitality.stay_meal_plans','company_id'),
('hospitality.stay_meal_plans','ends_on'),
('hospitality.stay_meal_plans','id'),
('hospitality.stay_meal_plans','meal_plan_id'),
('hospitality.stay_meal_plans','property_id'),
('hospitality.stay_meal_plans','starts_on'),
('hospitality.stay_meal_plans','stay_id'),
('hospitality.room_service_orders','branch_id'),
('hospitality.room_service_orders','company_id'),
('hospitality.room_service_orders','id'),
('hospitality.room_service_orders','order_id'),
('hospitality.room_service_orders','property_id'),
('hospitality.room_service_orders','status'),
('hospitality.room_service_orders','stay_id'),
('hospitality.folio_reconciliations','branch_id'),
('hospitality.folio_reconciliations','company_id'),
('hospitality.folio_reconciliations','currency_code'),
('hospitality.folio_reconciliations','difference_minor'),
('hospitality.folio_reconciliations','id'),
('hospitality.folio_reconciliations','local_minor'),
('hospitality.folio_reconciliations','posting_request_id'),
('hospitality.folio_reconciliations','provider_minor'),
('hospitality.folio_reconciliations','status')
            ) AS allowed(table_name,column_name)
            WHERE allowed.table_name = item.table_name
            AND allowed.column_name = item.column_name
        )
        INTO expected_access;

        actual_access := has_column_privilege(
            'prime_press_runtime',
            item.table_oid,
            item.attnum,
            'SELECT'
        );

        IF actual_access IS DISTINCT FROM expected_access THEN
            RAISE EXCEPTION
                'Unexpected SELECT privilege: %.%',
                item.table_name,item.column_name;
        END IF;

        FOREACH role_name IN ARRAY ARRAY[
            'prime_press_runtime',
            'prime_press_auth',
            'prime_press_worker'
        ]
        LOOP
            FOREACH privilege_name IN ARRAY ARRAY[
                'INSERT','UPDATE','REFERENCES'
            ]
            LOOP
                IF has_column_privilege(
                    role_name,
                    item.table_oid,
                    item.attnum,
                    privilege_name
                ) THEN
                    RAISE EXCEPTION
                        'Unexpected column privilege: % % %.%',
                        role_name,privilege_name,
                        item.table_name,item.column_name;
                END IF;
            END LOOP;

            IF role_name <> 'prime_press_runtime'
            AND has_column_privilege(
                role_name,
                item.table_oid,
                item.attnum,
                'SELECT'
            ) THEN
                RAISE EXCEPTION
                    'Unexpected SELECT for role %',
                    role_name;
            END IF;
        END LOOP;
    END LOOP;

    FOR item IN
        SELECT c.oid,n.nspname,c.relname
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN (
            'branch_network','production','hospitality'
        )
        AND c.relkind IN ('r','p')
    LOOP
        FOREACH role_name IN ARRAY ARRAY[
            'prime_press_runtime',
            'prime_press_auth',
            'prime_press_worker'
        ]
        LOOP
            FOREACH privilege_name IN ARRAY ARRAY[
                'SELECT','INSERT','UPDATE','DELETE',
                'TRUNCATE','REFERENCES','TRIGGER'
            ]
            LOOP
                IF has_table_privilege(
                    role_name,item.oid,privilege_name
                ) THEN
                    RAISE EXCEPTION
                        'Unexpected table privilege: % % %.%',
                        role_name,privilege_name,
                        item.nspname,item.relname;
                END IF;
            END LOOP;
        END LOOP;
    END LOOP;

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
        RAISE EXCEPTION 'Write gate verification failed';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN (
            'branch_network','production','hospitality'
        )
        AND t.tgname = 'a_phase09_immutable_history'
        AND t.tgenabled = 'O'
    ) <> 7 THEN
        RAISE EXCEPTION 'Immutable history verification failed';
    END IF;

    RAISE NOTICE 'EXACT COLUMN PRIVILEGES: PASS';
    RAISE NOTICE 'UNRESTRICTED TABLE ACCESS: DENIED';
    RAISE NOTICE 'UNAUTHORIZED COLUMN ACCESS: DENIED';
    RAISE NOTICE 'DATABASE WRITE PRIVILEGES: DENIED';
    RAISE NOTICE 'WRITE GATES: 38/38 PASS';
    RAISE NOTICE 'IMMUTABLE HISTORY: 7/7 PASS';
END;
$$;

RESET ROLE;

INSERT INTO migration_control.applied_migrations (
    migration_name,
    checksum_sha256,
    applied_at,
    applied_by
)
VALUES (
    '038-phase-09-restricted-read-access.sql',
    '1fe87a7857ce94c0aad3e59607b3af18243c0b2727d33bf45d2b3df164de3f1d',
    now(),
    current_user
);

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 38 THEN
        RAISE EXCEPTION 'Migration registration failed';
    END IF;

    RAISE NOTICE 'ATOMIC REGISTRATION: PASS';
END;
$$;

COMMIT;