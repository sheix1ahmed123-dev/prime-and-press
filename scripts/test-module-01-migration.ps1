$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

$database = "prime_and_press_migration_rehearsal"
$directory = Join-Path $root "docs\architecture\schema-drafts"
$manifestPath = Join-Path $root "docs\architecture\module-01-migration-manifest.json"
$fingerprintPath = Join-Path $root "docs\architecture\module-01-schema-fingerprint.json"

$expectedFingerprint = "02785ADF47476AB406C70061B04E671A0F7D28FABC1C00D942F324F3DC342D71"

foreach ($name in @(
    "PGPASSWORD",
    "PGOPTIONS",
    "PGSERVICE",
    "PGSERVICEFILE"
)) {
    if (Test-Path "Env:$name") {
        throw "Unexpected environment variable: $name"
    }
}

# Verify the approved execution plan first.

& "$PSScriptRoot\apply-module-01-migrations.ps1" -Mode Plan

$manifest = ConvertFrom-Json -InputObject (
    Get-Content $manifestPath -Raw
)

$baseline = ConvertFrom-Json -InputObject (
    Get-Content $fingerprintPath -Raw
)

if ($manifest.Count -ne 15) {
    throw "Expected exactly 15 migrations."
}

if ($baseline.fingerprint -ne $expectedFingerprint) {
    throw "Fingerprint baseline mismatch."
}

$utf8 = New-Object System.Text.UTF8Encoding($false)

$temp = Join-Path `
    ([System.IO.Path]::GetTempPath()) `
    ("prime-press-rehearsal-" + [guid]::NewGuid().ToString("N"))

New-Item -ItemType Directory -Path $temp | Out-Null

$created = $false
$completed = $false
$cleanupPassed = $false

function Invoke-RehearsalSql {
    param(
        [string]$Target,
        [string]$Sql,
        [switch]$Quiet
    )

    if ($Target -notin @("postgres", $database)) {
        throw "Unsafe database target."
    }

    $arguments = @(
        "-X",
        "-h", "127.0.0.1",
        "-p", "5432",
        "-U", "postgres",
        "-d", $Target,
        "-W",
        "-v", "ON_ERROR_STOP=1",
        "-P", "pager=off"
    )

    if ($Quiet) {
        $arguments += @("-A", "-t", "-q")
    }

    $result = $Sql | & psql @arguments

    if ($LASTEXITCODE -ne 0) {
        throw "SQL execution failed on $Target."
    }

    return $result
}

function Get-RehearsalFingerprint {
    $dumpPath = Join-Path $temp "schema.sql"

    $arguments = @(
        "-h", "127.0.0.1",
        "-p", "5432",
        "-U", "postgres",
        "-d", $database,
        "-W",
        "--schema-only",
        "--no-comments",
        "--no-security-labels",
        "--no-tablespaces",
        "--encoding=UTF8",
        "--file=$dumpPath"
    )

    foreach ($schema in @(
        "organization",
        "identity",
        "access",
        "configuration",
        "audit",
        "platform"
    )) {
        $arguments += "--schema=$schema"
    }

    & pg_dump @arguments

    if ($LASTEXITCODE -ne 0) {
        throw "Rehearsal schema export failed."
    }

    $content = Get-Content $dumpPath -Raw

    $lines = @(
        $content -split "\r?\n" |
        Where-Object {
            $_ -notmatch '^\\(un)?restrict\s+' -and
            $_ -notmatch '^--'
        }
    )

    $normalized = (
        ($lines | ForEach-Object {
            $_.TrimEnd()
        }) -join "`n"
    ).Trim() + "`n"

    $normalizedPath = Join-Path $temp "normalized.sql"

    [System.IO.File]::WriteAllText(
        $normalizedPath,
        $normalized,
        $utf8
    )

    return (
        Get-FileHash $normalizedPath -Algorithm SHA256
    ).Hash
}

try {
    Write-Host "`n--- CREATE ISOLATED DATABASE ---" `
        -ForegroundColor Cyan

    # CREATE DATABASE fails if the name already exists.
    # Never overwrite or drop a pre-existing database.

    Invoke-RehearsalSql -Target "postgres" -Sql @'
CREATE DATABASE prime_and_press_migration_rehearsal
    OWNER prime_press_owner
    TEMPLATE template0
    CONNECTION LIMIT 5;
'@

    $created = $true

    Invoke-RehearsalSql -Target "postgres" -Sql @'
REVOKE ALL
ON DATABASE prime_and_press_migration_rehearsal
FROM PUBLIC;

ALTER DATABASE prime_and_press_migration_rehearsal
SET timezone TO 'UTC';

ALTER DATABASE prime_and_press_migration_rehearsal
SET statement_timeout TO '30s';

ALTER DATABASE prime_and_press_migration_rehearsal
SET lock_timeout TO '2s';

ALTER DATABASE prime_and_press_migration_rehearsal
SET idle_in_transaction_session_timeout TO '10s';
'@

    Write-Host "Isolated database: CREATED"

    $preflight = @'
BEGIN;

SET LOCAL statement_timeout = '30s';
SET LOCAL lock_timeout = '2s';

DO $guard$
BEGIN
    IF current_database()
        <> 'prime_and_press_migration_rehearsal'
    THEN
        RAISE EXCEPTION 'Unsafe database target';
    END IF;

    IF session_user <> 'postgres' THEN
        RAISE EXCEPTION 'Unexpected rehearsal login';
    END IF;

    IF (
        SELECT pg_get_userbyid(datdba)
        FROM pg_database
        WHERE datname = current_database()
    ) <> 'prime_press_owner' THEN
        RAISE EXCEPTION 'Unexpected database owner';
    END IF;

    IF NOT pg_try_advisory_xact_lock(710031, 1) THEN
        RAISE EXCEPTION 'Migration lock unavailable';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_namespace
        WHERE nspname IN (
            'organization',
            'identity',
            'access',
            'configuration',
            'audit',
            'platform',
            'migration_control'
        )
    ) THEN
        RAISE EXCEPTION 'Existing migration detected';
    END IF;
END;
$guard$;

SET LOCAL ROLE prime_press_owner;

CREATE SCHEMA migration_control
    AUTHORIZATION prime_press_owner;

REVOKE ALL ON SCHEMA migration_control FROM PUBLIC;

CREATE TABLE migration_control.applied_migrations (
    migration_name text PRIMARY KEY,
    checksum_sha256 text NOT NULL
        CHECK (checksum_sha256 ~ '^[A-Fa-f0-9]{64}$'),
    applied_at timestamptz NOT NULL DEFAULT now(),
    applied_by text NOT NULL
);

REVOKE ALL ON TABLE
    migration_control.applied_migrations
FROM PUBLIC;
'@

    $builder = New-Object System.Text.StringBuilder

    [void]$builder.AppendLine($preflight)

    foreach ($entry in $manifest) {
        $file = Join-Path $directory $entry.file

        if (
            (Get-FileHash $file -Algorithm SHA256).Hash `
                -ne $entry.sha256
        ) {
            throw "Migration checksum mismatch."
        }

        $content = Get-Content $file -Raw

        # Refuse explicit top-level transaction commands
        # or psql meta-commands in approved drafts.

        if (
            $content -match '(?im)^\s*(BEGIN\s*;|START\s+TRANSACTION\b|COMMIT\s*;|ROLLBACK\s*;)' -or
            $content -match '(?m)^\s*\\'
        ) {
            throw "Review transaction/meta-command in $($entry.file)"
        }

        [void]$builder.AppendLine($content)

        $name = $entry.file.Replace("'", "''")
        $hash = $entry.sha256.ToUpperInvariant()

        [void]$builder.AppendLine(
            "INSERT INTO migration_control.applied_migrations " +
            "(migration_name, checksum_sha256, applied_by) " +
            "VALUES ('$name', '$hash', session_user);"
        )
    }

    $postflight = @'
DO $verify$
DECLARE
    table_count integer;
    trigger_count integer;
    function_count integer;
    schema_count integer;
    ledger_count integer;
    row_count bigint;
    item record;
BEGIN
    SELECT count(*)
    INTO schema_count
    FROM pg_namespace
    WHERE nspname IN (
        'organization','identity','access',
        'configuration','audit','platform'
    )
    AND pg_get_userbyid(nspowner) = 'prime_press_owner';

    SELECT count(*)
    INTO table_count
    FROM pg_tables
    WHERE schemaname IN (
        'organization','identity','access',
        'configuration','audit','platform'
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
        'organization','identity','access',
        'configuration','audit','platform'
      );

    SELECT count(*)
    INTO function_count
    FROM pg_proc p
    JOIN pg_namespace n ON n.oid = p.pronamespace
    WHERE p.prorettype = 'trigger'::regtype
      AND n.nspname IN (
        'organization','identity','access',
        'configuration','audit','platform'
      );

    SELECT count(*)
    INTO ledger_count
    FROM migration_control.applied_migrations;

    IF schema_count <> 6
       OR table_count <> 43
       OR trigger_count <> 19
       OR function_count <> 10
       OR ledger_count <> 15
    THEN
        RAISE EXCEPTION
            'Migration inventory mismatch';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_constraint c
        JOIN pg_namespace n
            ON n.oid = c.connamespace
        WHERE n.nspname IN (
            'organization','identity','access',
            'configuration','audit','platform'
        )
        AND NOT c.convalidated
    ) THEN
        RAISE EXCEPTION 'Unvalidated constraint';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_index i
        JOIN pg_class c ON c.oid = i.indrelid
        JOIN pg_namespace n
            ON n.oid = c.relnamespace
        WHERE n.nspname IN (
            'organization','identity','access',
            'configuration','audit','platform'
        )
        AND (
            NOT i.indisvalid OR NOT i.indisready
        )
    ) THEN
        RAISE EXCEPTION 'Invalid index';
    END IF;

    FOR item IN
        SELECT schemaname, tablename
        FROM pg_tables
        WHERE schemaname IN (
            'organization','identity','access',
            'configuration','audit','platform'
        )
    LOOP
        EXECUTE format(
            'SELECT count(*) FROM %I.%I',
            item.schemaname,
            item.tablename
        ) INTO row_count;

        IF row_count <> 0 THEN
            RAISE EXCEPTION 'Unexpected business data';
        END IF;
    END LOOP;

    IF EXISTS (
        SELECT 1
        FROM pg_roles r
        WHERE r.rolname IN (
            'prime_press_runtime',
            'prime_press_auth',
            'prime_press_worker'
        )
        AND (
            has_schema_privilege(
                r.rolname,
                'migration_control',
                'USAGE'
            )
            OR has_table_privilege(
                r.rolname,
                'migration_control.applied_migrations',
                'SELECT,INSERT,UPDATE,DELETE,TRUNCATE'
            )
        )
    ) THEN
        RAISE EXCEPTION 'Ledger privilege violation';
    END IF;

    RAISE NOTICE 'Schemas: 6/6 PASS';
    RAISE NOTICE 'Business tables: 43/43 PASS';
    RAISE NOTICE 'Triggers: 19/19 PASS';
    RAISE NOTICE 'Trigger functions: 10/10 PASS';
    RAISE NOTICE 'Migration ledger: 15/15 PASS';
    RAISE NOTICE 'Business tables empty: PASS';
    RAISE NOTICE 'Index and constraint integrity: PASS';
    RAISE NOTICE 'Ledger isolation: PASS';
END;
$verify$;

COMMIT;
'@

    [void]$builder.AppendLine($postflight)

    $sqlPath = Join-Path $temp "rehearsal.sql"

    [System.IO.File]::WriteAllText(
        $sqlPath,
        $builder.ToString(),
        $utf8
    )

    Write-Host "`n--- EXECUTE ALL MIGRATIONS ---" `
        -ForegroundColor Cyan

    & psql -X `
        -h 127.0.0.1 `
        -p 5432 `
        -U postgres `
        -d $database `
        -W `
        -v ON_ERROR_STOP=1 `
        -P pager=off `
        -q `
        -f $sqlPath

    if ($LASTEXITCODE -ne 0) {
        throw "Migration rehearsal execution failed."
    }

    Write-Host "Migration execution: PASS"

    # Verify persistent ledger and duplicate protection
    # using a separate connection.

    $ledgerChecks = @'
BEGIN;

SET LOCAL ROLE prime_press_owner;

DO $test$
DECLARE
    item record;
BEGIN
    IF (
        SELECT count(*)
        FROM migration_control.applied_migrations
    ) <> 15 THEN
        RAISE EXCEPTION 'Persistent ledger mismatch';
    END IF;

    SELECT *
    INTO item
    FROM migration_control.applied_migrations
    LIMIT 1;

    BEGIN
        INSERT INTO migration_control.applied_migrations
            (migration_name, checksum_sha256, applied_by)
        VALUES (
            item.migration_name,
            item.checksum_sha256,
            session_user
        );

        RAISE EXCEPTION 'Duplicate ledger entry accepted';

    EXCEPTION
        WHEN unique_violation THEN
            RAISE NOTICE 'Duplicate migration ledger: PASS';
    END;

    RAISE NOTICE 'Persistent ledger: PASS';
END;
$test$;

ROLLBACK;

SELECT migration_name || '|' || checksum_sha256
FROM migration_control.applied_migrations
ORDER BY migration_name;
'@

    $actualLedger = @(
        Invoke-RehearsalSql `
            -Target $database `
            -Sql $ledgerChecks `
            -Quiet
    )

    $expectedLedger = @(
        $manifest | ForEach-Object {
            $_.file + "|" + $_.sha256.ToUpperInvariant()
        } | Sort-Object
    )

    if (
        ($actualLedger -join "`n") `
            -cne ($expectedLedger -join "`n")
    ) {
        throw "Persistent migration checksum mismatch."
    }

    Write-Host "Persistent migration checksums: 15/15 PASS"

    Write-Host "`n--- SCHEMA COMPARISON ---" `
        -ForegroundColor Cyan

    $actualFingerprint = Get-RehearsalFingerprint

    Write-Host "Expected: $expectedFingerprint"
    Write-Host "Actual:   $actualFingerprint"

    if ($actualFingerprint -ne $expectedFingerprint) {
        throw "Rehearsal schema fingerprint mismatch."
    }

    Write-Host "Schema fingerprint comparison: PASS"

    $completed = $true
}
finally {
    if ($created) {
        Write-Host "`n--- TEMPORARY DATABASE CLEANUP ---" `
            -ForegroundColor Cyan

        Invoke-RehearsalSql -Target "postgres" -Sql @'
DROP DATABASE prime_and_press_migration_rehearsal;
'@

        $cleanupPassed = $true
    }

    Remove-Item $temp `
        -Recurse -Force -ErrorAction SilentlyContinue
}

if (-not $completed -or -not $cleanupPassed) {
    throw "Rehearsal did not complete successfully."
}

git diff --check

if ($LASTEXITCODE -ne 0) {
    throw "Git diff check failed."
}

Write-Host "`n--- FINAL BATCH RESULT ---" `
    -ForegroundColor Cyan

Write-Host "Approved SQL migrations: 15/15 EXECUTED"
Write-Host "Business schemas: 6/6 PASS"
Write-Host "Business tables: 43/43 PASS"
Write-Host "Custom triggers: 19/19 PASS"
Write-Host "Trigger functions: 10/10 PASS"
Write-Host "Persistent migration ledger: 15/15 PASS"
Write-Host "Persistent migration checksums: PASS"
Write-Host "Duplicate ledger protection: PASS"
Write-Host "Ledger access isolation: PASS"
Write-Host "Constraint and index integrity: PASS"
Write-Host "Schema fingerprint comparison: PASS"
Write-Host "Temporary database cleanup: PASS"
Write-Host "Git diff check: PASS"
Write-Host "Application database: UNTOUCHED"
Write-Host "Application migration: NOT AUTHORIZED"
Write-Host "Concurrent lock rejection: NOT TESTED"
Write-Host "Restricted migrator login: NOT TESTED"