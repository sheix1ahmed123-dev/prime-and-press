[CmdletBinding()]
param(
    [ValidateSet("Verify", "RollbackTest")]
    [string]$Mode = "Verify"
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot

$draftDirectory = Join-Path $root `
    "docs\architecture\schema-drafts"

$manifestPath = Join-Path $root `
    "docs\architecture\module-01-migration-manifest.json"

$schemaPath = Join-Path $root `
    "apps\api\prisma\schema.prisma"

$expectedSchemaHash = "A8DC3D6E113C3B847806B7BDB02165E7CD400C2EDF9E1CEEE1DD23831C025171"

$database = "prime_and_press_validation"

foreach ($name in @(
    "PGPASSWORD",
    "PGOPTIONS",
    "PGSERVICE",
    "PGSERVICEFILE",
    "PRISMA_VALIDATION_DATABASE_URL",
    "PRIME_PRESS_TEST_PASSWORD"
)) {
    if (Test-Path "Env:$name") {
        throw "Unexpected environment variable: $name"
    }
}

$manifest = ConvertFrom-Json -InputObject (
    Get-Content $manifestPath -Raw
)

if ($manifest.Count -ne 15) {
    throw "Expected 15 approved SQL drafts."
}

$drafts = @(
    Get-ChildItem $draftDirectory -Filter "*.sql" |
        Sort-Object Name
)

if ($drafts.Count -ne 15) {
    throw "Unexpected SQL draft inventory."
}

for ($i = 0; $i -lt 15; $i++) {
    $entry = $manifest[$i]
    $draft = $drafts[$i]

    $prefix = "{0:D3}-" -f ($i + 1)

    if (
        $entry.file -ne $draft.Name -or
        -not $draft.Name.StartsWith($prefix)
    ) {
        throw "Invalid migration order at index $i."
    }

    if ($entry.sha256 -notmatch '^[A-Fa-f0-9]{64}$') {
        throw "Invalid manifest hash."
    }

    $actual = (
        Get-FileHash $draft.FullName -Algorithm SHA256
    ).Hash

    if ($actual -ne $entry.sha256) {
        throw "Migration checksum mismatch: $($draft.Name)"
    }

    if ($draft.Length -ne $entry.bytes) {
        throw "Migration file size mismatch."
    }
}

$schemaHash = (
    Get-FileHash $schemaPath -Algorithm SHA256
).Hash

if ($schemaHash -ne $expectedSchemaHash) {
    throw "Prisma schema checksum mismatch."
}

Write-Host "Migration order and checksums: 15/15 PASS"
Write-Host "Prisma schema checksum: PASS"

$preflight = @"
BEGIN;

SET LOCAL statement_timeout = '5s';
SET LOCAL lock_timeout = '2s';
SET LOCAL idle_in_transaction_session_timeout = '10s';

DO `$guard`$
BEGIN
    IF current_database() <> '$database'
       OR session_user <> 'postgres'
    THEN
        RAISE EXCEPTION 'Unsafe migration connection';
    END IF;

    IF NOT pg_try_advisory_xact_lock(710031, 1) THEN
        RAISE EXCEPTION 'Another migration is running';
    END IF;

    IF (
        SELECT pg_get_userbyid(datdba)
        FROM pg_database
        WHERE datname = current_database()
    ) <> 'prime_press_owner' THEN
        RAISE EXCEPTION 'Unexpected database owner';
    END IF;
END;
`$guard`$;

SET LOCAL ROLE prime_press_owner;
"@

$verification = @"
DO `$verify`$
DECLARE
    table_count integer;
    schema_count integer;
    trigger_count integer;
    function_count integer;
    r record;
    occupied boolean;
BEGIN
    IF current_user <> 'prime_press_owner' THEN
        RAISE EXCEPTION 'Unexpected effective role';
    END IF;

    SELECT count(*)
    INTO schema_count
    FROM pg_namespace
    WHERE nspname IN (
        'organization', 'identity', 'access',
        'configuration', 'audit', 'platform'
    )
    AND pg_get_userbyid(nspowner) = 'prime_press_owner';

    SELECT count(*)
    INTO table_count
    FROM pg_tables
    WHERE schemaname IN (
        'organization', 'identity', 'access',
        'configuration', 'audit', 'platform'
    )
    AND tableowner = 'prime_press_owner';

    SELECT count(*)
    INTO trigger_count
    FROM pg_trigger t
    JOIN pg_class c ON c.oid = t.tgrelid
    JOIN pg_namespace n ON n.oid = c.relnamespace
    WHERE NOT t.tgisinternal
      AND t.tgenabled = 'O'
      AND n.nspname IN (
          'organization', 'identity', 'access',
          'configuration', 'audit', 'platform'
      );

    SELECT count(*)
    INTO function_count
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE p.prorettype = 'trigger'::regtype
      AND n.nspname IN (
          'organization', 'identity', 'access',
          'configuration', 'audit', 'platform'
      );

    IF schema_count <> 6
       OR table_count <> 43
       OR trigger_count <> 19
       OR function_count <> 10
    THEN
        RAISE EXCEPTION 'Schema inventory mismatch';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_index i
        JOIN pg_class c ON c.oid = i.indrelid
        JOIN pg_namespace n ON n.oid = c.relnamespace
        WHERE n.nspname IN (
            'organization', 'identity', 'access',
            'configuration', 'audit', 'platform'
        )
        AND (NOT i.indisvalid OR NOT i.indisready)
    ) THEN
        RAISE EXCEPTION 'Invalid index detected';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_constraint c
        JOIN pg_namespace n ON n.oid = c.connamespace
        WHERE n.nspname IN (
            'organization', 'identity', 'access',
            'configuration', 'audit', 'platform'
        )
        AND NOT c.convalidated
    ) THEN
        RAISE EXCEPTION 'Unvalidated constraint detected';
    END IF;

    FOR r IN
        SELECT schemaname, tablename
        FROM pg_tables
        WHERE schemaname IN (
            'organization', 'identity', 'access',
            'configuration', 'audit', 'platform'
        )
    LOOP
        EXECUTE format(
            'SELECT EXISTS (SELECT 1 FROM %I.%I)',
            r.schemaname, r.tablename
        ) INTO occupied;

        IF occupied THEN
            RAISE EXCEPTION 'Unexpected validation data';
        END IF;
    END LOOP;

    RAISE NOTICE 'Schema ownership: PASS';
    RAISE NOTICE 'Business schemas: 6/6 PASS';
    RAISE NOTICE 'Business tables: 43/43 PASS';
    RAISE NOTICE 'Enabled triggers: 19/19 PASS';
    RAISE NOTICE 'Trigger functions: 10/10 PASS';
    RAISE NOTICE 'Index and constraint integrity: PASS';
    RAISE NOTICE 'Validation tables empty: PASS';
END;
`$verify`$;
"@

$rollbackTest = @"
CREATE SCHEMA migration_control
    AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA migration_control FROM PUBLIC;

CREATE TABLE migration_control.applied_migrations (
    migration_name text PRIMARY KEY,
    checksum_sha256 text NOT NULL,
    applied_at timestamptz NOT NULL DEFAULT now(),
    applied_by text NOT NULL,
    CONSTRAINT migration_checksum_valid
        CHECK (checksum_sha256 ~ '^[A-Fa-f0-9]{64}$')
);

REVOKE ALL ON TABLE
    migration_control.applied_migrations
FROM PUBLIC;

DO `$test`$
DECLARE
    duplicate_rejected boolean := false;
BEGIN
    INSERT INTO migration_control.applied_migrations
        (migration_name, checksum_sha256, applied_by)
    VALUES
        ('synthetic-test.sql', repeat('a',64), session_user);

    BEGIN
        INSERT INTO migration_control.applied_migrations
            (migration_name, checksum_sha256, applied_by)
        VALUES
            ('synthetic-test.sql', repeat('b',64), session_user);
    EXCEPTION WHEN unique_violation THEN
        duplicate_rejected := true;
    END;

    IF NOT duplicate_rejected THEN
        RAISE EXCEPTION 'Duplicate migration accepted';
    END IF;

    IF has_schema_privilege(
        'prime_press_runtime',
        'migration_control',
        'USAGE'
    ) OR has_schema_privilege(
        'prime_press_auth',
        'migration_control',
        'USAGE'
    ) OR has_schema_privilege(
        'prime_press_worker',
        'migration_control',
        'USAGE'
    ) THEN
        RAISE EXCEPTION 'Migration ledger access is too broad';
    END IF;

    RAISE NOTICE 'Migration ledger uniqueness: PASS';
    RAISE NOTICE 'Migration ledger isolation: PASS';
END;
`$test`$;
"@

$postflight = @"
ROLLBACK;

BEGIN TRANSACTION READ ONLY;

DO `$cleanup`$
BEGIN
    IF to_regnamespace('migration_control') IS NOT NULL THEN
        RAISE EXCEPTION 'Migration test rollback failed';
    END IF;

    RAISE NOTICE 'Migration test rollback: PASS';
END;
`$cleanup`$;

ROLLBACK;
"@

$command = $preflight + "`n" + $verification

if ($Mode -eq "RollbackTest") {
    $command += "`n" + $rollbackTest
}

$command += "`n" + $postflight

$command | & psql `
    -X `
    -h 127.0.0.1 `
    -p 5432 `
    -U postgres `
    -d $database `
    -W `
    -v ON_ERROR_STOP=1 `
    -P pager=off

if ($LASTEXITCODE -ne 0) {
    throw "Migration runner verification failed."
}

Write-Host "`n--- MIGRATION RUNNER RESULT ---"
Write-Host "Execution mode: $Mode"
Write-Host "Manifest integrity: PASS"
Write-Host "Database target protection: PASS"
Write-Host "Ownership and schema inventory: PASS"
Write-Host "Advisory lock acquisition: PASS"

if ($Mode -eq "RollbackTest") {
    Write-Host "Migration ledger duplicate protection: PASS"
    Write-Host "Migration ledger access isolation: PASS"
}

Write-Host "Transaction rollback: PASS"
Write-Host "Permanent database modifications: NONE"
Write-Host "Application migration: DISABLED"
