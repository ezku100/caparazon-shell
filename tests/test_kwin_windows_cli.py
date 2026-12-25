"""Contrato del backend KWin de ventanas de caparazon-wm (binario Go)."""

from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path

import pytest

from tests.support.backend import backend_binary

CLI = backend_binary("caparazon-wm")


def _boot_id() -> str:
    try:
        return Path("/proc/sys/kernel/random/boot_id").read_text(
            encoding="utf-8"
        ).strip()
    except OSError:
        return ""


def _write_cache(
    home: Path, windows: object, *, boot_id: str | None = None
) -> Path:
    cache = home / ".cache" / "ezku-desktops.json"
    cache.parent.mkdir(parents=True, exist_ok=True)
    cache.write_text(
        json.dumps(
            {
                "bootId": _boot_id() if boot_id is None else boot_id,
                "active": {"class": "kitty", "caption": "Terminal"},
                "windows": windows,
            }
        ),
        encoding="utf-8",
    )
    return cache


def _windows(home: Path) -> dict[str, object]:
    env = os.environ.copy()
    env["HOME"] = str(home)
    result = subprocess.run(
        [str(CLI), "windows"],
        capture_output=True,
        text=True,
        env=env,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def test_windows_accepts_bridge_string_ids(tmp_path: Path) -> None:
    """El bridge KWin publica IDs como strings, no como objetos."""
    _write_cache(tmp_path, ["kitty", "limusic-app"])

    assert _windows(tmp_path) == {
        "appId": "kitty",
        "title": "Terminal",
        "appIds": ["kitty", "limusic-app"],
    }


def test_windows_keeps_bridge_dict_support(tmp_path: Path) -> None:
    """El formato dict histórico debe seguir funcionando."""
    _write_cache(tmp_path, [{"class": "kitty"}, {"appId": "dolphin"}])

    assert _windows(tmp_path)["appIds"] == ["kitty", "dolphin"]


def test_windows_ignores_cache_from_previous_boot(tmp_path: Path) -> None:
    """Tras reiniciar, el caché viejo no debe pintar apps fantasma en el dock."""
    if not _boot_id():
        pytest.skip("sin /proc/sys/kernel/random/boot_id")
    _write_cache(tmp_path, ["kitty"], boot_id="arranque-anterior")

    assert _windows(tmp_path) == {"appId": "", "title": "", "appIds": []}


def test_windows_accepts_legacy_cache_from_this_boot(tmp_path: Path) -> None:
    """Un demonio anterior (sin bootId) sigue sirviendo si escribió ahora."""
    _write_cache(tmp_path, ["kitty"], boot_id="")

    assert _windows(tmp_path)["appIds"] == ["kitty"]


def test_windows_ignores_legacy_cache_from_previous_boot(tmp_path: Path) -> None:
    """Sin bootId, la fecha del archivo delata un caché de antes de arrancar."""
    cache = _write_cache(tmp_path, ["kitty"], boot_id="")
    started = 0.0
    try:
        for line in Path("/proc/stat").read_text(encoding="utf-8").splitlines():
            if line.startswith("btime "):
                started = float(line.split()[1])
                break
    except OSError:
        started = 0.0
    if started <= 0:
        pytest.skip("sin btime en /proc/stat")
    old = started - 120
    os.utime(cache, (old, old))

    assert _windows(tmp_path) == {"appId": "", "title": "", "appIds": []}


def test_watch_windows_emits_when_cache_changes(tmp_path: Path) -> None:
    """El watcher detecta cambios de contenido del caché y emite JSON."""
    cache = _write_cache(tmp_path, ["kitty"])
    env = os.environ.copy()
    env["HOME"] = str(tmp_path)
    proc = subprocess.Popen(
        [str(CLI), "watch-windows"],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
        env=env,
    )
    try:
        assert proc.stdout is not None
        first = json.loads(proc.stdout.readline())
        assert first["appIds"] == ["kitty"]
        _write_cache(tmp_path, ["kitty", "dolphin"])
        second = json.loads(proc.stdout.readline())
        assert second["appIds"] == ["kitty", "dolphin"]
    finally:
        proc.terminate()
        proc.wait(timeout=5)
        if proc.stdout is not None:
            proc.stdout.close()
        cache.unlink(missing_ok=True)
