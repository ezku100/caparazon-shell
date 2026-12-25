"""Curvas de animación de Caparazón basadas en AmBXST.

AmBXST usa ``OutQuart`` como curva estándar (opacidad, color, tamaño, listas,
hover y cierres), ``OutBack`` para pops/escala y reserva ``OutCubic`` para el
deslizamiento de barra/dock; los bucles ambientales usan ``InOutSine`` y las
oscilaciones ``OutQuad``/``InOutQuad``. No usa ``InCubic`` ni ``OutQuint``
fuera de la pantalla de bloqueo.
"""

from __future__ import annotations

import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
EASING = re.compile(r"Easing\.([A-Za-z]+)")
DOC = REPOSITORY_ROOT / "docs" / "AGENTS-estilo-caparazon.md"


def qml_files() -> list[Path]:
    return sorted(
        path
        for path in REPOSITORY_ROOT.rglob("*.qml")
        if not any(
            part.startswith(".") or part in {"node_modules", "__pycache__"}
            for part in path.relative_to(REPOSITORY_ROOT).parts
        )
    )


def test_the_standard_curve_is_ambxst_outquart() -> None:
    refs: dict[str, int] = {}
    for path in qml_files():
        for name in EASING.findall(path.read_text(encoding="utf-8")):
            refs[name] = refs.get(name, 0) + 1

    assert refs.get("OutQuart", 0) > 0
    assert refs.get("OutBack", 0) > 0
    # AmBXST no usa estas curvas en la UI normal.
    assert refs.get("InCubic", 0) == 0
    assert refs.get("OutQuint", 0) == 0


def test_outcubic_only_survives_in_bar_and_dock_sliding() -> None:
    """Fiel a AmBXST: barras/dock se deslizan con OutCubic; el resto OutQuart."""
    for path in qml_files():
        text = path.read_text(encoding="utf-8")
        if "Easing.OutCubic" not in text:
            continue
        rel = path.relative_to(REPOSITORY_ROOT).as_posix()
        if rel == "modules/dock/Dock.qml":
            # Deslizamiento/aparición del dock (como DockContent de AmBXST).
            continue
        if rel == "modules/bar/Bar.qml":
            # Sólo Behavior on reveal, opacidad de Marea y frame x/y/opacity.
            assert text.count("Easing.OutCubic") == 5, rel
            continue
        raise AssertionError(f"{rel}: usa Easing.OutCubic fuera del deslizamiento de barra/dock")


def test_wallpaper_crossfade_uses_outquart_and_outback() -> None:
    for rel in (
        "modules/wallpaper/WallpaperLogic.js",
        "integration/kde/plasma/wallpapers/org.caparazon.shell.wallpaper/"
        "contents/ui/WallpaperCore.js",
    ):
        text = (REPOSITORY_ROOT / rel).read_text(encoding="utf-8")
        assert "OutCubic" not in text, rel
        assert "InOutCubic" not in text, rel
        assert '"OutQuart"' in text, rel
        assert '"OutBack"' in text, rel

    layer = (REPOSITORY_ROOT / "modules/wallpaper/WallpaperLayer.qml").read_text(
        encoding="utf-8"
    )
    assert "Easing.OutQuart" in layer
    assert "Easing.OutBack" in layer
    assert "Easing.OutCubic" not in layer


def test_splashes_follow_the_same_curve() -> None:
    splashes = list((REPOSITORY_ROOT / "integration" / "kde").rglob("Splash.qml"))
    assert splashes
    for path in splashes:
        text = path.read_text(encoding="utf-8")
        assert "Easing.OutCubic" not in text, path
        assert "Easing.OutQuart" in text, path


def test_style_guide_documents_the_curve_policy() -> None:
    text = DOC.read_text(encoding="utf-8")
    assert "OutQuart" in text
    assert "OutBack" in text
    assert "AmBXST" in text
