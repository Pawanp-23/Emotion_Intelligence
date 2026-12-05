"""Check that this computer is ready to run RAMEI, and say what to fix if it is not.

    python scripts/doctor.py

Checks Python, Node, free memory, free disk, the GPU, the model bundle, the Python packages
and whether the API is up. It changes nothing. Exit code 0 means ready, 1 means something
must be fixed first.
"""

from __future__ import annotations

import json
import shutil
import subprocess
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUNDLE = ROOT / "ml" / "artifacts" / "bundles" / "ramei-rgcmt-1.0.0" / "manifest.json"
NEED_RAM_GB = 4.0  # encoders (~2 GB) + API + one analysis
NEED_DISK_GB = 8.0  # packages (~2-6 GB, CPU vs GPU torch) + public models (~2.2 GB)

problems: list[str] = []


def report(ok: bool | None, label: str, detail: str, fix: str = "") -> None:
    mark = {True: "OK  ", False: "FIX ", None: "NOTE"}[ok]
    print(f"[{mark}] {label:<16} {detail}")
    if ok is False:
        problems.append(f"{label}: {fix or detail}")


def free_ram_gb() -> float | None:
    try:
        if sys.platform == "win32":
            import ctypes

            class MemStatus(ctypes.Structure):
                _fields_ = [
                    ("dwLength", ctypes.c_ulong),
                    ("dwMemoryLoad", ctypes.c_ulong),
                    ("ullTotalPhys", ctypes.c_ulonglong),
                    ("ullAvailPhys", ctypes.c_ulonglong),
                    ("ullTotalPageFile", ctypes.c_ulonglong),
                    ("ullAvailPageFile", ctypes.c_ulonglong),
                    ("ullTotalVirtual", ctypes.c_ulonglong),
                    ("ullAvailVirtual", ctypes.c_ulonglong),
                    ("ullAvailExtendedVirtual", ctypes.c_ulonglong),
                ]

            m = MemStatus()
            m.dwLength = ctypes.sizeof(MemStatus)
            ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(m))
            return m.ullAvailPhys / 1024**3
        if sys.platform == "darwin":
            out = subprocess.run(["vm_stat"], capture_output=True, text=True).stdout
            page = 4096
            free = sum(
                int(line.split()[-1].rstrip("."))
                for line in out.splitlines()
                if line.startswith(("Pages free", "Pages inactive", "Pages speculative"))
            )
            return free * page / 1024**3
        for line in Path("/proc/meminfo").read_text().splitlines():
            if line.startswith("MemAvailable:"):
                return int(line.split()[1]) / 1024**2
    except Exception:
        return None
    return None


def main() -> int:
    print("RAMEI readiness check\n")

    v = sys.version_info
    report(
        (3, 11) <= (v.major, v.minor) <= (3, 12),
        "Python",
        f"{v.major}.{v.minor}.{v.micro} ({sys.executable})",
        "install Python 3.11 or 3.12 (64-bit); torch has no wheels for newer versions yet",
    )

    node = shutil.which("node")
    if node:
        ver = subprocess.run([node, "--version"], capture_output=True, text=True).stdout.strip()
        report(int(ver.lstrip("v").split(".")[0]) >= 20, "Node.js", ver, "install Node.js 20 or newer")
    else:
        report(False, "Node.js", "not found", "install Node.js 20 or newer from nodejs.org")

    ram = free_ram_gb()
    if ram is None:
        report(None, "Free memory", "could not read")
    else:
        report(
            ram >= NEED_RAM_GB,
            "Free memory",
            f"{ram:.1f} GB free (needs about {NEED_RAM_GB:.0f} GB)",
            "close background apps (chat, music, meeting recorders, extra browser tabs); "
            "the models crash while loading when memory runs out",
        )

    disk = shutil.disk_usage(ROOT).free / 1024**3
    report(disk >= NEED_DISK_GB, "Free disk", f"{disk:.0f} GB free on this drive", f"free up {NEED_DISK_GB:.0f} GB")

    if shutil.which("nvidia-smi"):
        gpu = subprocess.run(
            ["nvidia-smi", "--query-gpu=name,memory.total", "--format=csv,noheader"],
            capture_output=True,
            text=True,
        ).stdout.strip()
        report(None, "GPU", f"{gpu} (about 3x faster than CPU)")
    else:
        report(None, "GPU", "no NVIDIA GPU, analysis runs on CPU (slower, still works)")

    report(
        BUNDLE.is_file(),
        "Model bundle",
        str(BUNDLE.parent.relative_to(ROOT)) if BUNDLE.is_file() else "missing",
        "run the setup script with the model zip, or extract it into ml/artifacts/bundles/",
    )
    if BUNDLE.is_file():
        m = json.loads(BUNDLE.read_text())
        report(None, "Model", f"{m.get('name')} - labels: {', '.join(m.get('labels', []))}")

    try:
        import torch

        dev = "CUDA " + torch.cuda.get_device_name(0) if torch.cuda.is_available() else "CPU"
        report(True, "PyTorch", f"{torch.__version__} on {dev}")
    except Exception as exc:  # noqa: BLE001
        report(False, "PyTorch", f"cannot import ({type(exc).__name__})", "run the setup script")

    try:
        # The API runs from backend/, so check its dependencies rather than the app package.
        import fastapi  # noqa: F401
        import ramei_ml  # noqa: F401
        import transformers  # noqa: F401
        import uvicorn  # noqa: F401

        report(True, "RAMEI packages", "ml, API and model libraries installed")
    except Exception:
        report(False, "RAMEI packages", "not installed in this Python", "run the setup script")

    try:
        with urllib.request.urlopen("http://127.0.0.1:8000/api/v1/health", timeout=3) as r:
            h = json.loads(r.read())
        report(None, "API", f"running, model loaded: {h.get('model_loaded')}")
    except Exception:
        report(None, "API", "not running (start it with the start script)")

    print()
    if problems:
        print("Fix these first:")
        for p in problems:
            print(f"  - {p}")
        return 1
    print("Ready. Start RAMEI with scripts/start.ps1 (Windows) or scripts/start.sh (macOS/Linux).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
