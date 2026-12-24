"""Compila y localiza los binarios Go del backend para las pruebas."""

from __future__ import annotations

import atexit
import os
import shutil
import subprocess
import tempfile
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[2]
_BUILD_DIR: Path | None = None
_BINARIES: dict[str, Path] = {}


def _cleanup_build_dir() -> None:
    if _BUILD_DIR is not None:
        shutil.rmtree(_BUILD_DIR, ignore_errors=True)


atexit.register(_cleanup_build_dir)


def _go_executable() -> str:
    override = os.environ.get("GO", "").strip()
    if override:
        return override
    candidate = Path("/tmp/opencode/go/bin/go")
    if candidate.is_file() and os.access(candidate, os.X_OK):
        return str(candidate)
    found = shutil.which("go")
    if found:
        return found
    raise RuntimeError("falta Go para compilar el backend")


def backend_binary(name: str) -> Path:
    """Compila ``backend/cmd/<name>`` una vez por proceso y devuelve su ruta."""
    cached = _BINARIES.get(name)
    if cached is not None and cached.is_file():
        return cached
    global _BUILD_DIR
    if _BUILD_DIR is None:
        _BUILD_DIR = Path(tempfile.mkdtemp(prefix="caparazon-backend-"))
    output = _BUILD_DIR / name
    result = subprocess.run(
        [
            _go_executable(),
            "build",
            "-trimpath",
            "-o",
            str(output),
            f"./cmd/{name}",
        ],
        cwd=str(REPOSITORY_ROOT / "backend"),
        capture_output=True,
        text=True,
        timeout=180,
        check=False,
    )
    if result.returncode != 0:
        raise RuntimeError(
            f"no se pudo compilar {name}: {result.stderr or result.stdout}"
        )
    _BINARIES[name] = output
    return output
