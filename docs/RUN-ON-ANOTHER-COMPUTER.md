# Run RAMEI on another computer

Use this to run RAMEI on a friend's laptop or a lab PC **without retraining** (training takes
about 6 hours and needs the datasets). You need two things:

1. **The code** — this GitHub repository.
2. **The trained model** — a 9 MB zip. Model weights are not stored on GitHub, so it is shared
   separately.

The large public AI models (WavLM, ViT, DeBERTa, Whisper, face detector — about 2 GB) download
automatically the first time a recording is analysed.

## Requirements

| | Minimum | Recommended |
|---|---|---|
| OS | Windows 10/11, macOS or Linux | — |
| Memory | 8 GB RAM | 16 GB RAM |
| Disk | 15 GB free | 20 GB free |
| Internet | Needed for the first analysis (~2 GB of models) | — |
| GPU | Not needed (CPU works) | NVIDIA GPU — about 3× faster |

On CPU, a 17-second video is analysed in about 14 s; on an RTX 3050 GPU, about 4 s.

## Step 0 — on the computer that has the trained model

```bash
python scripts/package_bundle.py
```

This writes `ramei-model-bundle.zip` (about 9 MB). Send it by USB, Drive or email.

## Step 1 — on the new computer: get the code and the model

```bash
git clone https://github.com/Pawanp-23/Emotion_Intelligence.git
cd Emotion_Intelligence
```

Extract `ramei-model-bundle.zip` into `ml/artifacts/bundles/`. This file must exist afterwards:

```
ml/artifacts/bundles/ramei-rgcmt-1.0.0/manifest.json
```

Then use the **Quick start** below, or choose **Option A** (Docker) or **Option B** (manual).

## Quick start — two commands

After Step 1 (code and model zip), the setup script does everything else: it finds Python 3.11/3.12,
installs the right PyTorch (NVIDIA GPU or CPU), installs the packages and the dashboard, unpacks the
model, creates the admin login and checks the computer.

**Windows (PowerShell):**

```powershell
powershell -ExecutionPolicy Bypass -File scripts\setup.ps1 -BundleZip C:\path\to\ramei-model-bundle.zip
powershell -ExecutionPolicy Bypass -File scripts\start.ps1
```

**macOS / Linux:**

```bash
bash scripts/setup.sh --bundle ~/Downloads/ramei-model-bundle.zip
bash scripts/start.sh
```

The browser opens at **http://localhost:5173**. Sign in as `admin@ramei.local`; the generated password
is in `backend/.dev-credentials`. Setup is safe to run again: finished steps are skipped.

- No zip but you have access to the private model repository? Leave out the zip path: the script
  downloads the model with the GitHub CLI (`gh auth login` first).
- Add `-Preload` (Windows) or `--preload` (macOS/Linux) to the start command to load the AI models
  before the demo, so the first analysis is fast.
- Check a computer at any time: `ml/.venv/Scripts/python scripts/doctor.py` (Windows) or
  `ml/.venv/bin/python scripts/doctor.py` (macOS/Linux). It lists what to fix and changes nothing.

The manual steps below do the same thing by hand.


## Option A — Docker (simplest)

Install [Docker Desktop](https://www.docker.com/products/docker-desktop/), open it and wait for
"Engine running". Then, in the `Emotion_Intelligence` folder:

```bash
cp .env.example .env            # Windows Command Prompt: copy .env.example .env
```

Open `.env` and set `JWT_SECRET` to any random text of **32 or more characters**. Then:

```bash
docker compose up -d --build    # first build takes 15–20 minutes
docker compose exec api python -m app.cli create-user --email admin@ramei.local --role admin --password "ChooseAPassword1"
```

Open **http://localhost:8080** and sign in. Runs on CPU.

Stop with `docker compose down` (your data is kept); start again with `docker compose up -d`.

## Option B — without Docker

Needs **Python 3.11 or 3.12** and **Node.js 20+**.

```bash
cd ml
python -m venv .venv
.venv\Scripts\activate          # macOS/Linux: source .venv/bin/activate

# NVIDIA GPU:
pip install torch torchaudio --index-url https://download.pytorch.org/whl/cu124
# No NVIDIA GPU (or macOS): use this instead
# pip install torch torchaudio --index-url https://download.pytorch.org/whl/cpu

pip install -e ".[audio,multimodal]" -e "../backend[inference]"

cd ../backend
python -m app.cli create-user --email admin@ramei.local --role admin --password "ChooseAPassword1"
uvicorn app.main:app --port 8000          # keep this terminal open
```

In a second terminal:

```bash
cd Emotion_Intelligence/frontend
npm install
npm run dev
```

Open **http://localhost:5173** and sign in.

## Option C — GitHub Codespaces (no installation, runs in the cloud)

Use this when the laptop is short on memory or nothing can be installed. The repository includes a
Codespaces setup (`.devcontainer/`) on a 4-core, 16 GB cloud machine.

1. Open https://codespaces.new/Pawanp-23/Emotion_Intelligence?quickstart=1 and create the codespace.
   Allow access to the private model repository when GitHub asks.
2. Wait for the first setup (about 10 minutes). RAMEI then starts by itself.
3. In the codespace terminal, `cat backend/.dev-credentials` shows the admin password.
4. In the **Ports** tab, open port **5173**. To show it on another device, set the port's
   visibility to Public for the demo and back to Private afterwards.

Codespaces runs on CPU (about 15 s per short clip) and uses the account's Codespaces hours, so stop
the codespace after the demo.

## Check that it works

Open http://localhost:8080/api/v1/health (Docker) or http://127.0.0.1:8000/api/v1/health
(Option B). You should see `"model_bundle_found": true`.

## Troubleshooting

| Problem | Fix |
|---|---|
| `"model_bundle_found": false` / "Model bundle not found" | The zip was extracted one folder too deep or too shallow — check the `manifest.json` path above. |
| The first analysis takes several minutes | One-time download of the public models. Keep the internet on; later runs are fast. |
| Docker: "Set JWT_SECRET to a random value of 32+ characters" | Edit `JWT_SECRET` in `.env`, then `docker compose up -d` again. |
| Live mode: camera or microphone not working | Allow camera and microphone for `localhost` in the browser. |
| `pip` cannot find `torch` | Use Python 3.11 or 3.12 (64-bit) and the install line above. |
| "Could not start video source" in Live mode | The camera is switched off or held by another app. Test it in the Windows Camera app: if that is black too, press the laptop's camera key (often F10 on HP), open the privacy shutter, or disable and re-enable the camera in Device Manager. Only one app can use the camera at a time. |
| The API window closes, or "memory allocation failed" / "DLL initialization routine failed" | The computer ran out of memory while loading the models (needs about 4 GB free). Close background apps (chat, meeting recorders, music, extra browser tabs) and start again. `scripts/doctor.py` shows free memory. |
| Setup says Python not found although Python is installed | Python 3.13 and newer are not supported by PyTorch yet. Install Python 3.12 alongside it; the setup script picks it up. |
| Camera works but the analysis is slow on a laptop | Expected on CPU (about 14 s per short clip). An NVIDIA GPU is about 3× faster; start with `-Preload` before a demo. |
| Port already in use | Close the other program, or change `WEB_PORT` in `.env` (Docker). |

## Disk and memory at a glance

| What | Disk | Needed to run? |
|---|---|---|
| Python packages (`ml/.venv`) | about 6 GB with GPU PyTorch, about 2 GB with CPU | Yes |
| Public AI models (downloaded on first analysis to the Hugging Face cache) | about 2.2 GB | Yes |
| Trained model bundle (`ml/artifacts/bundles`) | 9 MB | Yes |
| Dashboard packages (`frontend/node_modules`) | about 130 MB | Yes |
| Datasets (`ml/data`) | about 5 GB | No — training only |

While running, RAMEI needs about **4 GB of free memory**: the voice (WavLM), text (DeBERTa), face (ViT)
and speech-to-text (Whisper) models plus the API.

The new computer starts with an empty database — sessions and logins are not copied over.
