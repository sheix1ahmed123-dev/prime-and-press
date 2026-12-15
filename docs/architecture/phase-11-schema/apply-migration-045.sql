BEGIN;

SET LOCAL statement_timeout = '15min';
SET LOCAL lock_timeout = '15s';
SET LOCAL idle_in_transaction_session_timeout = '5min';

LOCK TABLE migration_control.applied_migrations
IN ACCESS EXCLUSIVE MODE;

LOCK TABLE access.permissions,
           access.roles,
           access.role_permissions
IN SHARE ROW EXCLUSIVE MODE;

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 44 THEN
        RAISE EXCEPTION 'Migration baseline changed';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM migration_control.applied_migrations
        WHERE migration_name LIKE '045%'
    ) THEN
        RAISE EXCEPTION 'Migration already registered';
    END IF;
END;
$$;

CREATE TEMP TABLE phase11_old_permissions AS
SELECT * FROM access.permissions;

CREATE TEMP TABLE phase11_old_roles AS
SELECT * FROM access.roles;

CREATE TEMP TABLE phase11_old_grants AS
SELECT * FROM access.role_permissions;

CREATE TEMP TABLE phase11_old_registry AS
SELECT * FROM migration_control.applied_migrations;

CREATE TEMP TABLE phase11_expected_grants AS
SELECT
    r.company_id,
    r.id AS role_id,
    p.id AS permission_id
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
  AND r.identity_domain = 'STAFF'
  AND r.status = 'ACTIVE'
  AND p.code IN ('integrations.clients.read','integrations.connections.read','integrations.exports.read','integrations.fiscal.read','integrations.providers.read','integrations.requests.read','integrations.verifications.read','integrations.webhooks.read')
  AND p.identity_domain = 'STAFF'
  AND p.status = 'ACTIVE'
  AND p.requires_approval = false
  AND NOT EXISTS (
      SELECT 1
      FROM access.role_permissions rp
      WHERE rp.company_id = r.company_id
        AND rp.role_id = r.id
        AND rp.permission_id = p.id
  );

SET LOCAL ROLE prime_press_owner;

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
        RAISE EXCEPTION 'Integration read permissions invalid';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM access.roles
        WHERE code = 'SUPER_ADMIN'
          AND identity_domain = 'STAFF'
          AND status = 'ACTIVE'
    ) THEN
        RAISE EXCEPTION 'Active staff SUPER_ADMIN missing';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM access.role_permissions rp
        JOIN access.roles r
          ON r.id = rp.role_id
         AND r.company_id = rp.company_id
        JOIN access.permissions p
          ON p.id = rp.permission_id
        WHERE r.code = 'SUPER_ADMIN'
          AND r.identity_domain = 'STAFF'
          AND r.status = 'ACTIVE'
          AND p.code IN ('integrations.clients.read','integrations.connections.read','integrations.exports.read','integrations.fiscal.read','integrations.providers.read','integrations.requests.read','integrations.verifications.read','integrations.webhooks.read')
          AND rp.revoked_at IS NOT NULL
    ) THEN
        RAISE EXCEPTION 'Previously revoked permission requires review';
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
  AND p.code IN ('integrations.clients.read','integrations.connections.read','integrations.exports.read','integrations.fiscal.read','integrations.providers.read','integrations.requests.read','integrations.verifications.read','integrations.webhooks.read')
  AND p.identity_domain = 'STAFF'
  AND p.status = 'ACTIVE'
  AND p.requires_approval = false
  AND NOT EXISTS (
      SELECT 1
      FROM access.role_permissions rp
      WHERE rp.company_id = r.company_id
        AND rp.role_id = r.id
        AND rp.permission_id = p.id
  );


RESET ROLE;

DO $$
DECLARE
    expected_count bigint;
    actual_count bigint;
BEGIN
    SELECT count(*)
    INTO expected_count
    FROM phase11_expected_grants;

    SELECT count(*)
    INTO actual_count
    FROM access.role_permissions rp
    WHERE NOT EXISTS (
        SELECT 1
        FROM phase11_old_grants old
        WHERE old.id = rp.id
    );

    IF actual_count <> expected_count THEN
        RAISE EXCEPTION 'New grant count mismatch';
    END IF;

    IF EXISTS (
        SELECT company_id,role_id,permission_id
        FROM phase11_expected_grants
        EXCEPT
        SELECT company_id,role_id,permission_id
        FROM access.role_permissions rp
        WHERE NOT EXISTS (
            SELECT 1
            FROM phase11_old_grants old
            WHERE old.id = rp.id
        )
    ) OR EXISTS (
        SELECT company_id,role_id,permission_id
        FROM access.role_permissions rp
        WHERE NOT EXISTS (
            SELECT 1
            FROM phase11_old_grants old
            WHERE old.id = rp.id
        )
        EXCEPT
        SELECT company_id,role_id,permission_id
        FROM phase11_expected_grants
    ) THEN
        RAISE EXCEPTION 'Unexpected new role grants';
    END IF;

    IF EXISTS (
        SELECT *
        FROM phase11_old_grants
        EXCEPT
        SELECT *
        FROM access.role_permissions
    ) THEN
        RAISE EXCEPTION 'Existing grants changed';
    END IF;

    IF EXISTS (
        SELECT *
        FROM phase11_old_permissions
        EXCEPT
        SELECT *
        FROM access.permissions
    ) OR EXISTS (
        SELECT *
        FROM access.permissions
        EXCEPT
        SELECT *
        FROM phase11_old_permissions
    ) THEN
        RAISE EXCEPTION 'Permission catalog changed';
    END IF;

    IF EXISTS (
        SELECT *
        FROM phase11_old_roles
        EXCEPT
        SELECT *
        FROM access.roles
    ) OR EXISTS (
        SELECT *
        FROM access.roles
        EXCEPT
        SELECT *
        FROM phase11_old_roles
    ) THEN
        RAISE EXCEPTION 'Role catalog changed';
    END IF;

    IF EXISTS (
        SELECT *
        FROM phase11_old_registry
        EXCEPT
        SELECT *
        FROM migration_control.applied_migrations
    ) OR EXISTS (
        SELECT *
        FROM migration_control.applied_migrations
        EXCEPT
        SELECT *
        FROM phase11_old_registry
    ) THEN
        RAISE EXCEPTION 'Existing registry changed';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM access.roles r
        CROSS JOIN access.permissions p
        WHERE r.code = 'SUPER_ADMIN'
          AND r.identity_domain = 'STAFF'
          AND r.status = 'ACTIVE'
          AND p.code IN ('integrations.clients.read','integrations.connections.read','integrations.exports.read','integrations.fiscal.read','integrations.providers.read','integrations.requests.read','integrations.verifications.read','integrations.webhooks.read')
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
        RAISE EXCEPTION 'SUPER_ADMIN read grants incomplete';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM access.role_permissions rp
        JOIN access.permissions p
          ON p.id = rp.permission_id
        WHERE NOT EXISTS (
            SELECT 1
            FROM phase11_old_grants old
            WHERE old.id = rp.id
        )
          AND (
              p.requires_approval = true
              OR p.code NOT IN ('integrations.clients.read','integrations.connections.read','integrations.exports.read','integrations.fiscal.read','integrations.providers.read','integrations.requests.read','integrations.verifications.read','integrations.webhooks.read')
              OR rp.identity_domain <> 'STAFF'
              OR rp.revoked_at IS NOT NULL
          )
    ) THEN
        RAISE EXCEPTION 'Unauthorized grant created';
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

    RAISE NOTICE 'NEW READ GRANTS: %',actual_count;
    RAISE NOTICE 'SUPER_ADMIN READ PERMISSIONS: 8/8 PASS';
    RAISE NOTICE 'EXISTING GRANTS: PRESERVED';
    RAISE NOTICE 'PERMISSION CATALOG: PRESERVED';
    RAISE NOTICE 'ROLE CATALOG: PRESERVED';
    RAISE NOTICE 'CONTROLLED WRITE GRANTS ADDED: 0';
    RAISE NOTICE 'OPERATIONAL GATES: 30/30';
END;
$$;

INSERT INTO migration_control.applied_migrations (
    migration_name,
    checksum_sha256,
    applied_by
)
VALUES (
    '045-phase-11-restricted-role-permissions.sql',
    'd859ee201d944f31cb35f6b32db7ff648c793db01f107c4ae5316415a96b1954',
    current_user
);

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 45 THEN
        RAISE EXCEPTION 'Migration registry count mismatch';
    END IF;
END;
$$;

COMMIT;
