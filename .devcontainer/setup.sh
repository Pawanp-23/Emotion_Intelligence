#!/usr/bin/env bash
# One-time setup when the codespace is created: Python deps (CPU torch), frontend deps,
# the trained model bundle from the private ramei-model repo, and an admin login.
set -euo pipefail
cd "$(dirname "$0")/.."

python -m pip install --upgrade pip
pip install torch torchaudio --index-url https://download.pytorch.org/whl/cpu
pip install -e "ml[audio,multimodal]" -e "backend[inference]"

(cd frontend && npm ci)

BUNDLES=ml/artifacts/bundles
if [ ! -f "$BUNDLES/ramei-rgcmt-1.0.0/manifest.json" ]; then
  mkdir -p "$BUNDLES"
  gh release download v1.0.0 -R Pawanp-23/ramei-model -p "ramei-rgcmt-1.0.0.zip" -D /tmp --clobber
  unzip -oq /tmp/ramei-rgcmt-1.0.0.zip -d "$BUNDLES"
fi

(cd backend && python -m app.cli create-user --email admin@ramei.local --role admin --name "RAMEI Admin")
echo "Setup done."
