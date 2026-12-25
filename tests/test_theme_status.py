"""Pruebas del comando de sólo lectura ``caparazon-wm theme status``."""

from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path

from tests.support.backend import backend_binary

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
CLI = backend_binary("caparazon-wm")


def _state_file(home: Path) -> Path:
    return home / ".cache" / "accent-theme" / "niri-state.json"


def _run_status(env_extra: dict[str, str]) -> subprocess.CompletedProcess[str]:
    env = os.environ.copy()
    env.pop("XDG_CACHE_HOME", None)
    env.update(env_extra)
    return subprocess.run(
        [str(CLI), "theme", "status"],
        capture_output=True,
        text=True,
        env=env,
        timeout=30,
        check=False,
    )


def test_theme_status_reports_a_missing_state(tmp_path: Path) -> None:
    result = _run_status({"HOME": str(tmp_path)})

    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)
    assert payload["status"] == "missing"
    assert payload["source"] is None


def test_theme_status_returns_the_published_state(tmp_path: Path) -> None:
    target = _state_file(tmp_path)
    target.parent.mkdir(parents=True)
    _ = target.write_text(
        json.dumps(
            {
                "source": "waywallen",
                "reference": "66423",
                "wallpaperId": "66423",
                "sourceColor": "#ec1413",
                "generatedAt": "2026-11-24T10:00:00Z",
                "status": "ok",
            }
        ),
        encoding="utf-8",
    )

    result = _run_status({"HOME": str(tmp_path)})

    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)
    assert payload["source"] == "waywallen"
    assert payload["wallpaperId"] == "66423"
    assert payload["sourceColor"] == "#ec1413"
    assert payload["status"] == "ok"


def test_theme_status_respects_xdg_cache_home(tmp_path: Path) -> None:
    target = tmp_path / "cache" / "accent-theme" / "niri-state.json"
    target.parent.mkdir(parents=True)
    _ = target.write_text('{"source": "kde", "status": "ok"}', encoding="utf-8")

    result = _run_status(
        {"HOME": str(tmp_path / "home"), "XDG_CACHE_HOME": str(tmp_path / "cache")}
    )

    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout)["source"] == "kde"


def test_theme_status_survives_an_invalid_file(tmp_path: Path) -> None:
    target = _state_file(tmp_path)
    target.parent.mkdir(parents=True)
    _ = target.write_text("no-json", encoding="utf-8")

    result = _run_status({"HOME": str(tmp_path)})

    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout)["status"] == "invalid"
