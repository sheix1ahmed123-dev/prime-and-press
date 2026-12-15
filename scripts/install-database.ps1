[CmdletBinding()]
param(
    [ValidateSet("Plan", "Apply")]
    [string]$Mode = "Plan",

    [ValidateSet(5432, 55432)]
    [int]$Port = 55432
)

$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$database = "prime_and_press"

$manifest = Get-Content (
    Join-Path $root "docs\architecture\deployment-migration-manifest.json"
) -Raw | ConvertFrom-Json

if (
    $manifest.formatVersion -ne 1 -or
    $manifest.migrations.Count -ne 46 -or
    $manifest.initialMigrationCount -ne 15 -or
    $manifest.database -ne $database
) {
    throw "Invalid deployment manifest."
}

for ($i = 0; $i -lt 46; $i++) {
    $entry = $manifest.migrations[$i]
    $prefix = "{0:D3}-" -f ($i + 1)

    if ($i -lt 15) {
        $directory = "docs/architecture/schema-drafts"
    } else {
        $directory = "apps/api/migrations"
    }

    if (
        $entry.sequence -ne ($i + 1) -or
        $entry.file -notmatch '^\d{3}-[a-z0-9-]+\.sql$' -or
        -not $entry.file.StartsWith($prefix) -or
        $entry.path -cne "$directory/$($entry.file)"
    ) {
        throw "Invalid migration sequence or path."
    }

    $file = Join-Path $root $entry.path

    if (
        (Get-FileHash $file -Algorithm SHA256).Hash -ne $entry.sha256 -or
        (Get-Item $file).Length -ne $entry.bytes
    ) {
        throw "Migration integrity failure: $($entry.file)"
    }
}

if (
    $manifest.seed.path -cne "apps/api/seeds/001-initial-organization.sql" -or
    $manifest.seed.applyAfterMigration -ne 15
) {
    throw "Invalid seed configuration."
}

$seed = Join-Path $root $manifest.seed.path

if ((Get-FileHash $seed -Algorithm SHA256).Hash -ne $manifest.seed.sha256) {
    throw "Seed integrity failure."
}

Write-Host "Migration integrity: 46/46 PASS"
Write-Host "Seed integrity: PASS"
Write-Host "Target: 127.0.0.1:${Port}/$database"

& "$PSScriptRoot\apply-module-01-migrations.ps1" `
    -Mode Plan -Port $Port

if ($Mode -eq "Plan") {
    Write-Host "Database changes: NONE"
    return
}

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

$confirmation = Read-Host "Type INSTALL ${database}:${Port}"

if ($confirmation -cne "INSTALL ${database}:${Port}") {
    throw "Installation cancelled."
}

$common = @(
    "-X", "-h", "127.0.0.1",
    "-p", "$Port",
    "-U", "prime_press_migrator",
    "-d", $database,
    "-W",
    "-v", "ON_ERROR_STOP=1",
    "-P", "pager=off"
)

Write-Host "Applying initial 15 migrations..."

& "$PSScriptRoot\apply-module-01-migrations.ps1" `
    -Mode Apply -Port $Port

Write-Host "Applying initial organization seed..."

& psql @common -f $seed

if ($LASTEXITCODE -ne 0) {
    throw "Seed failed. Stop and review installation state."
}

$temp = Join-Path $env:TEMP (
    "pp-install-" + [guid]::NewGuid() + ".sql"
)

$sql = New-Object System.Text.StringBuilder

try {
    for ($i = 15; $i -lt 46; $i++) {
        $entry = $manifest.migrations[$i]
        $file = (Join-Path $root $entry.path).Replace("\", "/")

        if ($file.Contains("'")) {
            throw "Unsupported installation path."
        }

        $null = $sql.AppendLine("BEGIN;")
        $null = $sql.AppendLine("SET LOCAL ROLE prime_press_owner;")
        $null = $sql.AppendLine("SET LOCAL statement_timeout = '15min';")
        $null = $sql.AppendLine("SET LOCAL lock_timeout = '15s';")

        $guard = @"
DO `$guard`$
BEGIN
    IF current_database() <> 'prime_and_press'
       OR inet_server_port() <> $Port
       OR session_user <> 'prime_press_migrator'
    THEN
        RAISE EXCEPTION 'Unsafe installation target';
    END IF;

    IF NOT pg_try_advisory_xact_lock(710031, 1) THEN
        RAISE EXCEPTION 'Concurrent migration detected';
    END IF;

    IF (SELECT count(*) FROM migration_control.applied_migrations) <> $i THEN
        RAISE EXCEPTION 'Unexpected migration registry state';
    END IF;
END;
`$guard`$;
"@

        $null = $sql.AppendLine($guard)
        $null = $sql.AppendLine("\i '$file'")

        $insert = @"
INSERT INTO migration_control.applied_migrations
    (migration_name, checksum_sha256, applied_by)
VALUES
    ('$($entry.file)', '$($entry.sha256)', session_user);
"@

        $null = $sql.AppendLine($insert)
        $null = $sql.AppendLine("COMMIT;")
    }

    $null = $sql.AppendLine("BEGIN READ ONLY;")
    $null = $sql.AppendLine("SET LOCAL ROLE prime_press_owner;")

    $values = @(
        foreach ($entry in $manifest.migrations) {
            "('$($entry.file)', '$($entry.sha256)')"
        }
    ) -join ",`n"

    $verify = @"
DO `$verify`$
BEGIN
    IF (SELECT count(*) FROM migration_control.applied_migrations) <> 46 THEN
        RAISE EXCEPTION 'Incomplete migration registry';
    END IF;

    IF EXISTS (
        SELECT 1
        FROM (VALUES $values) AS expected(name, checksum)
        LEFT JOIN migration_control.applied_migrations actual
          ON actual.migration_name = expected.name
        WHERE actual.migration_name IS NULL
           OR upper(actual.checksum_sha256) <> expected.checksum
    ) THEN
        RAISE EXCEPTION 'Migration checksum verification failed';
    END IF;
END;
`$verify`$;
COMMIT;
"@

    $null = $sql.AppendLine($verify)

    [IO.File]::WriteAllText(
        $temp,
        $sql.ToString(),
        (New-Object System.Text.UTF8Encoding($false))
    )

    & psql @common -f $temp

    if ($LASTEXITCODE -ne 0) {
        throw "Installation failed. Do not rerun against partial database."
    }
}
finally {
    Remove-Item $temp -ErrorAction SilentlyContinue
}

Write-Host "Database installation: 46/46 PASS"
Write-Host "Next: configure application environment and bootstrap admin."
