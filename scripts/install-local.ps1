[CmdletBinding()]
param(
    [ValidateSet("Plan", "Apply")]
    [string]$Mode = "Plan",

    [ValidateSet(5432, 55432)]
    [int]$Port = 55432,

    [switch]$InitializeDatabase,

    [switch]$BootstrapAdmin,

    [switch]$StartApplication
)

$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent

foreach ($command in @("node", "npm.cmd", "psql", "pg_isready")) {
    if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
        throw "Required command missing: $command"
    }
}

& "$PSScriptRoot\install-database.ps1" -Mode Plan -Port $Port

if ($Mode -eq "Plan") {
    Write-Host "Dependency installation: PLANNED"
    Write-Host "Application builds: PLANNED"
    Write-Host "Database initialization: $InitializeDatabase"
    Write-Host "Administrator bootstrap: $BootstrapAdmin"
    Write-Host "Application startup: $StartApplication"
    Write-Host "Installation plan: PASS"
    return
}

$api = Join-Path $root "apps\api"
$web = Join-Path $root "apps\web-admin"

foreach ($directory in @($api, $web)) {
    if (-not (Test-Path (Join-Path $directory ".env"))) {
        throw "Configure environment file before installation: $directory"
    }
}

$apiEnv = Get-Content (Join-Path $api ".env") -Raw

if ($apiEnv -notmatch "(?m)^DB_PORT=$Port\r?$") {
    throw "API environment database port does not match installation target."
}

if ($StartApplication -and $Port -ne 5432) {
    throw "Existing startup runner supports port 5432 only."
}

if ($InitializeDatabase) {
    & "$PSScriptRoot\install-database.ps1" -Mode Apply -Port $Port
}

foreach ($directory in @($api, $web)) {
    Push-Location $directory
    try {
        npm.cmd ci

        if ($LASTEXITCODE -ne 0) {
            throw "Dependency installation failed."
        }

        npm.cmd run build

        if ($LASTEXITCODE -ne 0) {
            throw "Application build failed."
        }
    }
    finally {
        Pop-Location
    }
}

if ($BootstrapAdmin) {
    Push-Location $api
    try {
        node .\scripts\bootstrap-admin.mjs

        if ($LASTEXITCODE -ne 0) {
            throw "Administrator bootstrap failed."
        }
    }
    finally {
        Pop-Location
    }
}

if ($StartApplication) {
    & "$PSScriptRoot\start-dev.ps1"
}

Write-Host "Requested installation stages: COMPLETE"
