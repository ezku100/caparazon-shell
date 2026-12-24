"""Galería de fondos dentro del lanzador y clic derecho en el botón lanzador.

La pestaña Fondos del menú central muestra una galería en rejilla con
desplazamiento vertical de las miniaturas de ``WallpaperSettings.wallpapers``:
nombre, tipo (Imagen/GIF/Vídeo) y marca de fondo activo. Pulsar una tarjeta
llama a ``setCurrent()`` y enciende el motor si hacía falta. El clic derecho en
el botón lanzador de la barra (horizontal, vertical y componente reutilizable)
abre el menú en ese modo.

Estos tests son de contrato estático: la shell no se levanta en pytest.
"""

from __future__ import annotations

import json
import re
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
APP_MENU = REPOSITORY_ROOT / "modules" / "appmenu" / "AppMenu.qml"
GALLERY = REPOSITORY_ROOT / "modules" / "appmenu" / "WallpaperGallery.qml"
LAUNCHER_BUTTON = REPOSITORY_ROOT / "modules" / "bar" / "LauncherButton.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
SHELL = REPOSITORY_ROOT / "shell.qml"
LINE_ICONS_JS = REPOSITORY_ROOT / "modules" / "icons" / "LineIcons.js"
HEX_COLOR = re.compile(r"#[0-9a-fA-F]{3,8}\b")


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def strip_comments(source: str) -> str:
    without_block = re.sub(r"/\*.*?\*/", "", source, flags=re.DOTALL)
    return re.sub(r"//.*", "", without_block)


def block(source: str, pattern: str) -> str:
    match = re.search(pattern, source, re.DOTALL)
    assert match is not None, pattern
    return match.group(1)


# ── Pestaña Fondos en AppMenu ────────────────────────────────────────────


def test_the_app_menu_has_a_wallpapers_mode_tab() -> None:
    source = contents(APP_MENU)
    tabs = block(
        source,
        r"readonly property var modeTabs:\s*\[(.*?)\n    \]",
    )

    assert 'key: "wallpapers"' in tabs
    assert 'icon: "wallpaper"' in tabs
    assert 'label: "Fondos"' in tabs
    for icon in ("apps", "emoji", "clipboard"):
        assert f'icon: "{icon}"' in tabs


def test_the_app_menu_mounts_the_wallpaper_gallery_in_the_body() -> None:
    source = contents(APP_MENU)

    assert "WallpaperGallery {" in source
    assert "id: wallpaperGallery" in source
    assert 'visible: root.mode === "wallpapers"' in source
    assert 'query: root.mode === "wallpapers" ? searchInput.text : ""' in source
    assert '"Buscar fondos…"' in source


def test_the_app_menu_refreshes_the_scan_on_open_and_mode_enter() -> None:
    source = contents(APP_MENU)
    mode_handler = source.split("onModeChanged:", 1)[1].split(
        "onCategoryChanged:", 1
    )[0]
    opened_handler = source.split("onOpenedChanged:", 1)[1].split(
        "Component.onCompleted:", 1
    )[0]
    completed = source.split("Component.onCompleted:", 1)[1]

    assert "function refreshWallpapers()" in source
    assert "WallpaperSettings.refresh()" in source
    assert 'if (!WallpaperSettings.scanning)' in source
    select_mode = source.split("function selectMode(nextMode)", 1)[1].split(
        "function close()", 1
    )[0]
    assert 'if (nextMode === "wallpapers")' in select_mode
    assert "root.refreshWallpapers();" in select_mode
    assert 'root.mode === "wallpapers"' in mode_handler
    assert "root.refreshWallpapers()" in mode_handler
    assert 'root.mode === "wallpapers"' in opened_handler
    assert "root.refreshWallpapers()" in opened_handler
    assert 'root.mode === "wallpapers"' in completed
    assert "root.refreshWallpapers()" in completed


def test_the_app_menu_navigates_wallpapers_with_keyboard_and_enter() -> None:
    source = contents(APP_MENU)
    keys = source.split("Keys.onDownPressed:", 1)[1].split(
        "Keys.onReturnPressed:", 1
    )[0]
    activate = source.split("function activateSelection()", 1)[1].split(
        "function selectMode", 1
    )[0]

    assert "function moveWallpaperSelection(direction)" in source
    assert "wallpaperGallery.moveSelection(direction);" in source
    assert keys.count('root.mode === "wallpapers"') == 4
    assert keys.count("root.moveWallpaperSelection(") == 4
    # Arriba/abajo mueven por filas y la galería se desplaza en vertical.
    for direction in ("up", "down"):
        assert f'root.moveWallpaperSelection("{direction}")' in keys
    assert 'root.mode === "wallpapers"' in activate
    assert "wallpaperGallery.activateCurrent()" in activate


# ── Componente de la galería ─────────────────────────────────────────────


def test_the_gallery_reads_wallpaper_settings_and_scans_in_hot() -> None:
    source = contents(GALLERY)

    assert 'import "../../theme"' in source
    assert 'import "../../components"' in source
    assert 'import "../icons"' in source
    assert 'import "../wallpaper/WallpaperLogic.js" as WallpaperLogic' in source
    assert "WallpaperSettings.wallpapers" in source
    assert "WallpaperSettings.folders" in source
    assert "WallpaperSettings.current" in source
    assert "WallpaperSettings.scanning" in source
    assert "WallpaperSettings.scanError" in source
    assert "WallpaperSettings.refresh()" in source
    assert "WallpaperSettings.extractError" in source
    assert "WallpaperSettings.setCurrent(" in source
    assert "WallpaperSettings.setEnabled(true)" in source


def test_the_gallery_shows_thumbnail_name_type_and_active_badge() -> None:
    source = contents(GALLERY)

    assert "Image {" in source
    assert "WallpaperLogic.fileUrl(" in source
    assert "WallpaperLogic.normalizeKind(" in source
    assert "WallpaperLogic.kindLabel(" in source
    assert "root.itemName(" in source
    assert '"Activo"' in source
    assert "WallpaperSettings.current" in source
    assert "preview" in source
    assert "sourceSize.width" in source
    assert "sourceSize.height" in source
    # El delegado del Repeater dentro del Grid debe declarar su índice como
    # propiedad requerida: sin esto `index` no existe en onClicked y la
    # tarjeta no aplica el fondo.
    delegate = block(
        source,
        r"delegate: Rectangle \{.*?id: wallpaperCard(.*?)\n                    \}",
    )
    assert "required property var modelData" in delegate
    assert "required property int index" in delegate


def test_the_gallery_has_empty_loading_error_and_retry_states() -> None:
    source = contents(GALLERY)

    assert "emptyMessage" in source
    assert "Buscando fondos" in source
    assert "No se pudieron leer los fondos" in source
    assert "no hay carpetas de fondos" in source.lower()
    assert "No hay fondos en las carpetas" in source
    assert "Ningún fondo coincide con la búsqueda" in source
    assert "No hay fondos de este tipo" in source
    assert '"Recargar"' in source
    assert '"Reintentar"' in source
    assert "WallpaperSettings.refresh()" in source


def test_the_gallery_is_a_single_vertical_scrolling_grid() -> None:
    source = contents(GALLERY)

    assert source.count("Flickable {") == 1
    assert "Flickable.VerticalFlick" in source
    assert "HorizontalFlick" not in source
    assert "boundsBehavior: Flickable.StopAtBounds" in source
    assert "clip: true" in source
    assert "contentWidth: width" in source
    assert "contentHeight: Math.max(galleryFlick.height," in source
    assert "galleryGrid.implicitHeight + 4" in source
    assert "Grid {" in source
    assert "columns: Math.max(1, root.gridColumns)" in source
    assert "WheelHandler {" in source
    assert "onWheel:" in source
    assert "event.pixelDelta" in source
    assert "galleryFlick.contentY" in source
    assert "function moveSelection(direction)" in source
    assert "function syncSelectionToView()" in source
    assert "function activateCurrent()" in source
    # Sin carrusel horizontal ni listas/rejillas con scroll anidado.
    assert "galleryRow" not in source
    assert "carouselArea" not in source
    assert "contentX" not in source
    for forbidden in ("ListView {", "GridView {", "ScrollView {", "QtQuick.Controls"):
        assert forbidden not in source


def test_the_gallery_follows_the_material_three_philosophy() -> None:
    source = contents(GALLERY)
    code = strip_comments(source)

    assert "StyledSurface {" in source
    assert "LineIcon {" in source
    assert "IconImage {" in source
    assert "visible: !" in source
    assert "Theme.chip" in source
    assert "Theme.chipHover" in source
    assert "Theme.surfaceItemColor(\"primary\")" in source
    assert "Theme.iconTintMuted" in source
    assert "Behavior on opacity" in source
    assert HEX_COLOR.findall(code) == []
    assert "Qt.rgba(" not in code
    for forbidden in ("ListView", "GridView", "ScrollView", "QtQuick.Controls"):
        assert forbidden not in source


# ── Clic derecho del lanzador ────────────────────────────────────────────


def test_the_launcher_accepts_right_click_and_emits_wallpaper_request() -> None:
    source = contents(LAUNCHER_BUTTON)

    assert "signal activated()" in source
    assert "signal wallpaperRequested()" in source
    assert "acceptedButtons: Qt.LeftButton | Qt.RightButton" in source
    assert "mouse.button === Qt.RightButton" in source
    assert "root.wallpaperRequested()" in source
    assert "root.activated()" in source


def test_the_bar_wires_right_click_in_every_launcher_button() -> None:
    source = contents(BAR)

    assert "function openAppMenu(mode)" in source
    assert 'appMenuState.open(bar.screen, mode || undefined)' in source
    assert 'onWallpaperRequested: bar.openAppMenu("wallpapers")' in source
    assert source.count('onWallpaperRequested: bar.openAppMenu("wallpapers")') == 3
    assert source.count("LauncherButton {") == 3
    # El clic izquierdo sigue abriendo Apps por defecto.
    assert source.count("onActivated: bar.openAppMenu()") == 3


def test_the_bar_switches_mode_if_the_menu_is_already_open() -> None:
    source = contents(BAR)
    opener = source.split("function openAppMenu(mode)", 1)[1].split(
        "function openSecondMenu", 1
    )[0]

    assert 'const wanted = mode ? String(mode) : "apps";' in opener
    assert "if (appMenuState.opened)" in opener
    assert "appMenuState.mode = wanted;" in opener
    assert "appMenuState.close();" in opener


def test_the_shell_menu_open_accepts_an_optional_mode() -> None:
    source = contents(SHELL)
    state = source.split("property QtObject appMenuState:", 1)[1].split(
        "property QtObject secondMenuState:", 1
    )[0]

    assert "function open(screen, wantedMode)" in state
    assert 'const wanted = wantedMode ? String(wantedMode) : "apps";' in state
    assert '"wallpapers"' in state
    assert "mode = valid.indexOf(wanted) !== -1 ? wanted : \"apps\";" in state
    assert "category = \"all\";" in state
    assert "opened = true;" in state


def test_the_wallpaper_line_icon_is_in_the_catalogue() -> None:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")

    script = f"""
"use strict";
const fs = require("node:fs");
const vm = require("node:vm");
const ctx = vm.createContext({{}});
vm.runInContext(fs.readFileSync({json.dumps(str(LINE_ICONS_JS))}, "utf8"), ctx);
console.log(JSON.stringify({{ name: ctx.lineName("wallpaper") }}));
"""
    result = subprocess.run(  # noqa: S603
        [node, "-e", script],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout)["name"] == "wallpaper"
