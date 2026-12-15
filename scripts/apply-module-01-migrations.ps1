[CmdletBinding()]
param(
    [ValidateSet("Plan", "Apply")]
    [string]$Mode = "Plan",

    [ValidateSet(5432, 55432)]
    [int]$Port = 5432
)

$ErrorActionPreference = "Stop"

$root = Split-Path -Parent $PSScriptRoot

$directory = Join-Path $root "docs\architecture\schema-drafts"
$manifestPath = Join-Path $root "docs\architecture\module-01-migration-manifest.json"
$fingerprintPath = Join-Path $root "docs\architecture\module-01-schema-fingerprint.json"
$schemaPath = Join-Path $root "apps\api\prisma\schema.prisma"

$database = "prime_and_press"

$expectedFingerprint = "02785ADF47476AB406C70061B04E671A0F7D28FABC1C00D942F324F3DC342D71"
$expectedSchemaHash = "A8DC3D6E113C3B847806B7BDB02165E7CD400C2EDF9E1CEEE1DD23831C025171"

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

$baseline = ConvertFrom-Json -InputObject (
    Get-Content $fingerprintPath -Raw
)

if ($baseline.fingerprint -ne $expectedFingerprint) {
    throw "Approved fingerprint mismatch."
}

$manifestHash = (
    Get-FileHash $manifestPath -Algorithm SHA256
).Hash

if ($manifestHash -ne $baseline.migration_manifest_sha256) {
    throw "Migration manifest has changed."
}

$schemaHash = (
    Get-FileHash $schemaPath -Algorithm SHA256
).Hash

if ($schemaHash -ne $expectedSchemaHash) {
    throw "Prisma schema checksum mismatch."
}

$drafts = @(
    Get-ChildItem $directory -Filter "*.sql" |
        Sort-Object Name
)

if ($manifest.Count -ne 15 -or $drafts.Count -ne 15) {
    throw "Unexpected migration inventory."
}

for ($i = 0; $i -lt 15; $i++) {
    $entry = $manifest[$i]
    $draft = $drafts[$i]

    $prefix = "{0:D3}-" -f ($i + 1)

    if (
        $entry.file -cne $draft.Name -or
        -not $draft.Name.StartsWith($prefix)
    ) {
        throw "Invalid migration sequence."
    }

    if ($entry.sha256 -notmatch '^[A-Fa-f0-9]{64}$') {
        throw "Invalid migration checksum."
    }

    $actualHash = (
        Get-FileHash $draft.FullName -Algorithm SHA256
    ).Hash

    if ($actualHash -ne $entry.sha256) {
        throw "Checksum mismatch: $($draft.Name)"
    }

    if ($draft.Length -ne $entry.bytes) {
        throw "Migration size mismatch: $($draft.Name)"
    }
}

$preflight = @'
SET LOCAL statement_timeout = '30s';
SET LOCAL lock_timeout = '2s';
SET LOCAL idle_in_transaction_session_timeout = '10s';

DO $guard$
BEGIN
    IF current_database() <> 'prime_and_press'
       OR session_user <> 'prime_press_migrator'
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
        RAISE EXCEPTION 'Database ownership transition required';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM pg_namespace
        WHERE nspname IN (
            'organization', 'identity', 'access',
            'configuration', 'audit', 'platform',
            'migration_control'
        )
    ) THEN
        RAISE EXCEPTION
            'Existing schema detected; fresh migration refused';
    END IF;
END;
$guard$;

SET LOCAL ROLE prime_press_owner;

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
'@

$postflight = @'
DO $verify$
DECLARE
    table_count integer;
    trigger_count integer;
    function_count integer;
    ledger_count integer;
    schema_count integer;
BEGIN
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

    SELECT count(*)
    INTO ledger_count
    FROM migration_control.applied_migrations;

    IF schema_count <> 6
       OR table_count <> 43
       OR trigger_count <> 19
       OR function_count <> 10
       OR ledger_count <> 15
    THEN
        RAISE EXCEPTION 'Migration inventory verification failed';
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
        RAISE EXCEPTION 'Migration ledger access is too broad';
    END IF;

    RAISE NOTICE 'Business schemas: 6/6 PASS';
    RAISE NOTICE 'Business tables: 43/43 PASS';
    RAISE NOTICE 'Enabled triggers: 19/19 PASS';
    RAISE NOTICE 'Trigger functions: 10/10 PASS';
    RAISE NOTICE 'Migration ledger: 15/15 PASS';
    RAISE NOTICE 'Constraint and index integrity: PASS';
    RAISE NOTICE 'Migration ledger isolation: PASS';
END;
$verify$;
'@

$arguments = @(
    "-X",
    "-h", "127.0.0.1",
    "-p", "$Port",
    "-U", "prime_press_migrator",
    "-d", $database,
    "-W",
    "-v", "ON_ERROR_STOP=1",
    "-P", "pager=off",
    "--single-transaction",
    "-c", $preflight
)

foreach ($entry in $manifest) {
    $file = Join-Path $directory $entry.file

    $safeName = $entry.file.Replace("'", "''")
    $safeHash = $entry.sha256.ToUpperInvariant()

    $ledgerInsert = @"
INSERT INTO migration_control.applied_migrations
    (migration_name, checksum_sha256, applied_by)
VALUES
    ('$safeName', '$safeHash', session_user);
"@

    $arguments += @(
        "-f", $file,
        "-c", $ledgerInsert
    )
}

$postflightArguments = @("-c", $postflight)
$arguments += $postflightArguments

if ($Mode -eq "Plan") {
    Write-Host "`n--- MIGRATION EXECUTION PLAN ---"
    Write-Host "Target database: $database"
    Write-Host "Migration login: prime_press_migrator"
    Write-Host "Effective owner: prime_press_owner"
    Write-Host "Approved migrations: 15/15"
    Write-Host "Migration ledger entries planned: 15"
    Write-Host "Single transaction: CONFIGURED"
    Write-Host "Advisory lock: CONFIGURED"
    Write-Host "Fresh database guard: CONFIGURED"
    Write-Host "Postflight integrity checks: CONFIGURED"
    Write-Host "Saved fingerprint baseline: VERIFIED"
    Write-Host "Database connection: NOT OPENED"
    Write-Host "Database modifications: NONE"
    return
}

& psql @arguments

if ($LASTEXITCODE -ne 0) {
    throw "Application migration failed."
}

Write-Host "Application migrations: 15/15 EXECUTED"
