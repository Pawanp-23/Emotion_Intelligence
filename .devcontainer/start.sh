#!/usr/bin/env bash
# Starts the API (port 8000) and the web app (port 5173) in the background.
cd "$(dirname "$0")/.."
mkdir -p /tmp/ramei

if ! curl -sf http://127.0.0.1:8000/api/v1/health >/dev/null; then
  (cd backend && setsid nohup python -m uvicorn app.main:app --host 127.0.0.1 --port 8000 > /tmp/ramei/api.log 2>&1 &)
fi
if ! curl -sf http://127.0.0.1:5173 >/dev/null; then
  (cd frontend && setsid nohup npm run dev -- --host 0.0.0.0 > /tmp/ramei/web.log 2>&1 &)
fi

echo "RAMEI is starting. Open the Ports tab and click the globe next to port 5173."
echo "Admin login: admin@ramei.local, password: run  cat backend/.dev-credentials"
echo "Logs: /tmp/ramei/api.log and /tmp/ramei/web.log"
