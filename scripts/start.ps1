<#
.SYNOPSIS
  Start RAMEI on Windows: the API (port 8000) and the dashboard (port 5173), then open the browser.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\start.ps1
  powershell -ExecutionPolicy Bypass -File scripts\start.ps1 -Preload   # load the AI models now, so the first analysis is fast

.NOTES
  Each server runs in its own window; close those windows to stop RAMEI.
#>
param([switch]$Preload)
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$Py = Join-Path $Root "ml\.venv\Scripts\python.exe"
if (-not (Test-Path $Py)) { Write-Host "Run scripts\setup.ps1 first." -ForegroundColor Red; exit 1 }

# Free-memory check: the models need about 4 GB while loading
$free = (Get-CimInstance Win32_OperatingSystem).FreePhysicalMemory / 1MB
if ($free -lt 4) {
    Write-Host ("Only {0:N1} GB of memory is free; RAMEI needs about 4 GB while the models load." -f $free) -ForegroundColor Yellow
    Write-Host "Close background apps (chat, music, meeting recorders, extra browser tabs) before analysing." -ForegroundColor Yellow
}

function Test-Url($url) {
    try { Invoke-WebRequest $url -UseBasicParsing -TimeoutSec 3 | Out-Null; return $true } catch { return $false }
}

if (-not (Test-Url "http://127.0.0.1:8000/api/v1/health")) {
    $env:LOAD_MODELS_ON_STARTUP = if ($Preload) { "true" } else { "false" }
    Start-Process powershell -WorkingDirectory (Join-Path $Root "backend") -ArgumentList @(
        "-NoExit", "-Command", "`$host.UI.RawUI.WindowTitle='RAMEI API'; & '$Py' -m uvicorn app.main:app --port 8000"
    )
}
if (-not (Test-Url "http://localhost:5173")) {
    Start-Process powershell -WorkingDirectory (Join-Path $Root "frontend") -ArgumentList @(
        "-NoExit", "-Command", "`$host.UI.RawUI.WindowTitle='RAMEI dashboard'; npm run dev"
    )
}

Write-Host "Starting RAMEI..."
for ($i = 0; $i -lt 60; $i++) {
    if ((Test-Url "http://127.0.0.1:8000/api/v1/health") -and (Test-Url "http://localhost:5173")) { break }
    Start-Sleep 2
}
if (-not (Test-Url "http://127.0.0.1:8000/api/v1/health")) {
    Write-Host "The API did not start. Check the 'RAMEI API' window for the error." -ForegroundColor Red; exit 1
}

$h = (Invoke-WebRequest "http://127.0.0.1:8000/api/v1/health" -UseBasicParsing).Content | ConvertFrom-Json
if (-not $h.model_bundle_found) { Write-Host "Model bundle not found. Run scripts\setup.ps1 -BundleZip <zip>." -ForegroundColor Red }

Write-Host "`nRAMEI is running at http://localhost:5173" -ForegroundColor Green
Write-Host "Login: admin@ramei.local (password in backend\.dev-credentials)"
if (-not $Preload) { Write-Host "The AI models load on the first analysis (about 1-2 minutes once; downloads ~2 GB the very first time)." }
Start-Process "http://localhost:5173"
