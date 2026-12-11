[CmdletBinding()]
param(
    [ValidateSet(
        "prime_and_press_validation",
        "prime_and_press"
    )]
    [string]$Database = "prime_and_press_validation"
)

$ErrorActionPreference = "Stop"

foreach ($name in @(
    "PGPASSWORD",
    "PGOPTIONS",
    "PGSERVICE",
    "PGSERVICEFILE"
)) {
    if (Test-Path "Env:$name") {
        throw "Unexpected PostgreSQL environment variable: $name"
    }
}

$schemas = @(
    "organization",
    "identity",
    "access",
    "configuration",
    "audit",
    "platform"
)

$tempDirectory = Join-Path `
    ([System.IO.Path]::GetTempPath()) `
    ("prime-press-schema-" + [guid]::NewGuid().ToString("N"))

New-Item -ItemType Directory `
    -Path $tempDirectory | Out-Null

try {
    $dumpPath = Join-Path $tempDirectory "schema.sql"

    $arguments = @(
        "-h", "127.0.0.1",
        "-p", "5432",
        "-U", "postgres",
        "-d", $Database,
        "-W",
        "--schema-only",
        "--no-comments",
        "--no-security-labels",
        "--no-tablespaces",
        "--encoding=UTF8",
        "--file=$dumpPath"
    )

    foreach ($schema in $schemas) {
        $arguments += "--schema=$schema"
    }

    & pg_dump @arguments

    if ($LASTEXITCODE -ne 0) {
        throw "Schema export failed."
    }

    $content = Get-Content $dumpPath -Raw

    if ([string]::IsNullOrWhiteSpace($content)) {
        throw "Empty schema export."
    }

    # Remove generated dump restriction keys.
    # Preserve actual SQL definitions and privileges.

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

    $tableCount = [regex]::Matches(
        $normalized,
        '(?m)^CREATE TABLE '
    ).Count

    $triggerCount = [regex]::Matches(
        $normalized,
        '(?m)^CREATE TRIGGER '
    ).Count

    if ($tableCount -ne 43) {
        throw "Unexpected business table count: $tableCount"
    }

    if ($triggerCount -ne 19) {
        throw "Unexpected trigger count: $triggerCount"
    }

    $normalizedPath = Join-Path `
        $tempDirectory "normalized.sql"

    $utf8 = New-Object System.Text.UTF8Encoding($false)

    [System.IO.File]::WriteAllText(
        $normalizedPath,
        $normalized,
        $utf8
    )

    $hash = (
        Get-FileHash $normalizedPath -Algorithm SHA256
    ).Hash

    [PSCustomObject]@{
        database = $Database
        algorithm = "SHA256"
        fingerprint = $hash
        business_tables = $tableCount
        custom_triggers = $triggerCount
        captured_at_utc = (
            [DateTime]::UtcNow.ToString("o")
        )
    }
}
finally {
    Remove-Item $tempDirectory `
        -Recurse -Force -ErrorAction SilentlyContinue
}
