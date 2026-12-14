& {
    $ErrorActionPreference = "Stop"

    $root = "C:\Users\hp\OneDrive\Desktop\prime-and-press"
    Set-Location $root

    $utf8 = [Text.UTF8Encoding]::new($false)

    $definitions = @(
        @{
            Table = "menu.categories"
            Insert = "code,name,parent_id,description,sort_order"
            Update = "name,parent_id,description,sort_order"
        },
        @{
            Table = "menu.items"
            Insert = "category_id,code,name,description,preparation_minutes,track_inventory"
            Update = "category_id,name,description,preparation_minutes"
        },
        @{
            Table = "menu.item_variants"
            Insert = "item_id,code,name,is_default"
            Update = "name"
        },
        @{
            Table = "menu.modifier_groups"
            Insert = "name,min_selections,max_selections"
            Update = "name"
        },
        @{
            Table = "menu.modifier_options"
            Insert = "group_id,name,price_delta_minor,currency_code"
            Update = "name"
        },
        @{
            Table = "recipes.recipes"
            Insert = "variant_id,name"
            Update = "name"
        },
        @{
            Table = "inventory.units"
            Insert = "code,name,dimension"
            Update = "name"
        },
        @{
            Table = "inventory.ingredient_categories"
            Insert = "name"
            Update = "name"
        },
        @{
            Table = "inventory.ingredients"
            Insert = "category_id,base_unit_id,code,name,description,is_perishable,shelf_life_days"
            Update = "name,description"
        },
        @{
            Table = "suppliers.suppliers"
            Insert = "code,name,legal_name,email,phone,payment_terms_days"
            Update = "name,legal_name,email,phone"
        },
        @{
            Table = "suppliers.contacts"
            Insert = "supplier_id,name,designation,email,phone,is_primary"
            Update = "name,designation,email,phone"
        }
    )

    $reportPath = Join-Path $root `
        "docs\architecture\phase-03-schema\catalog-compatibility.json"

    $catalog = Get-Content $reportPath -Raw |
        ConvertFrom-Json

    $grants = @()
    $checks = @()

    foreach ($definition in $definitions) {

        $table = $definition.Table

        $insert = @("company_id") +
            $definition.Insert.Split(",")

        $update = $definition.Update.Split(",") +
            @("version")

        $tableColumns = @(
            $catalog.DatabaseColumns |
                Where-Object { $_.table -eq $table } |
                ForEach-Object { $_.column }
        )

        if ("updated_at" -in $tableColumns) {
            $update += "updated_at"
        }

        $actual = @(
            $catalog.DatabaseColumns |
                Where-Object { $_.table -eq $table } |
                ForEach-Object { $_.column }
        )

        $required = @(
            $insert + $update + @("id") |
                Sort-Object -Unique
        )

        $missing = @(
            $required |
                Where-Object { $_ -notin $actual }
        )

        if ($missing.Count -gt 0) {
            throw "Column mismatch in ${table}: $($missing -join ', ')"
        }

        $insertFields = $insert -join ","
        $updateFields = $update -join ","

        $grants += "GRANT INSERT ($insertFields) ON $table TO prime_press_runtime;"

        $grants += "GRANT UPDATE ($updateFields) ON $table TO prime_press_runtime;"

        $returnFields = @(
            @("id","version") +
            $definition.Insert.Split(",") +
            $definition.Update.Split(",") |
                Sort-Object -Unique
        ) -join ","

        $nullValues = (
            $insert |
                ForEach-Object { "NULL" }
        ) -join ","

        $assignments = (
            $update |
                ForEach-Object { "$_ = NULL" }
        ) -join ","

        $checks += "EXPLAIN (COSTS OFF) INSERT INTO $table ($insertFields) VALUES ($nullValues) RETURNING $returnFields;"

        $checks += "EXPLAIN (COSTS OFF) UPDATE $table SET $assignments WHERE company_id IS NULL AND id IS NULL AND version = 1 RETURNING $returnFields;"
    }

    Write-Host "Write column compatibility: 11/11 PASS" `
        -ForegroundColor Green

    $permissions = @'
INSERT INTO access.permissions (
    code,module_code,name,identity_domain,
    is_sensitive,requires_approval
)
VALUES
    ('menu.catalog.write',9,'Manage menu catalog','STAFF',FALSE,FALSE),
    ('recipes.catalog.write',9,'Manage recipe definitions','STAFF',TRUE,FALSE),
    ('inventory.catalog.write',13,'Manage inventory catalog','STAFF',TRUE,FALSE),
    ('suppliers.catalog.write',15,'Manage supplier catalog','STAFF',TRUE,FALSE);

INSERT INTO access.role_permissions (
    company_id,role_id,permission_id,identity_domain
)
SELECT
    r.company_id,r.id,p.id,'STAFF'
FROM access.roles r
CROSS JOIN access.permissions p
WHERE r.code = 'SUPER_ADMIN'
  AND r.identity_domain = 'STAFF'
  AND r.status = 'ACTIVE'
  AND p.code IN (
      'menu.catalog.write',
      'recipes.catalog.write',
      'inventory.catalog.write',
      'suppliers.catalog.write'
  );
'@

    $migrationName = "022-phase-03-catalog-write-access.sql"

    $migrationPath = Join-Path $root `
        "apps\api\migrations\$migrationName"

    $sql = $permissions + "`n" +
        ($grants -join "`n") + "`n"

    if (Test-Path $migrationPath) {
        if ([IO.File]::ReadAllText($migrationPath) -ne $sql) {
            throw "Existing migration differs."
        }
    }
    else {
        [IO.File]::WriteAllText(
            $migrationPath,$sql,$utf8
        )
    }

    $hash = (
        Get-FileHash $migrationPath -Algorithm SHA256
    ).Hash

    $before = @'
BEGIN;

SET LOCAL statement_timeout = '60s';
SET LOCAL lock_timeout = '5s';

SELECT pg_advisory_xact_lock(
    hashtext('prime-and-press-migrations')::bigint
);

DO $guard$
BEGIN
    IF current_database() <> 'prime_and_press' THEN
        RAISE EXCEPTION 'Incorrect application database';
    END IF;

    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 21 THEN
        RAISE EXCEPTION 'Expected 21 registered migrations';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM migration_control.applied_migrations
        WHERE migration_name =
            '021-phase-03-catalog-read-access.sql'
        AND checksum_sha256 =
            'AA1983B6866B1BCEE5033F78D13344B24868C27C8BB76F781D9678B684623C34'
    ) THEN
        RAISE EXCEPTION 'Migration 021 checksum mismatch';
    END IF;
END
$guard$;

SET LOCAL ROLE prime_press_owner;
'@

    $runtime = @'
RESET ROLE;
SET LOCAL ROLE prime_press_runtime;
'@

    $auditCheck = @'
EXPLAIN (COSTS OFF)
INSERT INTO audit.audit_events (
    company_id,actor_user_id,actor_type,
    action,resource_type,resource_id,
    request_id,result,before_data,after_data
)
VALUES (
    NULL,NULL,'STAFF',
    'catalog.resource.create',
    'menu.categories',NULL,
    NULL,'SUCCESS',NULL,NULL
);
'@

    $security = @'
RESET ROLE;

DO $verify$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN (
            'menu','recipes','inventory','suppliers'
        )
        AND c.relkind = 'r'
        AND (
            has_table_privilege(
                'prime_press_runtime',c.oid,'DELETE'
            )
            OR has_table_privilege(
                'prime_press_runtime',c.oid,'TRUNCATE'
            )
            OR has_table_privilege(
                'prime_press_runtime',c.oid,'INSERT'
            )
            OR has_table_privilege(
                'prime_press_runtime',c.oid,'UPDATE'
            )
        )
    ) THEN
        RAISE EXCEPTION 'Unexpected broad table privileges';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_class c
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN (
            'menu','recipes','inventory','suppliers'
        )
        AND c.relkind = 'r'
        AND (n.nspname || '.' || c.relname) NOT IN (
            'menu.categories',
            'menu.items',
            'menu.item_variants',
            'menu.modifier_groups',
            'menu.modifier_options',
            'recipes.recipes',
            'inventory.units',
            'inventory.ingredient_categories',
            'inventory.ingredients',
            'suppliers.suppliers',
            'suppliers.contacts'
        )
        AND (
            has_any_column_privilege(
                'prime_press_runtime',c.oid,'INSERT'
            )
            OR has_any_column_privilege(
                'prime_press_runtime',c.oid,'UPDATE'
            )
        )
    ) THEN
        RAISE EXCEPTION 'Restricted resource write access';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_proc p
        JOIN pg_namespace n ON n.oid = p.pronamespace
        WHERE n.nspname = 'inventory'
          AND p.proname = 'post_stock_movement'
          AND (
              has_function_privilege(
                  'prime_press_runtime',p.oid,'EXECUTE'
              )
              OR has_function_privilege(
                  'prime_press_worker',p.oid,'EXECUTE'
              )
              OR has_function_privilege(
                  'prime_press_auth',p.oid,'EXECUTE'
              )
          )
    ) THEN
        RAISE EXCEPTION 'Stock engine access must remain blocked';
    END IF;
END
$verify$;
'@

    $registration = @"
INSERT INTO migration_control.applied_migrations (
    migration_name,
    checksum_sha256,
    applied_at,
    applied_by
)
VALUES (
    '$migrationName',
    '$hash',
    now(),
    current_user
);

DO `$ledger`$
BEGIN
    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 22 THEN
        RAISE EXCEPTION 'Migration ledger verification failed';
    END IF;
END
`$ledger`$;

COMMIT;
"@

    $runner = Join-Path $env:TEMP `
        "prime-press-migration-022.sql"

    $fullSql = @(
        $before
        $sql
        $runtime
        ($checks -join "`n")
        $auditCheck
        $security
        $registration
    ) -join "`n"

    [IO.File]::WriteAllText(
        $runner,$fullSql,$utf8
    )

    try {
        psql -X `
            -h 127.0.0.1 `
            -p 5432 `
            -U postgres `
            -d prime_and_press `
            -W `
            -v ON_ERROR_STOP=1 `
            -P pager=off `
            -q `
            -f $runner

        if ($LASTEXITCODE -ne 0) {
            throw "Migration 022 failed. Do not retry blindly."
        }
    }
    finally {
        Remove-Item $runner -Force `
            -ErrorAction SilentlyContinue
    }

    $state = @"

## Phase 3 - Controlled catalog write access

- Migration 022: APPLIED.
- Registered migrations: 22.
- SHA256: $hash
- Catalog read resources: 24.
- Catalog write resources: 11.
- Catalog validation tests: 31 passed.
- Catalog write RBAC permissions: 4.
- Initial assignment: SUPER_ADMIN only.
- Column-level INSERT and UPDATE grants: applied.
- Write query planning: 22/22 passed.
- Audit INSERT planning: passed.
- Direct stock mutations: blocked.
- Stock engine execution: blocked.
- Live business transactions: NOT VERIFIED.
- Frontend management screens: pending.
- Phase 3 progress: 2/5.

"@

    [IO.File]::AppendAllText(
        (Join-Path $root "PROJECT_STATE.md"),
        $state,
        $utf8
    )

    Write-Host "`n========================================" -ForegroundColor Green
    Write-Host " MIGRATION 022: APPLIED"
    Write-Host " REGISTERED MIGRATIONS: 22"
    Write-Host " CONTROLLED WRITE RESOURCES: 11"
    Write-Host " WRITE QUERY PLANNING: 22/22 PASS"
    Write-Host " AUDIT QUERY PLANNING: PASS"
    Write-Host " WRITE RBAC PERMISSIONS: 4"
    Write-Host " COLUMN-LEVEL GRANTS: APPLIED"
    Write-Host " BROAD TABLE WRITES: BLOCKED"
    Write-Host " DIRECT STOCK MUTATIONS: BLOCKED"
    Write-Host " STOCK ENGINE EXECUTION: BLOCKED"
    Write-Host " PROJECT STATE: UPDATED"
    Write-Host " SHA256: $hash"
    Write-Host "========================================" -ForegroundColor Green
}