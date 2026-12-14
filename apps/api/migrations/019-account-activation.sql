SET LOCAL ROLE prime_press_owner;

GRANT UPDATE (
    status,
    activated_at,
    auth_version,
    version,
    updated_at
)
ON identity.users TO prime_press_auth;

INSERT INTO access.permissions (
    code,
    module_code,
    name,
    identity_domain,
    is_sensitive,
    requires_approval
)
VALUES (
    'staff.users.invite',
    1,
    'Issue staff activation invitation',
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
SELECT r.company_id, r.id, p.id, 'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
  AND r.identity_domain = 'STAFF'
  AND r.status = 'ACTIVE'
  AND p.code = 'staff.users.invite'
  AND NOT EXISTS (
      SELECT 1
      FROM access.role_permissions rp
      WHERE rp.company_id = r.company_id
        AND rp.role_id = r.id
        AND rp.permission_id = p.id
        AND rp.revoked_at IS NULL
  );
