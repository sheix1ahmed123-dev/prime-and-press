-- Phase 9 restricted SUPER_ADMIN read permission provisioning.
-- No operational permissions or user role assignments.

DO $$
BEGIN
    IF (
        SELECT count(*)
        FROM access.permissions
        WHERE identity_domain = 'STAFF'
          AND requires_approval = FALSE
          AND code IN (
            'branch_network.groups.read',
            'branch_network.policies.read',
            'branch_network.franchise.read',
            'branch_network.performance.read',
            'production.configuration.read',
            'production.plans.read',
            'production.batches.read',
            'production.distribution.read',
            'hospitality.properties.read',
            'hospitality.rooms.read',
            'hospitality.stays.read',
            'hospitality.room_service.read',
            'hospitality.reconciliation.read'
          )
    ) <> 13 THEN
        RAISE EXCEPTION 'Expected 13 restricted read permissions';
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
END;
$$;

INSERT INTO access.role_permissions
    (company_id,role_id,permission_id,identity_domain)
SELECT r.company_id,r.id,p.id,'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
  AND r.identity_domain = 'STAFF'
  AND r.status = 'ACTIVE'
  AND p.identity_domain = 'STAFF'
  AND p.requires_approval = FALSE
  AND p.code IN (
    'branch_network.groups.read',
    'branch_network.policies.read',
    'branch_network.franchise.read',
    'branch_network.performance.read',
    'production.configuration.read',
    'production.plans.read',
    'production.batches.read',
    'production.distribution.read',
    'hospitality.properties.read',
    'hospitality.rooms.read',
    'hospitality.stays.read',
    'hospitality.room_service.read',
    'hospitality.reconciliation.read'
  )
  AND NOT EXISTS (
    SELECT 1
    FROM access.role_permissions rp
    WHERE rp.company_id = r.company_id
      AND rp.role_id = r.id
      AND rp.permission_id = p.id
      AND rp.identity_domain = 'STAFF'
  );

DO $$
BEGIN
    IF EXISTS (
        SELECT r.id
        FROM access.roles r
        WHERE r.code = 'SUPER_ADMIN'
          AND r.identity_domain = 'STAFF'
          AND r.status = 'ACTIVE'
          AND (
              SELECT count(DISTINCT p.code)
              FROM access.role_permissions rp
              JOIN access.permissions p
                ON p.id = rp.permission_id
              WHERE rp.company_id = r.company_id
                AND rp.role_id = r.id
                AND rp.identity_domain = 'STAFF'
                AND p.identity_domain = 'STAFF'
                AND p.requires_approval = FALSE
                AND p.code IN (
                    'branch_network.groups.read',
                    'branch_network.policies.read',
                    'branch_network.franchise.read',
                    'branch_network.performance.read',
                    'production.configuration.read',
                    'production.plans.read',
                    'production.batches.read',
                    'production.distribution.read',
                    'hospitality.properties.read',
                    'hospitality.rooms.read',
                    'hospitality.stays.read',
                    'hospitality.room_service.read',
                    'hospitality.reconciliation.read'
                )
          ) <> 13
    ) THEN
        RAISE EXCEPTION 'Restricted role provisioning incomplete';
    END IF;
END;
$$;
