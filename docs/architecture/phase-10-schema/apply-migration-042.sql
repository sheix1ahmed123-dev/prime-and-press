\set ON_ERROR_STOP on
\pset pager off

BEGIN;

SET LOCAL lock_timeout = '10s';
SET LOCAL statement_timeout = '120s';

SELECT pg_advisory_xact_lock(
    hashtext('prime-and-press-migrations')::bigint
);

LOCK TABLE migration_control.applied_migrations
IN SHARE ROW EXCLUSIVE MODE;

LOCK TABLE access.permissions IN SHARE MODE;
LOCK TABLE access.roles IN SHARE MODE;

LOCK TABLE access.role_permissions
IN SHARE ROW EXCLUSIVE MODE;

DO $$
BEGIN

    IF current_database() <> 'prime_and_press' THEN
        RAISE EXCEPTION 'Incorrect database';
    END IF;

    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 41 THEN
        RAISE EXCEPTION 'Unexpected migration baseline';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM migration_control.applied_migrations
        WHERE migration_name LIKE '042-%'
    ) THEN
        RAISE EXCEPTION 'Duplicate migration';
    END IF;

END;
$$;

CREATE TEMP TABLE phase10_permissions_before AS
SELECT * FROM access.permissions;

CREATE TEMP TABLE phase10_roles_before AS
SELECT * FROM access.roles;

CREATE TEMP TABLE phase10_role_grants_before AS
SELECT * FROM access.role_permissions;

CREATE TEMP TABLE phase10_registry_before AS
SELECT * FROM migration_control.applied_migrations;

CREATE TEMP TABLE phase10_expected_role_grants AS
SELECT
    r.company_id,
    r.id AS role_id,
    p.id AS permission_id
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
AND r.identity_domain = 'STAFF'
AND r.status = 'ACTIVE'
AND p.identity_domain = 'STAFF'
AND p.status = 'ACTIVE'
AND p.requires_approval = FALSE
AND p.code IN ('feedback.surveys.read',
'feedback.responses.read',
'feedback.complaints.read',
'feedback.analytics.read',
'quality.checklists.read',
'quality.inspections.read',
'quality.temperatures.read',
'quality.incidents.read',
'maintenance.assets.read',
'maintenance.schedules.read',
'maintenance.work_orders.read',
'maintenance.contracts.read')
AND NOT EXISTS (
    SELECT 1
    FROM access.role_permissions rp
    WHERE rp.company_id = r.company_id
    AND rp.role_id = r.id
    AND rp.permission_id = p.id
);

SELECT count(*) AS expected_new_grants
FROM phase10_expected_role_grants;

SET LOCAL ROLE prime_press_owner;

-- Phase 10 restricted SUPER_ADMIN read permissions.
-- Requires Migration 041.
-- No controlled write permissions are assigned.

DO $$
BEGIN

    IF (
        SELECT count(*)
        FROM access.permissions
        WHERE code IN ('feedback.surveys.read',
'feedback.responses.read',
'feedback.complaints.read',
'feedback.analytics.read',
'quality.checklists.read',
'quality.inspections.read',
'quality.temperatures.read',
'quality.incidents.read',
'maintenance.assets.read',
'maintenance.schedules.read',
'maintenance.work_orders.read',
'maintenance.contracts.read')
        AND identity_domain = 'STAFF'
        AND requires_approval = FALSE
        AND status = 'ACTIVE'
    ) <> 12 THEN
        RAISE EXCEPTION 'Invalid restricted permission catalog';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM access.roles
        WHERE code = 'SUPER_ADMIN'
        AND identity_domain = 'STAFF'
        AND status = 'ACTIVE'
    ) THEN
        RAISE EXCEPTION 'Active STAFF SUPER_ADMIN role missing';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM access.role_permissions rp
        JOIN access.roles r ON r.id = rp.role_id
        JOIN access.permissions p ON p.id = rp.permission_id
        WHERE r.code = 'SUPER_ADMIN'
        AND r.identity_domain = 'STAFF'
        AND r.status = 'ACTIVE'
        AND p.code IN ('feedback.surveys.read',
'feedback.responses.read',
'feedback.complaints.read',
'feedback.analytics.read',
'quality.checklists.read',
'quality.inspections.read',
'quality.temperatures.read',
'quality.incidents.read',
'maintenance.assets.read',
'maintenance.schedules.read',
'maintenance.work_orders.read',
'maintenance.contracts.read')
        AND rp.revoked_at IS NOT NULL
    ) THEN
        RAISE EXCEPTION 'Previously revoked grant requires manual review';
    END IF;

END;
$$;

INSERT INTO access.role_permissions (
    company_id,
    role_id,
    permission_id,
    identity_domain
)
SELECT
    r.company_id,
    r.id,
    p.id,
    'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
AND r.identity_domain = 'STAFF'
AND r.status = 'ACTIVE'
AND p.identity_domain = 'STAFF'
AND p.status = 'ACTIVE'
AND p.requires_approval = FALSE
AND p.code IN ('feedback.surveys.read',
'feedback.responses.read',
'feedback.complaints.read',
'feedback.analytics.read',
'quality.checklists.read',
'quality.inspections.read',
'quality.temperatures.read',
'quality.incidents.read',
'maintenance.assets.read',
'maintenance.schedules.read',
'maintenance.work_orders.read',
'maintenance.contracts.read')
AND NOT EXISTS (
    SELECT 1
    FROM access.role_permissions rp
    WHERE rp.company_id = r.company_id
    AND rp.role_id = r.id
    AND rp.permission_id = p.id
);

DO $$
BEGIN

    IF EXISTS (
        SELECT 1
        FROM access.roles r
        CROSS JOIN access.permissions p
        WHERE r.code = 'SUPER_ADMIN'
        AND r.identity_domain = 'STAFF'
        AND r.status = 'ACTIVE'
        AND p.code IN ('feedback.surveys.read',
'feedback.responses.read',
'feedback.complaints.read',
'feedback.analytics.read',
'quality.checklists.read',
'quality.inspections.read',
'quality.temperatures.read',
'quality.incidents.read',
'maintenance.assets.read',
'maintenance.schedules.read',
'maintenance.work_orders.read',
'maintenance.contracts.read')
        AND p.identity_domain = 'STAFF'
        AND p.status = 'ACTIVE'
        AND p.requires_approval = FALSE
        AND NOT EXISTS (
            SELECT 1
            FROM access.role_permissions rp
            WHERE rp.company_id = r.company_id
            AND rp.role_id = r.id
            AND rp.permission_id = p.id
            AND rp.identity_domain = 'STAFF'
            AND rp.revoked_at IS NULL
        )
    ) THEN
        RAISE EXCEPTION 'Restricted role provisioning incomplete';
    END IF;

END;
$$;


RESET ROLE;

DO $$
DECLARE
    expected_count integer;
    actual_count integer;
BEGIN

    SELECT count(*)
    INTO expected_count
    FROM phase10_expected_role_grants;

    SELECT count(*)
    INTO actual_count
    FROM access.role_permissions rp
    WHERE NOT EXISTS (
        SELECT 1
        FROM phase10_role_grants_before b
        WHERE b.id = rp.id
    );

    IF expected_count <> actual_count THEN
        RAISE EXCEPTION 'Unexpected new grant count';
    END IF;

    IF EXISTS (
        SELECT * FROM phase10_role_grants_before
        EXCEPT
        SELECT * FROM access.role_permissions
    ) THEN
        RAISE EXCEPTION 'Existing role grants modified';
    END IF;

    IF EXISTS (
        SELECT
            rp.company_id,
            rp.role_id,
            rp.permission_id
        FROM access.role_permissions rp
        WHERE NOT EXISTS (
            SELECT 1
            FROM phase10_role_grants_before b
            WHERE b.id = rp.id
        )
        EXCEPT
        SELECT
            company_id,
            role_id,
            permission_id
        FROM phase10_expected_role_grants
    ) THEN
        RAISE EXCEPTION 'Unexpected permission assignment';
    END IF;

    IF EXISTS (
        SELECT
            company_id,
            role_id,
            permission_id
        FROM phase10_expected_role_grants
        EXCEPT
        SELECT
            company_id,
            role_id,
            permission_id
        FROM access.role_permissions
        WHERE revoked_at IS NULL
        AND identity_domain = 'STAFF'
    ) THEN
        RAISE EXCEPTION 'Expected grant missing';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM access.role_permissions rp
        JOIN access.permissions p
        ON p.id = rp.permission_id
        JOIN access.roles r
        ON r.id = rp.role_id
        WHERE NOT EXISTS (
            SELECT 1
            FROM phase10_role_grants_before b
            WHERE b.id = rp.id
        )
        AND (
            p.requires_approval
            OR p.code NOT LIKE '%.read'
            OR r.code <> 'SUPER_ADMIN'
            OR r.identity_domain <> 'STAFF'
            OR rp.identity_domain <> 'STAFF'
            OR rp.company_id <> r.company_id
            OR rp.revoked_at IS NOT NULL
        )
    ) THEN
        RAISE EXCEPTION 'Unauthorized grant detected';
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
        RAISE EXCEPTION 'Permission catalog modified';
    END IF;

    IF EXISTS (
        SELECT * FROM phase10_roles_before
        EXCEPT
        SELECT * FROM access.roles
    ) OR EXISTS (
        SELECT * FROM access.roles
        EXCEPT
        SELECT * FROM phase10_roles_before
    ) THEN
        RAISE EXCEPTION 'Existing roles modified';
    END IF;

    IF EXISTS (
        SELECT * FROM phase10_registry_before
        EXCEPT
        SELECT * FROM migration_control.applied_migrations
    ) OR EXISTS (
        SELECT * FROM migration_control.applied_migrations
        EXCEPT
        SELECT * FROM phase10_registry_before
    ) THEN
        RAISE EXCEPTION 'Migration history modified';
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
        RAISE EXCEPTION 'Operational protection gates changed';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_tables
        WHERE schemaname IN (
            'feedback','quality','maintenance'
        )
        AND has_table_privilege(
            'prime_press_runtime',
            schemaname || '.' || tablename,
            'INSERT,UPDATE,DELETE,TRUNCATE'
        )
    ) THEN
        RAISE EXCEPTION 'Unexpected runtime write privilege';
    END IF;

    RAISE NOTICE 'EXPECTED NEW ROLE GRANTS: %',expected_count;
    RAISE NOTICE 'ACTUAL NEW ROLE GRANTS: %',actual_count;
    RAISE NOTICE 'EXACT ROLE GRANT VERIFICATION: PASS';
    RAISE NOTICE 'EXISTING ROLE GRANTS: PRESERVED';
    RAISE NOTICE 'EXISTING ROLES: UNCHANGED';
    RAISE NOTICE 'PERMISSION CATALOG: UNCHANGED';
    RAISE NOTICE 'UNAUTHORIZED NEW GRANTS: ZERO';
    RAISE NOTICE 'NEW CONTROLLED WRITE GRANTS: ZERO';
    RAISE NOTICE 'OPERATIONAL PROTECTION GATES: 66/66';

END;
$$;

INSERT INTO migration_control.applied_migrations (
    migration_name,
    checksum_sha256,
    applied_by
)
VALUES (
    '042-phase-10-restricted-role-permissions.sql',
    'ec0da3dce755962aa09cdc2fbcf59082156a4c9a7297b56fa757f0031a5e775b',
    current_user
);

DO $$
BEGIN

    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 42 THEN
        RAISE EXCEPTION 'Migration registry count mismatch';
    END IF;

END;
$$;

COMMIT;
