#!/usr/bin/env bash
# Start RAMEI on macOS or Linux: the API (port 8000) and the dashboard (port 5173).
#
#   bash scripts/start.sh             # models load on the first analysis
#   bash scripts/start.sh --preload   # load the models now, so the first analysis is fast
#
# Press Ctrl+C to stop both servers.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PY="$ROOT/ml/.venv/bin/python"
[ -x "$PY" ] || { echo "Run scripts/setup.sh first."; exit 1; }
PRELOAD=false
[ "${1:-}" = "--preload" ] && PRELOAD=true

up() { curl -sf -o /dev/null "$1"; }
PIDS=()
trap 'kill "${PIDS[@]}" 2>/dev/null || true' EXIT INT TERM

if ! up http://127.0.0.1:8000/api/v1/health; then
  (cd "$ROOT/backend" && LOAD_MODELS_ON_STARTUP=$PRELOAD "$PY" -m uvicorn app.main:app --port 8000) &
  PIDS+=($!)
fi
if ! up http://localhost:5173; then
  (cd "$ROOT/frontend" && npm run dev) &
  PIDS+=($!)
fi

echo "Starting RAMEI..."
for _ in $(seq 1 60); do
  up http://127.0.0.1:8000/api/v1/health && up http://localhost:5173 && break
  sleep 2
done
up http://127.0.0.1:8000/api/v1/health || { echo "The API did not start; see the output above."; exit 1; }

printf '\nRAMEI is running at http://localhost:5173\nLogin: admin@ramei.local (password in backend/.dev-credentials)\n'
$PRELOAD || echo "The AI models load on the first analysis (about 1-2 minutes once)."
(command -v open >/dev/null && open http://localhost:5173) || (command -v xdg-open >/dev/null && xdg-open http://localhost:5173) || true
wait
