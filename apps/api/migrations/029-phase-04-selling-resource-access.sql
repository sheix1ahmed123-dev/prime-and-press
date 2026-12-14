-- Controlled operational resource access.

GRANT USAGE ON SCHEMA dining,pos,kitchen
TO prime_press_runtime;

INSERT INTO access.permissions (
    code,module_code,name,identity_domain,
    is_sensitive,requires_approval
)
VALUES
    ('selling.dining.read','4','Read dining resources','STAFF',false,false),
    ('selling.dining.write','4','Manage dining resources','STAFF',false,false),
    ('selling.pos.read','3','Read POS resources','STAFF',false,false),
    ('selling.pos.write','3','Manage POS resources','STAFF',true,false),
    ('selling.kitchen.read','8','Read kitchen resources','STAFF',false,false),
    ('selling.kitchen.write','8','Manage kitchen resources','STAFF',true,false);

INSERT INTO access.role_permissions (
    company_id,role_id,permission_id,identity_domain
)
SELECT r.company_id,r.id,p.id,'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
  AND r.identity_domain = 'STAFF'
  AND p.code IN (
    'selling.dining.read',
    'selling.dining.write',
    'selling.pos.read',
    'selling.pos.write',
    'selling.kitchen.read',
    'selling.kitchen.write'
  );

-- Dining floors.

GRANT SELECT (
    id,company_id,branch_id,name,sort_order,status,version
) ON dining.floors TO prime_press_runtime;

GRANT INSERT (
    company_id,branch_id,name,sort_order
) ON dining.floors TO prime_press_runtime;

GRANT UPDATE (
    name,sort_order,version
) ON dining.floors TO prime_press_runtime;

-- Dining tables.

GRANT SELECT (
    id,company_id,branch_id,floor_id,code,name,
    capacity,position_x,position_y,status,version
) ON dining.tables TO prime_press_runtime;

GRANT INSERT (
    company_id,branch_id,floor_id,code,name,
    capacity,position_x,position_y
) ON dining.tables TO prime_press_runtime;

GRANT UPDATE (
    name,capacity,position_x,position_y,version
) ON dining.tables TO prime_press_runtime;

-- POS terminals.

GRANT SELECT (
    id,company_id,branch_id,code,name,
    device_id,status,version
) ON pos.terminals TO prime_press_runtime;

GRANT INSERT (
    company_id,branch_id,code,name
) ON pos.terminals TO prime_press_runtime;

GRANT UPDATE (
    name,version
) ON pos.terminals TO prime_press_runtime;

-- Kitchen stations.

GRANT SELECT (
    id,company_id,branch_id,code,name,
    sort_order,status,version
) ON kitchen.stations TO prime_press_runtime;

GRANT INSERT (
    company_id,branch_id,code,name,sort_order
) ON kitchen.stations TO prime_press_runtime;

GRANT UPDATE (
    name,sort_order,version
) ON kitchen.stations TO prime_press_runtime;

-- Kitchen routing rules.

GRANT SELECT (
    id,company_id,branch_id,station_id,
    item_id,category_id,priority,is_enabled
) ON kitchen.station_routes TO prime_press_runtime;

GRANT INSERT (
    company_id,branch_id,station_id,
    item_id,category_id,priority
) ON kitchen.station_routes TO prime_press_runtime;