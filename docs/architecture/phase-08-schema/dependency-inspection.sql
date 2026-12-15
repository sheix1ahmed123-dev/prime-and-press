\set ON_ERROR_STOP on
\pset pager off

BEGIN READ ONLY;

SET LOCAL statement_timeout = '30s';

SELECT current_database() AS database_name;

SELECT count(*) AS registered_migrations
FROM migration_control.applied_migrations;

SELECT migration_name,checksum_sha256
FROM migration_control.applied_migrations
WHERE migration_name LIKE '035%';

SELECT extname,extversion
FROM pg_extension
ORDER BY extname;

SELECT
    n.nspname AS schema_name,
    c.relname AS table_name,
    a.attname AS column_name,
    format_type(a.atttypid,a.atttypmod) AS data_type,
    a.attnotnull AS not_null
FROM pg_attribute a
JOIN pg_class c ON c.oid = a.attrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE a.attnum > 0
  AND NOT a.attisdropped
  AND c.relkind IN ('r','p')
  AND (
      (
          n.nspname IN (
              'organization','identity','menu',
              'dining','selling','billing',
              'payments','hr','platform','finance'
          )
          AND c.relname IN (
              'companies','brands','branches',
              'users','customers','customer_profiles',
              'items','item_variants',
              'modifier_groups','modifier_options',
              'branch_prices','branch_availability',
              'tables','table_sessions',
              'orders','order_items',
              'bills','payments','payment_methods',
              'refunds','employees','employee_assignments',
              'devices','registered_devices',
              'journal_entries'
          )
      )
      OR n.nspname = 'access'
      AND c.relname IN ('permissions','roles','role_permissions')
  )
ORDER BY n.nspname,c.relname,a.attnum;

SELECT
    n.nspname AS schema_name,
    c.relname AS table_name,
    con.conname AS constraint_name,
    pg_get_constraintdef(con.oid) AS definition
FROM pg_constraint con
JOIN pg_class c ON c.oid = con.conrelid
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE con.contype IN ('p','u')
  AND n.nspname IN (
      'organization','identity','menu',
      'dining','selling','billing',
      'payments','hr','platform','finance'
  )
  AND c.relname IN (
      'companies','brands','branches',
      'users','customers','customer_profiles',
      'items','item_variants',
      'modifier_groups','modifier_options',
      'branch_prices','branch_availability',
      'tables','table_sessions',
      'orders','order_items',
      'bills','payments','payment_methods',
      'refunds','employees','employee_assignments',
      'devices','registered_devices',
      'journal_entries'
  )
ORDER BY n.nspname,c.relname,con.conname;

SELECT
    schemaname,
    tablename,
    indexname,
    indexdef
FROM pg_indexes
WHERE schemaname IN (
    'organization','identity','menu',
    'dining','selling','billing',
    'payments','hr','platform','finance'
)
AND tablename IN (
    'users','customers','customer_profiles',
    'branches','items','item_variants',
    'tables','table_sessions','orders',
    'payments','employees','registered_devices'
)
ORDER BY schemaname,tablename,indexname;

SELECT
    table_schema,
    table_name
FROM information_schema.tables
WHERE table_schema IN (
    'organization','identity','platform'
)
AND table_type = 'BASE TABLE'
ORDER BY table_schema,table_name;

ROLLBACK;
