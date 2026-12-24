"""Las rutas de wallpaper se convierten en URLs file:// seguras.

Image, AnimatedImage y MediaPlayer reciben URLs; una ruta con espacios, # o
acentos debe ir codificada por segmentos para que no se corte ni falle.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
LOGIC = REPOSITORY_ROOT / "modules" / "wallpaper" / "WallpaperLogic.js"
LAYER = REPOSITORY_ROOT / "modules" / "wallpaper" / "WallpaperLayer.qml"
PANEL = REPOSITORY_ROOT / "modules" / "wallpaper" / "WallpaperPanel.qml"


def test_file_url_encodes_segments_and_keeps_file_urls() -> None:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    script = f"""
const L = require({json.dumps(str(LOGIC))});
console.log(JSON.stringify({{
    plain: L.fileUrl("/home/deck/Wallpapers/fondo.jpg"),
    spaces: L.fileUrl("/home/deck/Mis Fondos/mi fondo #1.png"),
    accents: L.fileUrl("/home/deck/Películas/niño.webm"),
    already: L.fileUrl("file:///tmp/a.png"),
    empty: L.fileUrl(""),
    nullValue: L.fileUrl(null)
}}));
"""
    result = subprocess.run(  # noqa: S603
        [node, "-e", script],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)
    assert payload["plain"] == "file:///home/deck/Wallpapers/fondo.jpg"
    assert payload["spaces"] == (
        "file:///home/deck/Mis%20Fondos/mi%20fondo%20%231.png"
    )
    assert payload["accents"] == (
        "file:///home/deck/Pel%C3%ADculas/ni%C3%B1o.webm"
    )
    assert payload["already"] == "file:///tmp/a.png"
    assert payload["empty"] == ""
    assert payload["nullValue"] == ""


def test_wallpaper_qml_uses_file_urls_for_media_sources() -> None:
    layer = LAYER.read_text(encoding="utf-8")
    panel = PANEL.read_text(encoding="utf-8")

    assert layer.count("WallpaperLogic.fileUrl(") >= 4
    assert "WallpaperLogic.fileUrl(wallpaperCard.previewSource)" in panel
