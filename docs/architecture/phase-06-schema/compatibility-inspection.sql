SELECT current_database() AS database_name;

SELECT count(*) AS registered_migrations
FROM migration_control.applied_migrations;

SELECT count(*) AS remaining_phase06_schemas
FROM pg_namespace
WHERE nspname IN ('procurement','warehouse');

SELECT count(*) AS existing_supplier_tables
FROM information_schema.tables
WHERE table_schema='suppliers'
AND table_type='BASE TABLE';

SELECT
    n.nspname AS schema_name,
    t.relname AS table_name,
    c.contype AS constraint_type,
    pg_get_constraintdef(c.oid) AS key_definition
FROM pg_constraint c
JOIN pg_class t ON t.oid=c.conrelid
JOIN pg_namespace n ON n.oid=t.relnamespace
WHERE c.contype IN ('p','u')
AND n.nspname||'.'||t.relname IN (
    'organization.companies',
    'organization.branches',
    'identity.users',
    'configuration.currencies',
    'suppliers.suppliers',
    'inventory.ingredients',
    'inventory.units',
    'inventory.stock_locations',
    'inventory.stock_movements',
    'audit.approval_requests',
    'platform.stored_files',
    'finance.payables'
)
ORDER BY n.nspname,t.relname,c.contype;

SELECT
    column_name,
    data_type,
    is_nullable
FROM information_schema.columns
WHERE table_schema='inventory'
AND table_name='stock_movements'
ORDER BY ordinal_position;

SELECT indexname,indexdef
FROM pg_indexes
WHERE schemaname='inventory'
AND tablename='stock_movements';
