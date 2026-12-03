"""Contrato del backend KWin de ventanas de caparazon-wm."""

from __future__ import annotations

import importlib.util
import json
import os
import sys
from pathlib import Path
from typing import TYPE_CHECKING

import pytest

if TYPE_CHECKING:
    from types import ModuleType

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
CLI = REPOSITORY_ROOT / "integration" / "bin" / "caparazon-wm.py"


def _load_cli() -> ModuleType:
    spec = importlib.util.spec_from_file_location("caparazon_wm_windows", CLI)
    assert spec is not None
    assert spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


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


def test_windows_state_kwin_accepts_bridge_string_ids(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    """El bridge KWin publica IDs como strings, no como objetos."""
    monkeypatch.setenv("HOME", str(tmp_path))
    _write_cache(tmp_path, ["kitty", "limusic-app"])
    cli = _load_cli()

    assert cli.windows_state_kwin() == {
        "appId": "kitty",
        "title": "Terminal",
        "appIds": ["kitty", "limusic-app"],
    }


def test_windows_state_kwin_keeps_bridge_dict_support(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    """El formato dict histórico debe seguir funcionando."""
    monkeypatch.setenv("HOME", str(tmp_path))
    _write_cache(tmp_path, [{"class": "kitty"}, {"appId": "dolphin"}])
    cli = _load_cli()

    assert cli.windows_state_kwin()["appIds"] == ["kitty", "dolphin"]


def test_windows_state_kwin_ignores_cache_from_previous_boot(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    """Tras reiniciar, el caché viejo no debe pintar apps fantasma en el dock."""
    if not _boot_id():
        pytest.skip("sin /proc/sys/kernel/random/boot_id")
    monkeypatch.setenv("HOME", str(tmp_path))
    _write_cache(tmp_path, ["kitty"], boot_id="arranque-anterior")
    cli = _load_cli()

    assert cli.windows_state_kwin() == {
        "appId": "",
        "title": "",
        "appIds": [],
    }


def test_windows_state_kwin_accepts_legacy_cache_from_this_boot(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    """Un demonio anterior (sin bootId) sigue sirviendo si escribió ahora."""
    monkeypatch.setenv("HOME", str(tmp_path))
    _write_cache(tmp_path, ["kitty"], boot_id="")
    cli = _load_cli()

    assert cli.windows_state_kwin()["appIds"] == ["kitty"]


def test_windows_state_kwin_ignores_legacy_cache_from_previous_boot(
    tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    """Sin bootId, la fecha del archivo delata un caché de antes de arrancar."""
    monkeypatch.setenv("HOME", str(tmp_path))
    cache = _write_cache(tmp_path, ["kitty"], boot_id="")
    cli = _load_cli()
    started = cli.boot_time()
    if started <= 0:
        pytest.skip("sin btime en /proc/stat")
    old = started - 120
    os.utime(cache, (old, old))

    assert cli.windows_state_kwin() == {
        "appId": "",
        "title": "",
        "appIds": [],
    }


def test_windows_cache_signature_changes_with_contents(tmp_path: Path) -> None:
    """El watcher debe detectar cambios de contenido del caché."""
    cli = _load_cli()
    cache = _write_cache(tmp_path, ["kitty"])
    first = cli.windows_cache_signature(cache)

    _write_cache(tmp_path, ["kitty", "dolphin"])
    assert cli.windows_cache_signature(cache) != first


def test_watch_windows_kwin_uses_cache_not_kwin_journal() -> None:
    source = CLI.read_text(encoding="utf-8")
    start = source.index("def watch_windows() -> int:")
    end = source.index("\ndef ", start + 1)
    body = source[start:end]

    assert "journalctl" not in body
    assert "windows_cache_signature" in body
