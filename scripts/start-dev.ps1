$ErrorActionPreference = "Stop"

$root = Split-Path $PSScriptRoot -Parent

Set-Location $root

Write-Host "`n====================================="
Write-Host "       PRIME & PRESS STARTUP"
Write-Host "====================================="

Write-Host "`n--- REQUIRED FILES ---"

$requiredFiles = @(
    "apps\api\.env",
    "apps\api\package.json",
    "apps\api\node_modules",
    "apps\web-admin\.env",
    "apps\web-admin\package.json",
    "apps\web-admin\node_modules"
)

foreach ($file in $requiredFiles) {
    if (-not (Test-Path (Join-Path $root $file))) {
        throw "Missing required file: $file"
    }

    Write-Host "${file}: PASS"
}

Write-Host "`n--- DATABASE SERVICES ---"

foreach ($name in @(
    "postgresql-x64-19",
    "Memurai"
)) {
    $service = Get-Service -Name $name

    if ($service.Status -ne "Running") {
        throw "Required service is not running: $name"
    }

    Write-Host "${name}: Running"
}

Write-Host "`n--- POSTGRESQL CHECK ---"

pg_isready -h 127.0.0.1 -p 5432

if ($LASTEXITCODE -ne 0) {
    throw "PostgreSQL is unavailable."
}

Write-Host "`n--- REDIS CHECK ---"

$redis = & "C:\Program Files\Memurai\memurai-cli.exe" ping

if ($LASTEXITCODE -ne 0 -or $redis -ne "PONG") {
    throw "Redis is unavailable."
}

Write-Host "Redis: PONG"

Write-Host "`n--- PORT AVAILABILITY ---"

foreach ($port in @(4000, 5174)) {
    $listener = Get-NetTCPConnection `
        -LocalPort $port `
        -State Listen `
        -ErrorAction SilentlyContinue

    if ($listener) {
        throw "Port $port is occupied. Review the existing process."
    }

    Write-Host "Port ${port}: Available"
}

Write-Host "`n--- AVAILABLE MEMORY ---"

$os = Get-CimInstance Win32_OperatingSystem

$freeRam = [math]::Round(
    $os.FreePhysicalMemory / 1MB,
    2
)

Write-Host "Free RAM: $freeRam GB"

if ($freeRam -lt 1.5) {
    throw "Insufficient available RAM. Close unnecessary applications."
}

Write-Host "`n--- BACKEND BUILD ---"

Set-Location "$root\apps\api"

npm run build

if ($LASTEXITCODE -ne 0) {
    throw "Backend build failed."
}

Set-Location $root

$backendCommand = @"
`$Host.UI.RawUI.WindowTitle = 'PowerShell 4 - Prime & Press Backend'
Set-Location '$root\apps\api'
npm start
"@

$frontendCommand = @"
`$Host.UI.RawUI.WindowTitle = 'PowerShell 5 - Prime & Press Frontend'
Set-Location '$root\apps\web-admin'
npm run dev
"@

Write-Host "`n--- STARTING BACKEND ---"

$backendProcess = Start-Process `
    -FilePath "powershell.exe" `
    -ArgumentList @(
        "-NoExit",
        "-Command",
        $backendCommand
    ) `
    -PassThru

$backendReady = $false

for ($i = 0; $i -lt 20; $i++) {
    Start-Sleep -Seconds 1

    try {
        $ready = Invoke-RestMethod `
            -Uri "http://127.0.0.1:4000/api/v1/ready" `
            -TimeoutSec 2

        if (
            $ready.success -eq $true -and
            $ready.data.status -eq "ready" -and
            $ready.data.dependencies.postgresql -eq "up" -and
            $ready.data.dependencies.redis -eq "up"
        ) {
            $backendReady = $true
            break
        }
    } catch {
        # Retry during startup.
    }
}

if (-not $backendReady) {
    throw "Backend readiness failed. Inspect PowerShell 4 and stop its server before retrying."
}

Write-Host "Backend readiness: PASS" -ForegroundColor Green

Write-Host "`n--- STARTING FRONTEND ---"

$frontendProcess = Start-Process `
    -FilePath "powershell.exe" `
    -ArgumentList @(
        "-NoExit",
        "-Command",
        $frontendCommand
    ) `
    -PassThru

$frontendReady = $false

for ($i = 0; $i -lt 20; $i++) {
    Start-Sleep -Seconds 1

    try {
        $response = Invoke-WebRequest `
            -Uri "http://localhost:5174/login" `
            -UseBasicParsing `
            -TimeoutSec 2

        if ($response.StatusCode -eq 200) {
            $frontendReady = $true
            break
        }
    } catch {
        # Retry during startup.
    }
}

if (-not $frontendReady) {
    throw "Frontend startup failed. Inspect PowerShell 5 and stop both project servers before retrying."
}

Write-Host "Frontend HTTP check: PASS" -ForegroundColor Green

Write-Host "`n====================================="
Write-Host "       PRIME & PRESS RUNNING"
Write-Host "====================================="

Write-Host "Backend: http://127.0.0.1:4000"
Write-Host "Frontend: http://localhost:5174/login"

Write-Host "Backend terminal PID: $($backendProcess.Id)"
Write-Host "Frontend terminal PID: $($frontendProcess.Id)"

Write-Host "`nUnified startup: PASS" -ForegroundColor Green
