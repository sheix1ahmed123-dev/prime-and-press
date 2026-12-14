SET LOCAL ROLE prime_press_owner;

DO $guard$
BEGIN
    IF current_database() <> 'prime_and_press' THEN
        RAISE EXCEPTION 'Incorrect database';
    END IF;
END
$guard$;

GRANT SELECT
ON configuration.system_settings
TO prime_press_runtime;

GRANT INSERT (
    company_id,
    setting_key,
    value_json,
    description,
    created_by
)
ON configuration.system_settings
TO prime_press_runtime;

GRANT UPDATE (
    value_json,
    version,
    updated_at
)
ON configuration.system_settings
TO prime_press_runtime;

INSERT INTO access.permissions (
    code,
    module_code,
    name,
    identity_domain,
    is_sensitive,
    requires_approval
)
VALUES
    (
        'settings.general.read',
        1,
        'Read general settings',
        'STAFF',
        TRUE,
        FALSE
    ),
    (
        'settings.general.update',
        1,
        'Update general settings',
        'STAFF',
        TRUE,
        FALSE
    )
ON CONFLICT (code) DO NOTHING;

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
  AND p.code IN (
      'settings.general.read',
      'settings.general.update'
  )
  AND NOT EXISTS (
      SELECT 1
      FROM access.role_permissions rp
      WHERE rp.company_id = r.company_id
        AND rp.role_id = r.id
        AND rp.permission_id = p.id
        AND rp.revoked_at IS NULL
  );

DO $verify$
BEGIN
    IF has_column_privilege(
        'prime_press_runtime',
        'configuration.system_settings',
        'is_system',
        'UPDATE'
    ) OR has_column_privilege(
        'prime_press_runtime',
        'configuration.system_settings',
        'company_id',
        'UPDATE'
    ) OR has_table_privilege(
        'prime_press_runtime',
        'configuration.system_settings',
        'DELETE'
    ) THEN
        RAISE EXCEPTION 'Unsafe settings permissions';
    END IF;

    RAISE NOTICE 'Settings permission checks: PASS';
END
$verify$;
