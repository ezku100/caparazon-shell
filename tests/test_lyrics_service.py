"""Contrato de ``caparazon-lyrics`` y del servicio de letras en QML."""

from __future__ import annotations

import hashlib
import os
import subprocess
from pathlib import Path

import pytest

from tests.support.backend_helpers import build_backend

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SERVICE = REPOSITORY_ROOT / "modules" / "secondmenu" / "LyricsService.qml"


@pytest.fixture(scope="module")
def lyrics(tmp_path_factory: pytest.TempPathFactory) -> Path:
    return build_backend(
        "caparazon-lyrics", tmp_path_factory.mktemp("lyrics-bin")
    )


def test_the_cache_is_reused_without_network(
    lyrics: Path, tmp_path: Path
) -> None:
    home = tmp_path / "home"
    cache = home / ".cache" / "caparazon" / "lyrics"
    cache.mkdir(parents=True)
    key = hashlib.sha1(b"Artista|T\xc3\xadtulo").hexdigest()
    content = '{"syncedLyrics":"[00:01] hola","plainLyrics":"hola"}'
    (cache / f"{key}.json").write_text(content, encoding="utf-8")

    env = dict(os.environ, HOME=str(home))
    result = subprocess.run(  # noqa: S603
        [str(lyrics), "Artista", "Título", "Álbum", "180"],
        capture_output=True,
        text=True,
        check=False,
        env=env,
        timeout=10,
    )

    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == content


def test_missing_arguments_are_silent(lyrics: Path, tmp_path: Path) -> None:
    env = dict(os.environ, HOME=str(tmp_path))
    result = subprocess.run(  # noqa: S603
        [str(lyrics)],
        capture_output=True,
        text=True,
        check=False,
        env=env,
        timeout=10,
    )
    assert result.returncode == 0
    assert result.stdout == ""


def test_the_service_invokes_the_go_binary() -> None:
    service = SERVICE.read_text(encoding="utf-8")
    assert "caparazon-lyrics" in service
    assert "python3" not in service
    assert "bash" not in service
    assert "lyrics.py" not in service
    assert 'proc.command = ["caparazon-lyrics"].concat(args)' in service
