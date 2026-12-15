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
