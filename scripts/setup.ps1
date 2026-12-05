<#
.SYNOPSIS
  One-time setup of RAMEI on a Windows computer: Python environment, packages, model, login.

.EXAMPLE
  powershell -ExecutionPolicy Bypass -File scripts\setup.ps1 -BundleZip C:\Downloads\ramei-model-bundle.zip

.PARAMETER BundleZip
  Path to the trained model zip (made with scripts/package_bundle.py). Without it, the script
  uses a bundle already in ml\artifacts\bundles, or downloads it from the private GitHub
  release with the GitHub CLI if you have access.

.PARAMETER Cpu
  Install CPU-only PyTorch even if an NVIDIA GPU is present (smaller download, ~2 GB less).
#>
param(
    [string]$BundleZip = "",
    [switch]$Cpu
)
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent $PSScriptRoot
$Venv = Join-Path $Root "ml\.venv"
$Py = Join-Path $Venv "Scripts\python.exe"
$Bundles = Join-Path $Root "ml\artifacts\bundles"
$Manifest = Join-Path $Bundles "ramei-rgcmt-1.0.0\manifest.json"
$ModelRepo = "Pawanp-23/ramei-model"

function Write-Step($msg) { Write-Host "`n==> $msg" -ForegroundColor Cyan }
function Stop-Setup($msg) { Write-Host "`nSetup stopped: $msg" -ForegroundColor Red; exit 1 }

# 1. Python 3.11 or 3.12 (torch has no wheels for newer versions yet)
Write-Step "Finding Python 3.12 or 3.11"
$Base = $null
foreach ($v in @("3.12", "3.11")) {
    if (Get-Command py -ErrorAction SilentlyContinue) {
        $exe = & py "-$v" -c "import sys; print(sys.executable)" 2>$null
        if ($LASTEXITCODE -eq 0 -and $exe) { $Base = $exe.Trim(); break }
    }
}
if (-not $Base) {
    $exe = & python -c "import sys; print(sys.executable if (3,11) <= sys.version_info[:2] <= (3,12) else '')" 2>$null
    if ($exe) { $Base = $exe.Trim() }
}
if (-not $Base) { Stop-Setup "Python 3.11 or 3.12 (64-bit) is required. Install it from python.org and run this again." }
Write-Host "Using $Base"

if (-not (Get-Command node -ErrorAction SilentlyContinue)) { Stop-Setup "Node.js 20+ is required. Install it from nodejs.org and run this again." }

# 2. Virtual environment shared by ml and backend
Write-Step "Creating the Python environment (ml\.venv)"
if (-not (Test-Path $Py)) { & $Base -m venv $Venv }
& $Py -m pip install --upgrade pip --quiet

# 3. PyTorch: CUDA build when an NVIDIA GPU is present, else CPU build
$HasGpu = [bool](Get-Command nvidia-smi -ErrorAction SilentlyContinue) -and -not $Cpu
$TorchOk = & $Py -c "import torch; print(1)" 2>$null
if (-not $TorchOk) {
    if ($HasGpu) {
        Write-Step "Installing PyTorch for NVIDIA GPU (about 2.5 GB download)"
        & $Py -m pip install torch torchaudio --index-url https://download.pytorch.org/whl/cu124
    } else {
        Write-Step "Installing PyTorch for CPU"
        & $Py -m pip install torch torchaudio --index-url https://download.pytorch.org/whl/cpu
    }
    if ($LASTEXITCODE -ne 0) { Stop-Setup "PyTorch install failed. Check the internet connection and run this again (it resumes)." }
}

Write-Step "Installing RAMEI packages"
Push-Location (Join-Path $Root "ml")
& $Py -m pip install -e ".[audio,multimodal]" -e "../backend[inference]"
$code = $LASTEXITCODE
Pop-Location
if ($code -ne 0) { Stop-Setup "Package install failed. Run this again; finished steps are skipped." }

# 4. Dashboard
Write-Step "Installing the dashboard (frontend)"
Push-Location (Join-Path $Root "frontend")
& npm ci --no-audit --no-fund
$code = $LASTEXITCODE
Pop-Location
if ($code -ne 0) { Stop-Setup "npm install failed." }

# 5. Trained model bundle
Write-Step "Installing the trained model"
if ($BundleZip) {
    if (-not (Test-Path $BundleZip)) { Stop-Setup "Model zip not found: $BundleZip" }
    New-Item -ItemType Directory -Force $Bundles | Out-Null
    Expand-Archive -Path $BundleZip -DestinationPath $Bundles -Force
} elseif (-not (Test-Path $Manifest)) {
    if (Get-Command gh -ErrorAction SilentlyContinue) {
        Write-Host "Downloading from the private GitHub release ($ModelRepo)..."
        $tmp = Join-Path $env:TEMP "ramei-model"
        New-Item -ItemType Directory -Force $tmp | Out-Null
        & gh release download v1.0.0 -R $ModelRepo -p "ramei-rgcmt-1.0.0.zip" -D $tmp --clobber
        if ($LASTEXITCODE -eq 0) {
            New-Item -ItemType Directory -Force $Bundles | Out-Null
            Expand-Archive -Path (Join-Path $tmp "ramei-rgcmt-1.0.0.zip") -DestinationPath $Bundles -Force
        }
    }
}
if (-not (Test-Path $Manifest)) {
    Stop-Setup "No trained model found. Get ramei-model-bundle.zip from the project owner and run:`n  powershell -ExecutionPolicy Bypass -File scripts\setup.ps1 -BundleZip <path-to-zip>"
}
Write-Host "Model ready: ml\artifacts\bundles\ramei-rgcmt-1.0.0"

# 6. Admin login (password is generated and saved to backend\.dev-credentials, git-ignored)
$Creds = Join-Path $Root "backend\.dev-credentials"
if (-not ((Test-Path $Creds) -and (Select-String -Path $Creds -Pattern "^admin@ramei.local " -Quiet))) {
    Write-Step "Creating the admin login"
    Push-Location (Join-Path $Root "backend")
    & $Py -m app.cli create-user --email admin@ramei.local --role admin --name "RAMEI Admin"
    Pop-Location
}

Write-Step "Checking the computer"
& $Py (Join-Path $Root "scripts\doctor.py")

Write-Host "`nSetup complete." -ForegroundColor Green
Write-Host "Start RAMEI:   powershell -ExecutionPolicy Bypass -File scripts\start.ps1"
Write-Host "Admin login:   admin@ramei.local  (password in backend\.dev-credentials)"
