#!/usr/bin/env bash
# One-time setup of RAMEI on macOS or Linux: Python environment, packages, model, login.
#
#   bash scripts/setup.sh                                  # model already in place, or via GitHub CLI
#   bash scripts/setup.sh --bundle ~/Downloads/ramei-model-bundle.zip
#   bash scripts/setup.sh --cpu                            # force CPU-only PyTorch
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUNDLES="$ROOT/ml/artifacts/bundles"
MANIFEST="$BUNDLES/ramei-rgcmt-1.0.0/manifest.json"
MODEL_REPO="Pawanp-23/ramei-model"
BUNDLE_ZIP=""
CPU=0
while [ $# -gt 0 ]; do
  case "$1" in
    --bundle) BUNDLE_ZIP="$2"; shift 2 ;;
    --cpu) CPU=1; shift ;;
    *) echo "Unknown option: $1"; exit 1 ;;
  esac
done
step() { printf '\n==> %s\n' "$1"; }
fail() { printf '\nSetup stopped: %s\n' "$1"; exit 1; }

step "Finding Python 3.12 or 3.11"
BASE=""
for c in python3.12 python3.11 python3 python; do
  if command -v "$c" >/dev/null && "$c" -c 'import sys; sys.exit(0 if (3,11) <= sys.version_info[:2] <= (3,12) else 1)'; then
    BASE="$c"; break
  fi
done
[ -n "$BASE" ] || fail "Python 3.11 or 3.12 is required."
command -v node >/dev/null || fail "Node.js 20+ is required."
echo "Using $(command -v "$BASE")"

step "Creating the Python environment (ml/.venv)"
[ -x "$ROOT/ml/.venv/bin/python" ] || "$BASE" -m venv "$ROOT/ml/.venv"
PY="$ROOT/ml/.venv/bin/python"
"$PY" -m pip install --upgrade pip --quiet

if ! "$PY" -c 'import torch' 2>/dev/null; then
  if [ "$CPU" = 0 ] && command -v nvidia-smi >/dev/null; then
    step "Installing PyTorch for NVIDIA GPU"
    "$PY" -m pip install torch torchaudio --index-url https://download.pytorch.org/whl/cu124
  elif [ "$(uname)" = "Darwin" ]; then
    step "Installing PyTorch (macOS)"
    "$PY" -m pip install torch torchaudio
  else
    step "Installing PyTorch for CPU"
    "$PY" -m pip install torch torchaudio --index-url https://download.pytorch.org/whl/cpu
  fi
fi

step "Installing RAMEI packages"
(cd "$ROOT/ml" && "$PY" -m pip install -e ".[audio,multimodal]" -e "../backend[inference]")

step "Installing the dashboard (frontend)"
(cd "$ROOT/frontend" && npm ci --no-audit --no-fund)

step "Installing the trained model"
if [ -n "$BUNDLE_ZIP" ]; then
  [ -f "$BUNDLE_ZIP" ] || fail "Model zip not found: $BUNDLE_ZIP"
  mkdir -p "$BUNDLES" && unzip -oq "$BUNDLE_ZIP" -d "$BUNDLES"
elif [ ! -f "$MANIFEST" ] && command -v gh >/dev/null; then
  echo "Downloading from the private GitHub release ($MODEL_REPO)..."
  if gh release download v1.0.0 -R "$MODEL_REPO" -p "ramei-rgcmt-1.0.0.zip" -D /tmp --clobber; then
    mkdir -p "$BUNDLES" && unzip -oq /tmp/ramei-rgcmt-1.0.0.zip -d "$BUNDLES"
  fi
fi
[ -f "$MANIFEST" ] || fail "No trained model found. Get ramei-model-bundle.zip from the project owner and run: bash scripts/setup.sh --bundle <path-to-zip>"
echo "Model ready: ml/artifacts/bundles/ramei-rgcmt-1.0.0"

if ! grep -qs '^admin@ramei.local ' "$ROOT/backend/.dev-credentials"; then
  step "Creating the admin login"
  (cd "$ROOT/backend" && "$PY" -m app.cli create-user --email admin@ramei.local --role admin --name "RAMEI Admin")
fi

step "Checking the computer"
"$PY" "$ROOT/scripts/doctor.py" || true

printf '\nSetup complete.\nStart RAMEI:  bash scripts/start.sh\nAdmin login:  admin@ramei.local (password in backend/.dev-credentials)\n'
