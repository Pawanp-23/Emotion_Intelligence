# RAMEI in GitHub Codespaces

The first start takes about 10 minutes (Python packages and the trained model install themselves).

1. When setup finishes, RAMEI starts on its own. Open the **Ports** tab and click the globe next to **5173 (RAMEI app)**.
2. Sign in as `admin@ramei.local`. Get the password with:

   ```bash
   cat backend/.dev-credentials
   ```

3. The first analysis downloads the public AI models (about 2 GB, one time), so run one test before a demo.

To show it to someone on another device, right-click port 5173 → **Port visibility → Public** and share that link. Set it back to Private afterwards.

If it stopped, restart it with `bash .devcontainer/start.sh`. Logs are in `/tmp/ramei/`.
