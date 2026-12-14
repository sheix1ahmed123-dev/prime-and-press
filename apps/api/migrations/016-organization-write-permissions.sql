SET LOCAL ROLE prime_press_owner;

DO $$
BEGIN
    IF current_database() <> 'prime_and_press' THEN
        RAISE EXCEPTION 'Incorrect database';
    END IF;
END
$$;

GRANT UPDATE (
    name, legal_name, version, updated_at
) ON organization.companies
TO prime_press_runtime;

GRANT INSERT (
    company_id, name, code, created_by
) ON organization.brands
TO prime_press_runtime;

GRANT UPDATE (
    name, version, updated_at
) ON organization.brands
TO prime_press_runtime;

GRANT INSERT (
    company_id, brand_id, code, name,
    address, city, country_code, timezone,
    currency_code, business_day_cutoff, created_by
) ON organization.branches
TO prime_press_runtime;

GRANT UPDATE (
    name, address, city, timezone,
    business_day_cutoff, version, updated_at
) ON organization.branches
TO prime_press_runtime;

INSERT INTO access.permissions (
    code, module_code, name,
    identity_domain, is_sensitive,
    requires_approval
)
VALUES
    ('organization.company.update', 1,
     'Update company details', 'STAFF', TRUE, FALSE),

    ('organization.brands.create', 1,
     'Create brands', 'STAFF', TRUE, FALSE),

    ('organization.brands.update', 1,
     'Update brands', 'STAFF', TRUE, FALSE),

    ('organization.branches.create', 1,
     'Create branches', 'STAFF', TRUE, FALSE),

    ('organization.branches.update', 1,
     'Update branches', 'STAFF', TRUE, FALSE),

    ('staff.users.read', 1,
     'View staff users', 'STAFF', TRUE, FALSE),

    ('staff.roles.read', 1,
     'View staff roles', 'STAFF', TRUE, FALSE),

    ('staff.permissions.read', 1,
     'View permissions', 'STAFF', TRUE, FALSE)

ON CONFLICT (code) DO NOTHING;

INSERT INTO access.role_permissions (
    company_id, role_id, permission_id,
    identity_domain
)
SELECT
    r.company_id, r.id, p.id, 'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
  AND r.identity_domain = 'STAFF'
  AND r.status = 'ACTIVE'
  AND p.code IN (
      'organization.company.update',
      'organization.brands.create',
      'organization.brands.update',
      'organization.branches.create',
      'organization.branches.update',
      'staff.users.read',
      'staff.roles.read',
      'staff.permissions.read'
  )
  AND NOT EXISTS (
      SELECT 1
      FROM access.role_permissions rp
      WHERE rp.role_id = r.id
        AND rp.permission_id = p.id
        AND rp.revoked_at IS NULL
  );

DO $$
BEGIN
    IF NOT has_column_privilege(
        'prime_press_runtime',
        'organization.companies',
        'name',
        'UPDATE'
    ) THEN
        RAISE EXCEPTION 'Required update permission missing';
    END IF;

    IF has_column_privilege(
        'prime_press_runtime',
        'organization.companies',
        'id',
        'UPDATE'
    ) THEN
        RAISE EXCEPTION 'Protected company identity is writable';
    END IF;

    IF has_column_privilege(
        'prime_press_runtime',
        'organization.branches',
        'company_id',
        'UPDATE'
    ) THEN
        RAISE EXCEPTION 'Protected branch ownership is writable';
    END IF;

    IF has_column_privilege(
        'prime_press_runtime',
        'organization.branches',
        'currency_code',
        'UPDATE'
    ) THEN
        RAISE EXCEPTION 'Protected currency is writable';
    END IF;

    IF has_table_privilege(
        'prime_press_runtime',
        'organization.branches',
        'DELETE'
    ) THEN
        RAISE EXCEPTION 'Unauthorized deletion permission';
    END IF;

    IF NOT has_table_privilege(
        'prime_press_runtime',
        'audit.audit_events',
        'INSERT'
    ) THEN
        RAISE EXCEPTION 'Audit permission missing';
    END IF;

    RAISE NOTICE 'Restricted permission checks: PASS';
END
$$;
