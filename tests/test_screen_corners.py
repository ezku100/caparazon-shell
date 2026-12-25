"""Esquinas redondeadas de pantalla (estilo Ambxst) en Caparazón Shell.

Comprueba la capa overlay sin entrada, el color por token, el tamaño derivado
del radio del perfil, su visibilidad permanente (también en pantalla completa)
y su interruptor persistente en Apariencia → Forma.
"""

from __future__ import annotations

import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SCREEN = REPOSITORY_ROOT / "modules" / "corners" / "ScreenCorners.qml"
CORNER = REPOSITORY_ROOT / "modules" / "corners" / "ScreenCorner.qml"
SHELL = REPOSITORY_ROOT / "shell.qml"
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"
THEME_STYLE = REPOSITORY_ROOT / "theme" / "ThemeStyle.qml"
FORMA = REPOSITORY_ROOT / "modules" / "secondmenu" / "FormaPanel.qml"
HEX_COLOR = re.compile(r"#[0-9a-fA-F]{3,8}\b")


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_screen_corners_are_overlay_windows_without_input() -> None:
    contents_text = contents(SCREEN)

    assert "PanelWindow {" in contents_text
    assert "WlrLayershell.layer: WlrLayer.Overlay" in contents_text
    assert "WlrLayershell.keyboardFocus: WlrKeyboardFocus.None" in contents_text
    assert "exclusionMode: ExclusionMode.Ignore" in contents_text
    assert "focusable: false" in contents_text
    assert "mask: Region {" in contents_text
    assert "width: 0" in contents_text
    assert "height: 0" in contents_text
    assert "required property var modelData" in contents_text


def test_screen_corners_follow_roundness_toggle_and_fullscreen() -> None:
    contents_text = contents(SCREEN)
    corner = contents(CORNER)

    assert "property int cornerSize: Theme.roundness > 0 && !Theme.cutCorners" in contents_text
    assert "Theme.roundness + 4" in contents_text
    assert "ThemeStyle.screenCorners" in contents_text
    assert "ThemeStyle.loaded" in contents_text
    # Siempre presentes: no se ocultan con ventanas a pantalla completa.
    assert "fullscreenWindow" not in contents_text
    assert "hasFullscreenWindow" not in contents_text
    assert "visible: ThemeStyle.screenCorners && ThemeStyle.loaded" in contents_text
    assert "root.cornerSize > 0" in contents_text

    # Cuatro cuñas inversas, una por esquina.
    for side in ("topLeft", "topRight", "bottomLeft", "bottomRight"):
        assert f'corner: "{side}"' in contents_text
    assert "property color color: Theme.screenCornerColor" in corner
    assert "ctx.arc(" in corner
    assert "ctx.closePath()" in corner
    assert "ctx.fillStyle = root.color" in corner
    assert "Hex" not in corner
    assert not HEX_COLOR.search(corner)
    assert not HEX_COLOR.search(contents_text)


def test_screen_corner_color_comes_from_theme() -> None:
    theme = contents(THEME)

    assert "readonly property color screenCornerColor: theme.shadowColor" in theme


def test_screen_corners_are_persisted_and_editable_in_forma() -> None:
    style = contents(THEME_STYLE)
    forma = contents(FORMA)

    assert "property bool screenCorners: true" in style
    assert "function setScreenCorners(value)" in style
    assert "onScreenCornersChanged: if (!root.syncing) root.save()" in style
    assert 'property bool screenCorners: true' in style
    assert '\\"screenCorners\\":' in style
    assert "root.screenCorners = adapter.screenCorners !== false" in style
    assert "root.screenCorners = wanted" in style

    assert 'label: "Esquinas de pantalla"' in forma
    assert "value: ThemeStyle.screenCorners" in forma
    assert "ThemeStyle.setScreenCorners(!ThemeStyle.screenCorners)" in forma
    assert "available: Theme.roundness > 0 && !Theme.cutCorners" in forma


def test_shell_mounts_one_screen_corner_layer_per_monitor() -> None:
    shell = contents(SHELL)

    assert 'import "modules/corners"' in shell
    assert "delegate: ScreenCorners {" in shell
    assert "screen: modelData" in shell
    assert "windows: activeWindowService.windows" in shell
