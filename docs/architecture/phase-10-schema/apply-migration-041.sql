\set ON_ERROR_STOP on
\pset pager off

BEGIN;

SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '180s';

SELECT pg_advisory_xact_lock(
    hashtext('prime-and-press-migrations')::bigint
);

LOCK TABLE migration_control.applied_migrations
IN SHARE ROW EXCLUSIVE MODE;

LOCK TABLE access.permissions IN SHARE MODE;
LOCK TABLE access.role_permissions IN SHARE MODE;

DO $$
BEGIN
    IF current_database() <> 'prime_and_press' THEN
        RAISE EXCEPTION 'Incorrect database';
    END IF;

    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 40 THEN
        RAISE EXCEPTION 'Unexpected migration baseline';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM migration_control.applied_migrations
        WHERE migration_name LIKE '041-%'
    ) THEN
        RAISE EXCEPTION 'Duplicate migration';
    END IF;
END;
$$;

CREATE TEMP TABLE phase10_registry_before AS
SELECT * FROM migration_control.applied_migrations;

CREATE TEMP TABLE phase10_permissions_before AS
SELECT * FROM access.permissions;

CREATE TEMP TABLE phase10_roles_before AS
SELECT * FROM access.role_permissions;

CREATE TEMP TABLE phase10_data_before (
    schema_name text,
    table_name text,
    row_count bigint,
    data_hash text,
    PRIMARY KEY(schema_name,table_name)
);

DO $$
DECLARE
    item record;
    total_rows bigint;
    content_hash text;
BEGIN
    FOR item IN
        SELECT schemaname,tablename
        FROM pg_tables
        WHERE schemaname NOT IN (
            'pg_catalog','information_schema'
        )
        AND schemaname NOT LIKE 'pg_%'
        ORDER BY schemaname,tablename
    LOOP
        EXECUTE format(
            'LOCK TABLE %I.%I IN SHARE MODE',
            item.schemaname,item.tablename
        );

        EXECUTE format(
            'SELECT count(*),
             md5(coalesce(string_agg(
                 md5(to_jsonb(t)::text),
                 '''' ORDER BY md5(to_jsonb(t)::text)
             ),'''')) FROM %I.%I t',
            item.schemaname,item.tablename
        )
        INTO total_rows,content_hash;

        INSERT INTO phase10_data_before
        VALUES (
            item.schemaname,item.tablename,
            total_rows,content_hash
        );
    END LOOP;
END;
$$;

SET LOCAL ROLE prime_press_owner;

-- Phase 10 restricted read access.
-- Requires Migration 040.
-- No operational writes or automatic role assignments.

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN (
            'feedback','quality','maintenance'
        )
        AND t.tgname IN (
            'z_phase10_write_gate',
            'z_phase10_truncate_gate'
        )
        AND t.tgenabled = 'O'
    ) <> 66 THEN
        RAISE EXCEPTION 'Phase 10 security gates missing';
    END IF;
END;
$$;

GRANT USAGE ON SCHEMA feedback TO prime_press_runtime;
GRANT USAGE ON SCHEMA quality TO prime_press_runtime;
GRANT USAGE ON SCHEMA maintenance TO prime_press_runtime;

GRANT SELECT (code,company_id,id,name,status) ON feedback.survey_templates TO prime_press_runtime;
GRANT SELECT (company_id,effective_from,effective_to,id,status,template_id,version_number) ON feedback.survey_versions TO prime_press_runtime;
GRANT SELECT (company_id,display_order,id,is_required,question_code,question_type,rating_max,rating_min,survey_version_id) ON feedback.survey_questions TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,submitted_at,survey_version_id) ON feedback.survey_responses TO prime_press_runtime;
GRANT SELECT (code,company_id,id,name,status) ON feedback.complaint_categories TO prime_press_runtime;
GRANT SELECT (category_id,company_id,id,policy_version,priority,resolution_minutes,response_minutes,status) ON feedback.complaint_sla_policies TO prime_press_runtime;
GRANT SELECT (branch_id,category_id,company_id,id,priority,status,ticket_number) ON feedback.complaint_tickets TO prime_press_runtime;
GRANT SELECT (branch_id,business_date,company_id,id,normalized_average,response_count) ON feedback.rating_snapshots TO prime_press_runtime;
GRANT SELECT (checklist_type,code,company_id,id,name,status) ON quality.checklist_templates TO prime_press_runtime;
GRANT SELECT (approved_at,company_id,id,status,template_id,version_number) ON quality.checklist_versions TO prime_press_runtime;
GRANT SELECT (checklist_version_id,company_id,display_order,id,is_critical,item_code) ON quality.checklist_items TO prime_press_runtime;
GRANT SELECT (branch_id,checklist_version_id,company_id,id,interval_days,next_due_at,schedule_code,status) ON quality.inspection_schedules TO prime_press_runtime;
GRANT SELECT (branch_id,checklist_version_id,company_id,completed_at,id,inspection_number,started_at,status) ON quality.inspections TO prime_press_runtime;
GRANT SELECT (company_id,id,limit_code,maximum_value,measurement_unit,minimum_value,status,version_number) ON quality.temperature_limit_versions TO prime_press_runtime;
GRANT SELECT (asset_id,branch_id,company_id,id,maximum_value,measured_value,measurement_unit,minimum_value) ON quality.temperature_logs TO prime_press_runtime;
GRANT SELECT (branch_id,company_id,id,incident_number,occurred_at,severity,status) ON quality.safety_incidents TO prime_press_runtime;
GRANT SELECT (code,company_id,id,name,status) ON maintenance.asset_categories TO prime_press_runtime;
GRANT SELECT (branch_id,code,company_id,created_at,id,name,status) ON maintenance.asset_locations TO prime_press_runtime;
GRANT SELECT (asset_code,branch_id,category_id,company_id,created_at,id,location_id,name,status) ON maintenance.assets TO prime_press_runtime;
GRANT SELECT (asset_id,branch_id,company_id,created_at,id,interval_days,schedule_code,status) ON maintenance.maintenance_schedules TO prime_press_runtime;
GRANT SELECT (asset_id,branch_id,company_id,completed_at,created_at,id,priority,status,work_order_number) ON maintenance.maintenance_work_orders TO prime_press_runtime;
GRANT SELECT (asset_id,branch_id,company_id,completed_at,created_at,id,work_order_id) ON maintenance.maintenance_service_records TO prime_press_runtime;
GRANT SELECT (asset_id,branch_id,company_id,created_at,ends_on,id,starts_on) ON maintenance.asset_warranties TO prime_press_runtime;
GRANT SELECT (asset_id,branch_id,company_id,created_at,ends_on,id,starts_on,status) ON maintenance.maintenance_contracts TO prime_press_runtime;

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM access.permissions
        WHERE code IN ('feedback.analytics.read','feedback.complaints.read','feedback.responses.read','feedback.surveys.read','maintenance.assets.read','maintenance.contracts.read','maintenance.schedules.read','maintenance.work_orders.read','quality.checklists.read','quality.incidents.read','quality.inspections.read','quality.temperatures.read')
        AND identity_domain = 'STAFF'
        AND requires_approval = FALSE
        AND status = 'ACTIVE'
    ) <> 12 THEN
        RAISE EXCEPTION 'Restricted read permissions missing';
    END IF;
END;
$$;

-- Operational writes remain disabled.

-- No role permissions assigned automatically.


RESET ROLE;

CREATE TEMP TABLE phase10_expected_grants (
    table_name text,
    column_name text,
    PRIMARY KEY(table_name,column_name)
);

INSERT INTO phase10_expected_grants
VALUES
('feedback.survey_templates','code'),
('feedback.survey_templates','company_id'),
('feedback.survey_templates','id'),
('feedback.survey_templates','name'),
('feedback.survey_templates','status'),
('feedback.survey_versions','company_id'),
('feedback.survey_versions','effective_from'),
('feedback.survey_versions','effective_to'),
('feedback.survey_versions','id'),
('feedback.survey_versions','status'),
('feedback.survey_versions','template_id'),
('feedback.survey_versions','version_number'),
('feedback.survey_questions','company_id'),
('feedback.survey_questions','display_order'),
('feedback.survey_questions','id'),
('feedback.survey_questions','is_required'),
('feedback.survey_questions','question_code'),
('feedback.survey_questions','question_type'),
('feedback.survey_questions','rating_max'),
('feedback.survey_questions','rating_min'),
('feedback.survey_questions','survey_version_id'),
('feedback.survey_responses','branch_id'),
('feedback.survey_responses','company_id'),
('feedback.survey_responses','id'),
('feedback.survey_responses','submitted_at'),
('feedback.survey_responses','survey_version_id'),
('feedback.complaint_categories','code'),
('feedback.complaint_categories','company_id'),
('feedback.complaint_categories','id'),
('feedback.complaint_categories','name'),
('feedback.complaint_categories','status'),
('feedback.complaint_sla_policies','category_id'),
('feedback.complaint_sla_policies','company_id'),
('feedback.complaint_sla_policies','id'),
('feedback.complaint_sla_policies','policy_version'),
('feedback.complaint_sla_policies','priority'),
('feedback.complaint_sla_policies','resolution_minutes'),
('feedback.complaint_sla_policies','response_minutes'),
('feedback.complaint_sla_policies','status'),
('feedback.complaint_tickets','branch_id'),
('feedback.complaint_tickets','category_id'),
('feedback.complaint_tickets','company_id'),
('feedback.complaint_tickets','id'),
('feedback.complaint_tickets','priority'),
('feedback.complaint_tickets','status'),
('feedback.complaint_tickets','ticket_number'),
('feedback.rating_snapshots','branch_id'),
('feedback.rating_snapshots','business_date'),
('feedback.rating_snapshots','company_id'),
('feedback.rating_snapshots','id'),
('feedback.rating_snapshots','normalized_average'),
('feedback.rating_snapshots','response_count'),
('quality.checklist_templates','checklist_type'),
('quality.checklist_templates','code'),
('quality.checklist_templates','company_id'),
('quality.checklist_templates','id'),
('quality.checklist_templates','name'),
('quality.checklist_templates','status'),
('quality.checklist_versions','approved_at'),
('quality.checklist_versions','company_id'),
('quality.checklist_versions','id'),
('quality.checklist_versions','status'),
('quality.checklist_versions','template_id'),
('quality.checklist_versions','version_number'),
('quality.checklist_items','checklist_version_id'),
('quality.checklist_items','company_id'),
('quality.checklist_items','display_order'),
('quality.checklist_items','id'),
('quality.checklist_items','is_critical'),
('quality.checklist_items','item_code'),
('quality.inspection_schedules','branch_id'),
('quality.inspection_schedules','checklist_version_id'),
('quality.inspection_schedules','company_id'),
('quality.inspection_schedules','id'),
('quality.inspection_schedules','interval_days'),
('quality.inspection_schedules','next_due_at'),
('quality.inspection_schedules','schedule_code'),
('quality.inspection_schedules','status'),
('quality.inspections','branch_id'),
('quality.inspections','checklist_version_id'),
('quality.inspections','company_id'),
('quality.inspections','completed_at'),
('quality.inspections','id'),
('quality.inspections','inspection_number'),
('quality.inspections','started_at'),
('quality.inspections','status'),
('quality.temperature_limit_versions','company_id'),
('quality.temperature_limit_versions','id'),
('quality.temperature_limit_versions','limit_code'),
('quality.temperature_limit_versions','maximum_value'),
('quality.temperature_limit_versions','measurement_unit'),
('quality.temperature_limit_versions','minimum_value'),
('quality.temperature_limit_versions','status'),
('quality.temperature_limit_versions','version_number'),
('quality.temperature_logs','asset_id'),
('quality.temperature_logs','branch_id'),
('quality.temperature_logs','company_id'),
('quality.temperature_logs','id'),
('quality.temperature_logs','maximum_value'),
('quality.temperature_logs','measured_value'),
('quality.temperature_logs','measurement_unit'),
('quality.temperature_logs','minimum_value'),
('quality.safety_incidents','branch_id'),
('quality.safety_incidents','company_id'),
('quality.safety_incidents','id'),
('quality.safety_incidents','incident_number'),
('quality.safety_incidents','occurred_at'),
('quality.safety_incidents','severity'),
('quality.safety_incidents','status'),
('maintenance.asset_categories','code'),
('maintenance.asset_categories','company_id'),
('maintenance.asset_categories','id'),
('maintenance.asset_categories','name'),
('maintenance.asset_categories','status'),
('maintenance.asset_locations','branch_id'),
('maintenance.asset_locations','code'),
('maintenance.asset_locations','company_id'),
('maintenance.asset_locations','created_at'),
('maintenance.asset_locations','id'),
('maintenance.asset_locations','name'),
('maintenance.asset_locations','status'),
('maintenance.assets','asset_code'),
('maintenance.assets','branch_id'),
('maintenance.assets','category_id'),
('maintenance.assets','company_id'),
('maintenance.assets','created_at'),
('maintenance.assets','id'),
('maintenance.assets','location_id'),
('maintenance.assets','name'),
('maintenance.assets','status'),
('maintenance.maintenance_schedules','asset_id'),
('maintenance.maintenance_schedules','branch_id'),
('maintenance.maintenance_schedules','company_id'),
('maintenance.maintenance_schedules','created_at'),
('maintenance.maintenance_schedules','id'),
('maintenance.maintenance_schedules','interval_days'),
('maintenance.maintenance_schedules','schedule_code'),
('maintenance.maintenance_schedules','status'),
('maintenance.maintenance_work_orders','asset_id'),
('maintenance.maintenance_work_orders','branch_id'),
('maintenance.maintenance_work_orders','company_id'),
('maintenance.maintenance_work_orders','completed_at'),
('maintenance.maintenance_work_orders','created_at'),
('maintenance.maintenance_work_orders','id'),
('maintenance.maintenance_work_orders','priority'),
('maintenance.maintenance_work_orders','status'),
('maintenance.maintenance_work_orders','work_order_number'),
('maintenance.maintenance_service_records','asset_id'),
('maintenance.maintenance_service_records','branch_id'),
('maintenance.maintenance_service_records','company_id'),
('maintenance.maintenance_service_records','completed_at'),
('maintenance.maintenance_service_records','created_at'),
('maintenance.maintenance_service_records','id'),
('maintenance.maintenance_service_records','work_order_id'),
('maintenance.asset_warranties','asset_id'),
('maintenance.asset_warranties','branch_id'),
('maintenance.asset_warranties','company_id'),
('maintenance.asset_warranties','created_at'),
('maintenance.asset_warranties','ends_on'),
('maintenance.asset_warranties','id'),
('maintenance.asset_warranties','starts_on'),
('maintenance.maintenance_contracts','asset_id'),
('maintenance.maintenance_contracts','branch_id'),
('maintenance.maintenance_contracts','company_id'),
('maintenance.maintenance_contracts','created_at'),
('maintenance.maintenance_contracts','ends_on'),
('maintenance.maintenance_contracts','id'),
('maintenance.maintenance_contracts','starts_on'),
('maintenance.maintenance_contracts','status');

DO $$
DECLARE
    item record;
    expected boolean;
    actual boolean;
    checked_columns integer := 0;
    checked_tables integer := 0;
BEGIN

    IF EXISTS (
        SELECT 1 FROM pg_roles
        WHERE rolname = 'prime_press_runtime'
        AND (rolsuper OR rolbypassrls)
    ) THEN
        RAISE EXCEPTION 'Unsafe runtime role';
    END IF;

    FOR item IN
        SELECT
            n.nspname || '.' || c.relname AS table_name,
            a.attname AS column_name
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        JOIN pg_attribute a ON a.attrelid = c.oid
        WHERE n.nspname IN (
            'feedback','quality','maintenance'
        )
        AND c.relkind = 'r'
        AND a.attnum > 0
        AND NOT a.attisdropped
    LOOP

        SELECT EXISTS (
            SELECT 1 FROM phase10_expected_grants e
            WHERE e.table_name = item.table_name
            AND e.column_name = item.column_name
        )
        INTO expected;

        SELECT has_column_privilege(
            'prime_press_runtime',
            item.table_name,
            item.column_name,
            'SELECT'
        )
        INTO actual;

        IF actual IS DISTINCT FROM expected THEN
            RAISE EXCEPTION
                'Unexpected SELECT privilege: %.%',
                item.table_name,item.column_name;
        END IF;

        IF has_column_privilege(
            'prime_press_runtime',
            item.table_name,
            item.column_name,
            'INSERT,UPDATE,REFERENCES'
        ) THEN
            RAISE EXCEPTION
                'Unexpected column write privilege: %.%',
                item.table_name,item.column_name;
        END IF;

        checked_columns := checked_columns + 1;

    END LOOP;

    FOR item IN
        SELECT schemaname,tablename
        FROM pg_tables
        WHERE schemaname IN (
            'feedback','quality','maintenance'
        )
    LOOP

        IF has_table_privilege(
            'prime_press_runtime',
            item.schemaname || '.' || item.tablename,
            'SELECT,INSERT,UPDATE,DELETE,TRUNCATE,REFERENCES,TRIGGER'
        ) THEN
            RAISE EXCEPTION
                'Unexpected table-level privilege: %.%',
                item.schemaname,item.tablename;
        END IF;

        checked_tables := checked_tables + 1;

    END LOOP;

    IF checked_tables <> 33 THEN
        RAISE EXCEPTION 'Unexpected Phase 10 table count';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN (
            'feedback','quality','maintenance'
        )
        AND t.tgname IN (
            'z_phase10_write_gate',
            'z_phase10_truncate_gate'
        )
        AND t.tgenabled = 'O'
    ) <> 66 THEN
        RAISE EXCEPTION 'Security gate mismatch';
    END IF;

    IF (
        SELECT count(*)
        FROM pg_trigger t
        JOIN pg_class c ON c.oid = t.tgrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN (
            'feedback','quality','maintenance'
        )
        AND t.tgname = 'a_phase10_immutable_history'
        AND t.tgenabled = 'O'
    ) <> 10 THEN
        RAISE EXCEPTION 'Immutable history gate mismatch';
    END IF;

    RAISE NOTICE 'EXACT COLUMN PRIVILEGES: PASS (% columns checked)',checked_columns;
    RAISE NOTICE 'TABLE LEVEL PRIVILEGES DENIED: 33/33';
    RAISE NOTICE 'WRITE AND TRUNCATE GATES: 66/66';
    RAISE NOTICE 'IMMUTABLE HISTORY TRIGGERS: 10/10';

END;
$$;

SET LOCAL ROLE prime_press_runtime;

SELECT id,code,name,status FROM feedback.survey_templates WHERE company_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,template_id,version_number,status,effective_from,effective_to FROM feedback.survey_versions WHERE company_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,survey_version_id,question_code,question_type,rating_min,rating_max,display_order,is_required FROM feedback.survey_questions WHERE company_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,survey_version_id,submitted_at FROM feedback.survey_responses WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,code,name,status FROM feedback.complaint_categories WHERE company_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,category_id,priority,policy_version,response_minutes,resolution_minutes,status FROM feedback.complaint_sla_policies WHERE company_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,ticket_number,category_id,priority,status FROM feedback.complaint_tickets WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,business_date,response_count::text AS response_count,normalized_average::text AS normalized_average FROM feedback.rating_snapshots WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,code,name,checklist_type,status FROM quality.checklist_templates WHERE company_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,template_id,version_number,status,approved_at FROM quality.checklist_versions WHERE company_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,checklist_version_id,item_code,display_order,is_critical FROM quality.checklist_items WHERE company_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,checklist_version_id,schedule_code,interval_days,next_due_at,status FROM quality.inspection_schedules WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,checklist_version_id,inspection_number,started_at,completed_at,status FROM quality.inspections WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,limit_code,version_number,measurement_unit,minimum_value::text AS minimum_value,maximum_value::text AS maximum_value,status FROM quality.temperature_limit_versions WHERE company_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,asset_id,measurement_unit,measured_value::text AS measured_value,minimum_value::text AS minimum_value,maximum_value::text AS maximum_value FROM quality.temperature_logs WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,incident_number,severity,occurred_at,status FROM quality.safety_incidents WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,code,name,status FROM maintenance.asset_categories WHERE company_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,created_at,code,name,status FROM maintenance.asset_locations WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,created_at,name,asset_code,category_id,location_id,status FROM maintenance.assets WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,created_at,asset_id,schedule_code,status,interval_days FROM maintenance.maintenance_schedules WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,created_at,asset_id,work_order_number,status,priority,completed_at FROM maintenance.maintenance_work_orders WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,created_at,asset_id,work_order_id,completed_at FROM maintenance.maintenance_service_records WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,created_at,asset_id,starts_on,ends_on FROM maintenance.asset_warranties WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;
SELECT id,created_at,asset_id,status,starts_on,ends_on FROM maintenance.maintenance_contracts WHERE company_id IS NOT NULL AND branch_id IS NOT NULL ORDER BY id LIMIT 0;

\echo RUNTIME READ PROJECTIONS: 24/24 PASS

DO $$
BEGIN

    BEGIN
        PERFORM customer_id
        FROM feedback.survey_responses
        LIMIT 0;

        RAISE EXCEPTION 'Customer identity access unexpectedly allowed';

    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'CUSTOMER IDENTITY ACCESS: DENIED';
    END;

    BEGIN
        PERFORM description
        FROM feedback.complaint_tickets
        LIMIT 0;

        RAISE EXCEPTION 'Complaint description access unexpectedly allowed';

    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'COMPLAINT DESCRIPTION ACCESS: DENIED';
    END;

    BEGIN
        PERFORM description
        FROM quality.safety_incidents
        LIMIT 0;

        RAISE EXCEPTION 'Incident description access unexpectedly allowed';

    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'INCIDENT DESCRIPTION ACCESS: DENIED';
    END;

    BEGIN
        PERFORM id
        FROM feedback.survey_answers
        LIMIT 0;

        RAISE EXCEPTION 'Raw survey answer access unexpectedly allowed';

    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'RAW SURVEY ANSWER ACCESS: DENIED';
    END;

    BEGIN
        PERFORM id
        FROM maintenance.maintenance_costs
        LIMIT 0;

        RAISE EXCEPTION 'Maintenance cost access unexpectedly allowed';

    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'MAINTENANCE COST ACCESS: DENIED';
    END;

    BEGIN
        INSERT INTO maintenance.asset_categories DEFAULT VALUES;

        RAISE EXCEPTION 'Runtime insert unexpectedly allowed';

    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'RUNTIME INSERT: DENIED';
    END;

    BEGIN
        UPDATE maintenance.asset_categories
        SET name = 'UNAUTHORIZED'
        WHERE FALSE;

        RAISE EXCEPTION 'Runtime update unexpectedly allowed';

    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'RUNTIME UPDATE: DENIED';
    END;

    BEGIN
        DELETE FROM maintenance.asset_categories
        WHERE FALSE;

        RAISE EXCEPTION 'Runtime delete unexpectedly allowed';

    EXCEPTION WHEN insufficient_privilege THEN
        RAISE NOTICE 'RUNTIME DELETE: DENIED';
    END;

END;
$$;

RESET ROLE;

DO $$
DECLARE
    item record;
    total_rows bigint;
    content_hash text;
    preserved integer := 0;
BEGIN

    FOR item IN
        SELECT * FROM phase10_data_before
    LOOP

        EXECUTE format(
            'SELECT count(*),
             md5(coalesce(string_agg(
                 md5(to_jsonb(t)::text),
                 '''' ORDER BY md5(to_jsonb(t)::text)
             ),'''')) FROM %I.%I t',
            item.schema_name,item.table_name
        )
        INTO total_rows,content_hash;

        IF total_rows <> item.row_count
           OR content_hash IS DISTINCT FROM item.data_hash THEN
            RAISE EXCEPTION
                'Existing data changed: %.%',
                item.schema_name,item.table_name;
        END IF;

        preserved := preserved + 1;

    END LOOP;

    IF EXISTS (
        SELECT * FROM phase10_registry_before
        EXCEPT
        SELECT * FROM migration_control.applied_migrations
    ) THEN
        RAISE EXCEPTION 'Migration history changed';
    END IF;

    IF EXISTS (
        SELECT * FROM phase10_permissions_before
        EXCEPT
        SELECT * FROM access.permissions
    ) OR EXISTS (
        SELECT * FROM access.permissions
        EXCEPT
        SELECT * FROM phase10_permissions_before
    ) THEN
        RAISE EXCEPTION 'Permission catalog changed';
    END IF;

    IF EXISTS (
        SELECT * FROM phase10_roles_before
        EXCEPT
        SELECT * FROM access.role_permissions
    ) OR EXISTS (
        SELECT * FROM access.role_permissions
        EXCEPT
        SELECT * FROM phase10_roles_before
    ) THEN
        RAISE EXCEPTION 'Role permissions changed';
    END IF;

    RAISE NOTICE 'EXISTING DATASETS PRESERVED: %',preserved;
    RAISE NOTICE 'EXISTING PERMISSIONS: UNCHANGED';
    RAISE NOTICE 'EXISTING ROLE PERMISSIONS: UNCHANGED';

END;
$$;

INSERT INTO migration_control.applied_migrations
(migration_name,checksum_sha256,applied_by)
VALUES (
    '041-phase-10-restricted-read-access.sql',
    '2a6065246c956ef2f52715f7ea5bed7ad79b6b4dbddd86d662fbc607ead13b25',
    current_user
);

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 41 THEN
        RAISE EXCEPTION 'Migration registry mismatch';
    END IF;
END;
$$;

COMMIT;
