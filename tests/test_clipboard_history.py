"""Contrato de ``caparazon-clipboard``: historial atómico del portapapeles."""

from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path

import pytest

from tests.support.backend_helpers import build_backend

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SERVICE = (
    REPOSITORY_ROOT / "modules" / "appmenu" / "ClipboardHistoryService.qml"
)


@pytest.fixture(scope="module")
def clipboard(tmp_path_factory: pytest.TempPathFactory) -> Path:
    return build_backend(
        "caparazon-clipboard", tmp_path_factory.mktemp("clipboard-bin")
    )


def _env(home: Path, xdg_cache: bool = True) -> dict[str, str]:
    env = dict(os.environ)
    env["HOME"] = str(home)
    if xdg_cache:
        env["XDG_CACHE_HOME"] = str(home / "xdg-cache")
    else:
        env.pop("XDG_CACHE_HOME", None)
    return env


def _run(clipboard: Path, payload: bytes, env: dict[str, str]) -> None:
    result = subprocess.run(  # noqa: S603
        [str(clipboard)],
        input=payload,
        capture_output=True,
        check=False,
        env=env,
        timeout=10,
    )
    assert result.returncode == 0, result.stderr


def _history(path: Path) -> list[dict[str, object]]:
    return json.loads(path.read_text(encoding="utf-8"))["items"]


def test_the_watcher_records_and_dedupes_text(
    clipboard: Path, tmp_path: Path
) -> None:
    env = _env(tmp_path)
    target = tmp_path / "xdg-cache" / "caparazon" / "clipboard-history.json"

    _run(clipboard, b"uno", env)
    _run(clipboard, b"dos", env)
    _run(clipboard, b"uno", env)
    items = _history(target)

    assert [item["text"] for item in items] == ["uno", "dos"]
    assert isinstance(items[0]["ts"], (int, float))
    assert not list(target.parent.glob(".clipboard-*.json"))


def test_the_watcher_ignores_binaries_nul_and_blank(
    clipboard: Path, tmp_path: Path
) -> None:
    env = _env(tmp_path)
    target = tmp_path / "xdg-cache" / "caparazon" / "clipboard-history.json"

    _run(clipboard, b"hola", env)
    _run(clipboard, b"\xff\xfe", env)
    _run(clipboard, b"hola\x00mundo", env)
    _run(clipboard, b"   \n", env)
    _run(clipboard, b"", env)

    assert [item["text"] for item in _history(target)] == ["hola"]


def test_the_watcher_limits_items_and_characters(
    clipboard: Path, tmp_path: Path
) -> None:
    env = _env(tmp_path)
    target = tmp_path / "xdg-cache" / "caparazon" / "clipboard-history.json"
    target.parent.mkdir(parents=True, exist_ok=True)
    existing = [
        {"text": f"viejo {index}", "ts": index} for index in range(40)
    ]
    target.write_text(
        json.dumps({"items": existing}), encoding="utf-8"
    )

    _run(clipboard, b"nuevo", env)
    items = _history(target)
    assert len(items) == 40
    assert items[0]["text"] == "nuevo"
    assert items[-1]["text"] == "viejo 38"

    _run(clipboard, b"x" * 100_010, env)
    items = _history(target)
    assert len(items[0]["text"]) == 100_000


def test_the_watcher_falls_back_to_home_cache(
    clipboard: Path, tmp_path: Path
) -> None:
    env = _env(tmp_path, xdg_cache=False)
    _run(clipboard, b"hola", env)
    target = tmp_path / ".cache" / "caparazon" / "clipboard-history.json"

    assert [item["text"] for item in _history(target)] == ["hola"]
    assert not list(target.parent.glob(".clipboard-*.json"))


def test_the_service_invokes_the_go_watcher() -> None:
    service = SERVICE.read_text(encoding="utf-8")
    assert "caparazon-clipboard" in service
    assert "python3" not in service
    assert "clipboard-watch.py" not in service
