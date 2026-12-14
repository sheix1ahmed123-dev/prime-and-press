SET LOCAL ROLE prime_press_owner;

DO $guard$
BEGIN
    IF current_database() <> 'prime_and_press' THEN
        RAISE EXCEPTION 'Incorrect database';
    END IF;
END
$guard$;

GRANT INSERT (
    company_id,
    email,
    normalized_email,
    display_name,
    phone,
    created_by
)
ON identity.users TO prime_press_runtime;

GRANT UPDATE (
    display_name,
    phone,
    version,
    updated_at
)
ON identity.users TO prime_press_runtime;

GRANT SELECT (
    id,
    company_id,
    display_name,
    email,
    phone,
    status,
    version,
    created_at,
    updated_at
)
ON identity.users TO prime_press_runtime;

GRANT SELECT
ON audit.audit_events TO prime_press_runtime;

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
        'staff.users.create',
        1,
        'Create invited staff account',
        'STAFF',
        TRUE,
        FALSE
    ),
    (
        'staff.users.update',
        1,
        'Update staff profile',
        'STAFF',
        TRUE,
        FALSE
    ),
    (
        'staff.users.deactivate',
        1,
        'Deactivate staff account',
        'STAFF',
        TRUE,
        TRUE
    ),
    (
        'staff.roles.assign',
        1,
        'Assign staff role',
        'STAFF',
        TRUE,
        TRUE
    ),
    (
        'staff.roles.revoke',
        1,
        'Revoke staff role',
        'STAFF',
        TRUE,
        TRUE
    ),
    (
        'staff.permissions.manage',
        1,
        'Manage role permissions',
        'STAFF',
        TRUE,
        TRUE
    ),
    (
        'audit.events.read',
        1,
        'Read audit events',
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
      'staff.users.create',
      'staff.users.update',
      'staff.users.deactivate',
      'staff.roles.assign',
      'staff.roles.revoke',
      'staff.permissions.manage',
      'audit.events.read'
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
    IF NOT has_column_privilege(
        'prime_press_runtime',
        'identity.users',
        'display_name',
        'UPDATE'
    ) THEN
        RAISE EXCEPTION 'Staff update grant missing';
    END IF;

    IF has_column_privilege(
        'prime_press_runtime',
        'identity.users',
        'auth_version',
        'UPDATE'
    ) THEN
        RAISE EXCEPTION 'Unsafe auth version privilege';
    END IF;

    IF has_column_privilege(
        'prime_press_runtime',
        'identity.users',
        'status',
        'UPDATE'
    ) THEN
        RAISE EXCEPTION 'Unsafe account status privilege';
    END IF;

    IF has_column_privilege(
        'prime_press_runtime',
        'identity.users',
        'status',
        'INSERT'
    ) THEN
        RAISE EXCEPTION 'Unsafe account creation privilege';
    END IF;

    IF has_table_privilege(
        'prime_press_runtime',
        'identity.users',
        'DELETE'
    ) THEN
        RAISE EXCEPTION 'Unsafe staff deletion privilege';
    END IF;

    IF has_table_privilege(
        'prime_press_runtime',
        'audit.audit_events',
        'UPDATE'
    ) OR has_table_privilege(
        'prime_press_runtime',
        'audit.audit_events',
        'DELETE'
    ) THEN
        RAISE EXCEPTION 'Unsafe audit modification privilege';
    END IF;

    IF (
        SELECT count(*)
        FROM access.permissions
        WHERE code IN (
            'staff.users.create',
            'staff.users.update',
            'staff.users.deactivate',
            'staff.roles.assign',
            'staff.roles.revoke',
            'staff.permissions.manage',
            'audit.events.read'
        )
    ) <> 7 THEN
        RAISE EXCEPTION 'Staff permission catalog incomplete';
    END IF;

    RAISE NOTICE 'Staff permission safety checks: PASS';
END
$verify$;
