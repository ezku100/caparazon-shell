"""Cableado de los iconos lineales en el lanzador y el menú secundario.

Los menús usan la familia propia de Caparazón Shell para su cromo (categorías,
modos, buscador, vista, recientes y acciones). Las entradas de aplicaciones y
archivos siguen usando el icono de la app; aquí se comprueba que el cromo
prefiere ``LineIcon`` y conserva el respaldo temático ``IconImage`` con
``IconResolver`` cuando falta el SVG.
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
RAIL_BUTTON = REPOSITORY_ROOT / "modules" / "appmenu" / "RailButton.qml"
PILL_BUTTON = REPOSITORY_ROOT / "modules" / "appmenu" / "PillButton.qml"
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"
CONFIG_ICON = REPOSITORY_ROOT / "modules" / "secondmenu" / "ConfigIcon.qml"
LINE_ICONS_JS = REPOSITORY_ROOT / "modules" / "icons" / "LineIcons.js"


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def block(source: str, pattern: str) -> str:
    match = re.search(pattern, source, re.DOTALL)
    assert match is not None, pattern
    return match.group(1)


@pytest.mark.parametrize(
    "icon",
    [
        "apps",
        "code",
        "palette",
        "globe",
        "multimedia",
        "office",
        "games",
        "system",
        "utilities",
        "other",
    ],
)
def test_app_menu_categories_use_canonical_line_icons(icon: str) -> None:
    source = contents(APP_MENU)
    categories = block(
        source,
        r"readonly property var categories:\s*\[(.*?)\n    \]",
    )

    assert f'icon: "{icon}"' in categories
    assert "applications-" not in categories


def test_app_menu_mode_tabs_use_line_icons() -> None:
    source = contents(APP_MENU)
    tabs = block(
        source,
        r"readonly property var modeTabs:\s*\[(.*?)\n    \]",
    )

    for icon in ("apps", "emoji", "clipboard"):
        assert f'icon: "{icon}"' in tabs
    assert "applications-all" not in tabs
    assert "preferences-desktop-emoticons" not in tabs
    assert "xclipboard" not in tabs


def test_app_menu_chrome_prefers_line_icons_with_theme_fallbacks() -> None:
    source = contents(APP_MENU)

    assert "LineIcon {" in source
    assert 'name: "search"' in source
    assert 'name: root.appsView === "grid" ? "list" : "grid"' in source
    assert 'name: "recent"' in source
    assert 'name: "apps"' in source
    assert "visible: !searchLineIcon.available" in source
    assert "visible: !viewToggleLineIcon.available" in source
    assert "visible: !recentLineIcon.available" in source
    assert "visible: !appsHeaderLineIcon.available" in source
    assert "IconResolver.firstOf(" in source
    assert "IconResolver.source(" in source
    assert "QtQuick.Controls" not in source


def test_app_menu_rail_and_actions_keep_their_components() -> None:
    source = contents(APP_MENU)

    assert "delegate: RailButton {" in source
    assert "icon: modelData.icon" in source
    assert "PillButton {" in source
    assert 'label: "Abrir"' in source
    assert 'label: "Ubicación"' in source
    assert "component TileMenuRow" in source


def test_second_menu_categories_use_canonical_line_icons() -> None:
    source = contents(SECOND_MENU)
    base = block(source, r"baseCategories:\s*\[(.*?)\]")

    for key, icon in (
        ("rapidas", "sliders"),
        ("barra-dock", "layout"),
        ("calendario", "calendar"),
        ("musica", "music"),
        ("diseno", "palette"),
        ("sistema", "monitor"),
        ("escritorio", "window"),
    ):
        assert f'key: "{key}", icon: "{icon}"' in base

    assert 'label: "Escritorio KDE"' in base
    assert 'key: "niri-configs"' in source
    assert "CompositorService.niri" in source
    assert 'icon: "layout"' in base  # barra-dock
    assert "delegate: RailButton {" in source
    assert "fallbackIcon: modelData.theme" in source
    assert 'glyph: "猫"' in source
    assert 'key: "configs"' in base


def test_rail_button_prefers_line_icon_and_keeps_glyph_and_layers() -> None:
    source = contents(RAIL_BUTTON)

    assert "LineIcon {" in source
    assert "name: root.icon" in source
    assert "size: 18" in source
    assert "visible: root.glyph === \"\"" in source
    assert "visible: !lineIcon.available" in source
    assert "IconResolver.source(" in source
    assert "Theme.iconTintMuted" in source
    assert "Theme.iconTintHover" in source
    assert "Theme.text" not in source
    assert "Theme.textDim" not in source
    assert "text: root.glyph" in source
    assert "font.family: Theme.fontJP" in source
    assert "opacity: root.selected ? 1 : 0" in source
    assert "opacity: !root.selected && hover.hovered ? 1 : 0" in source
    assert "QtQuick.Controls" not in source


def test_pill_button_prefers_line_icon_with_theme_fallback() -> None:
    source = contents(PILL_BUTTON)

    assert "LineIcon {" in source
    assert "name: root.icon" in source
    assert "visible: root.icon !== \"\"" in source
    assert "visible: !lineIcon.available" in source
    assert "IconResolver.source(" in source
    assert "Theme.m3OnPrimary" in source
    assert "Theme.iconTintMuted" in source
    assert "QtQuick.Controls" not in source


def test_config_icon_wraps_line_icon_without_canvas() -> None:
    source = contents(CONFIG_ICON)

    assert "Canvas" not in source
    assert "QtQuick.Controls" not in source
    assert 'import "../icons"' in source
    assert 'import "../icons/LineIcons.js" as LineIcons' in source
    assert "LineIcon {" in source
    assert "LineIcons.lineName(root.kind)" in source
    assert 'return resolved.length > 0 ? resolved : "layout";' in source
    assert "property string kind" in source
    assert "property color color" in source
    assert "implicitWidth: 18" in source
    assert "implicitHeight: 18" in source
    assert "name: root.iconName" in source
    assert "color: root.color" in source


def test_menu_line_icon_names_are_in_the_catalogue() -> None:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")

    names = [
        "apps",
        "code",
        "palette",
        "globe",
        "multimedia",
        "office",
        "games",
        "system",
        "utilities",
        "other",
        "emoji",
        "clipboard",
        "grid",
        "list",
        "play",
        "star",
        "folder",
        "eye",
        "eye-off",
        "recent",
        "search",
        "sliders",
        "layout",
        "calendar",
        "music",
        "monitor",
        "scale",
        "vinyl",
        "cassette",
        "sync",
        "keyboard",
        "window",
        "behavior",
    ]
    aliases = [
        "media-playback-start",
        "starred",
        "non-starred",
        "folder-open",
        "view-visible",
        "view-hidden",
        "document-open-recent",
        "preferences-desktop-emoticons",
        "xclipboard",
        "view-grid",
        "view-list",
    ]
    script = f"""
"use strict";
const fs = require("node:fs");
const vm = require("node:vm");
const ctx = vm.createContext({{}});
vm.runInContext(fs.readFileSync({json.dumps(str(LINE_ICONS_JS))}, "utf8"), ctx);
const names = {json.dumps(names)};
const aliases = {json.dumps(aliases)};
console.log(JSON.stringify({{
    names: names.map((name) => [name, ctx.lineName(name)]),
    aliases: aliases.map((name) => [name, ctx.lineName(name)])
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
    for name, resolved in payload["names"]:
        assert resolved == name, (name, resolved)
    for alias, resolved in payload["aliases"]:
        assert resolved != "", (alias, resolved)
