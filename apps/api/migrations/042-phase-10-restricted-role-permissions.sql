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
