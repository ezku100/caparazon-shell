"""Barra y dock configurables: catálogo, editor, auto-fit e iconos simbólicos."""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
BAR_CONFIG = REPOSITORY_ROOT / "modules" / "bar" / "BarConfig.js"
BAR_LAYOUT = REPOSITORY_ROOT / "theme" / "BarLayout.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "BarDockPanel.qml"
MODULE_LIST = REPOSITORY_ROOT / "modules" / "secondmenu" / "BarModuleList.qml"
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"
QMLDIR = REPOSITORY_ROOT / "theme" / "qmldir"
ICON_RESOLVER = REPOSITORY_ROOT / "modules" / "icons" / "IconResolver.qml"


def _node_script(script: str) -> dict[str, object]:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    result = subprocess.run(  # noqa: S603
        [node, "-e", script],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def test_bar_config_normalizes_moves_hides_and_restores() -> None:
    payload = _node_script(
        f"""
const C = require({json.dumps(str(BAR_CONFIG))});
const defaults = C.defaults();
let layout = C.move(defaults, "right", "power", -1);
layout = C.remove(layout, "left", "activeWindow");
layout = C.add(layout, "left", "activeWindow");
layout = C.remove(layout, "right", "battery");
const placed = C.place(defaults, "resources", "left", 1);
const normalized = C.normalize({{
    schemaVersion: 2,
    left: ["activeWindow", "launcher", "launcher", "nope"],
    center: ["clock"],
    right: []
}});
const legacy = C.normalize({{
    left: ["launcher"],
    center: ["clock"],
    right: ["resources", "tray"],
    status: ["network", "volume"]
}});
console.log(JSON.stringify({{
    defaults: defaults,
    moved: layout.right.slice(-2),
    restored: layout.left,
    hidden: C.hidden(layout),
    placedLeft: placed.left,
    normalizedLeft: normalized.left,
    normalizedCenter: normalized.center,
    normalizedRight: normalized.right,
    legacyRight: legacy.right,
    arrayLike: C.normalize({{schemaVersion: 2,
        left: {{length: 2, 0: "workspaces", 1: "launcher"}}}}).left,
    serialized: JSON.parse(C.serialize(defaults)),
    reset: C.reset(),
    labels: [C.moduleLabel("network"), C.laneLabel("right")],
    reorderable: [C.isReorderable("right"), C.isReorderable("center")]
}}));
"""
    )
    assert payload["defaults"]["right"][-1] == "power"  # type: ignore[index]
    assert "status" not in payload["defaults"]  # type: ignore[operator]
    assert payload["moved"] == ["power", "quickSettings"]  # type: ignore[index]
    assert payload["restored"] == ["launcher", "workspaces", "activeWindow"]
    assert payload["hidden"] == ["battery"]
    assert payload["placedLeft"] == ["launcher", "resources", "workspaces", "activeWindow"]
    assert payload["normalizedLeft"] == ["activeWindow", "launcher"]
    assert payload["normalizedCenter"] == ["clock"]
    assert payload["normalizedRight"] == []
    assert payload["legacyRight"] == ["resources", "tray", "network", "volume"]
    assert payload["arrayLike"] == ["workspaces", "launcher"]
    assert payload["serialized"]["schemaVersion"] == 2
    assert payload["labels"] == ["Red", "Derecha"]
    assert payload["reorderable"] == [True, True]
    assert payload["reset"] == payload["defaults"]


def test_bar_layout_singleton_persists_bar_json() -> None:
    contents = BAR_LAYOUT.read_text(encoding="utf-8")
    qmldir = QMLDIR.read_text(encoding="utf-8")

    assert "singleton BarLayout 1.0 BarLayout.qml" in qmldir
    assert "bar.json" in contents
    assert "watchChanges: true" in contents
    assert "BarConfig.normalize(" in contents
    assert "BarConfig.defaults()" in contents
    assert "os.replace" not in contents  # la escritura atómica va en el script bash
    assert '$3.tmp' in contents
    assert "function moveModule(" in contents
    assert "function hideModule(" in contents
    assert "function showModule(" in contents
    assert "function placeModule(" in contents
    assert "function beginEdit()" in contents
    assert "function endEdit()" in contents
    assert "property bool editMode: false" in contents
    assert "schemaVersion" in contents
    assert "function reset()" in contents


def test_bar_renders_configurable_lanes_and_responsive_center() -> None:
    contents = BAR.read_text(encoding="utf-8")
    slot = (REPOSITORY_ROOT / "modules" / "bar" / "BarModuleSlot.qml").read_text(
        encoding="utf-8"
    )

    assert "model: horizontalBar.leftModel" in contents
    assert "model: horizontalBar.centerModel" in contents
    assert "model: horizontalBar.rightModel" in contents
    assert contents.count("model: BarLayout.statusModules") == 1  # vertical
    assert "BarModuleSlot {" in contents
    assert "moduleComponent(" in contents
    assert "centerLaneX()" in contents
    assert "x: Math.round(horizontalBar.centerLaneX())" in contents
    assert "centerBandWidth" in contents
    assert "compactClock" in contents
    assert "mediaChipMaxWidth" in contents
    assert "maxWidth: horizontalBar.mediaChipMaxWidth" in contents
    assert "bar.tightHorizontal" in contents
    assert "bar.extremeHorizontal" in contents
    assert "editing: BarLayout.editMode" in contents
    assert "source: horizontalBar.moduleComponent(modelData)" in contents
    assert "root.host.registerSlot" in slot
    assert "property real contentWidth: 0" in slot
    assert "root.host.startModuleDrag" in slot
    assert "root.host.finishModuleDrag" in slot


def test_bar_dock_panel_is_wired_in_second_menu() -> None:
    panel = PANEL.read_text(encoding="utf-8")
    module_list = MODULE_LIST.read_text(encoding="utf-8")
    menu = SECOND_MENU.read_text(encoding="utf-8")

    assert 'key: "barra-dock"' in menu
    assert 'root.category === "barra-dock"' in menu
    assert "BarDockPanel {" in menu
    assert "BarLayout.moveModule(" in panel
    assert "BarLayout.hideModule(" in panel
    assert "BarLayout.showModule(" in panel
    assert "BarLayout.reset()" in panel
    assert "dock.json" in panel
    assert "setDockScale(" in panel
    assert "movePinned(" in panel
    assert "removePinned(" in panel
    assert '"caparazon-state", "set", root.dockPath' in panel
    assert "BarModuleList {" in panel
    assert "BarConfig.moduleLabel(" in module_list
    assert "root.moveRequested(" in module_list
    assert 'lane: "center"' in panel and "reorderable: true" in panel
    assert 'lane: "status"' not in panel
    assert "root.hideRequested(" in module_list
    assert "root.showRequested(" in module_list
    assert "QtQuick.Controls" not in panel
    assert "QtQuick.Controls" not in module_list


def test_dock_scale_and_auto_fit_are_applied() -> None:
    contents = DOCK.read_text(encoding="utf-8")

    assert "DockFit.visualScale(" in contents
    assert "DockFit.availableLength(" in contents
    assert "DockFit.normalizeScale(pinsAdapter.dockScale)" in contents
    assert "property real dockScale: 1.0" in contents
    assert "scale: dock.visualScale" in contents
    assert "Math.min(" in contents


def test_bar_icons_prefer_symbolic_variants() -> None:
    resolver = ICON_RESOLVER.read_text(encoding="utf-8")
    network = (REPOSITORY_ROOT / "modules" / "bar" / "Network.qml").read_text(
        encoding="utf-8"
    )
    bluetooth = (
        REPOSITORY_ROOT / "modules" / "bar" / "BluetoothIndicator.qml"
    ).read_text(encoding="utf-8")

    assert 'raw + "-symbolic"' in resolver
    assert "iconos de interfaz" in resolver
    assert '"network-wireless-symbolic"' in network
    assert '"network-wired-symbolic"' in network
    assert '"bluetooth-active-symbolic"' in bluetooth
    assert '"bluetooth-disabled-symbolic"' in bluetooth


def test_bar_uses_own_wifi_and_battery_glyphs() -> None:
    assets = REPOSITORY_ROOT / "assets" / "icons" / "bar"
    for name in ("network-wifi.svg", "battery.svg", "battery-charging.svg"):
        path = assets / name
        assert path.is_file(), name
        assert path.read_text(encoding="utf-8").lstrip().startswith("<svg")

    network = (REPOSITORY_ROOT / "modules" / "bar" / "Network.qml").read_text(
        encoding="utf-8"
    )
    battery = (
        REPOSITORY_ROOT / "modules" / "bar" / "BatteryIndicator.qml"
    ).read_text(encoding="utf-8")

    assert "assets/icons/bar/network-wifi.svg" in network
    assert "battery-charging.svg" in battery
    assert "battery.svg" in battery
    assert "root.batteryIconNames()" in battery


def test_bar_centers_clock_and_prevents_overlap() -> None:
    contents = BAR.read_text(encoding="utf-8")

    assert "function centerLaneX()" in contents
    assert "x: Math.round(horizontalBar.centerLaneX())" in contents
    assert "BarLayout.placeModule(" in contents
    assert "laneAtPoint(" in contents
    assert "indexForDrop(" in contents
    assert "dragGhostLabel" in contents
    assert "BarConfig.moduleLabel(" in contents
    assert "notificationMaxWidth" in contents
    assert "notificationEdgeX" in contents
    assert "notificationOnRight" in contents
    assert "updateNotificationPlacement()" in contents
    assert "maxWidth: horizontalBar.notificationMaxWidth" in contents
    assert "moduleAllowedInLane" in contents
    assert "properties" not in contents  # sanity: QML no usa esa propiedad


def test_bar_and_dock_drag_drop_contract() -> None:
    bar = BAR.read_text(encoding="utf-8")
    slot = (REPOSITORY_ROOT / "modules" / "bar" / "BarModuleSlot.qml").read_text(
        encoding="utf-8"
    )
    panel = PANEL.read_text(encoding="utf-8")
    dock = DOCK.read_text(encoding="utf-8")
    dock_app = (REPOSITORY_ROOT / "modules" / "dock" / "DockApp.qml").read_text(
        encoding="utf-8"
    )

    assert "function startModuleDrag(" in bar
    assert "function updateModuleDrag(" in bar
    assert "function finishModuleDrag(" in bar
    assert "BarLayout.placeModule(id, lane, index)" in bar
    assert "onPressed: function(mouse)" in slot
    assert "onPositionChanged: function(mouse)" in slot
    assert "onReleased: function(mouse)" in slot
    assert "BarLayout.beginEdit()" in panel
    assert "BarLayout.endEdit()" in panel
    assert "Arrastra los módulos directamente en la barra" in panel

    assert "property bool dragCandidate: false" in dock_app
    assert "signal dragFinished(real sceneX, real sceneY, bool canceled)" in dock_app
    assert "onPositionChanged: function(mouse)" in dock_app
    assert "function finishAppDrag(app, sceneX, sceneY, canceled)" in dock
    assert "id: dockRowRepeater" in dock
    assert "id: dockColumnRepeater" in dock
    assert "dock.savePinned(list);" in dock
    assert "onDragFinished: function(sceneX, sceneY, canceled)" in dock


def test_bar_dock_panel_unifies_options_with_sliders() -> None:
    panel = PANEL.read_text(encoding="utf-8")

    assert 'title: "Disposición"' in panel
    assert "readonly property var barPositionRows" in panel
    assert "readonly property var dockPositionRows" in panel
    assert "PositionPicker {" in panel
    assert "ShellLayout.setBarAnchored(" in panel
    assert "ShellLayout.setBarOnPrimary(" in panel
    assert "ShellLayout.setDockOnPrimary(" in panel
    assert "ShellLayout.setBarPosition(" in panel
    assert "ShellLayout.setDockPosition(" in panel
    assert "setDockAnchored(" in panel
    assert "SettingSlider {" in panel
    assert 'label: "Ancho de la barra"' in panel
    assert "ShellLayout.barWidth = value / 100" in panel
    assert "from: 55" in panel
    assert "to: 100" in panel
    assert 'label: "Tamaño del dock"' in panel
    assert "root.setDockScale(value / 100)" in panel
    assert "barWidthRows" not in panel
    assert "dockSizeRows" not in panel
    assert '"caparazon-state", "set", root.dockPath' in panel
    assert '"dockPinned"' in panel
    assert "python3" not in panel


def test_bar_dock_panel_passes_pointer_outside_card_for_bar_drag() -> None:
    menu = SECOND_MENU.read_text(encoding="utf-8")
    panel = PANEL.read_text(encoding="utf-8")

    assert 'root.category === "barra-dock" ? card : root.contentItem' in menu
    assert "mask: Region {" in menu
    assert "onCloseRequested: root.close()" in menu
    assert "signal closeRequested()" in panel
    assert "Cerrar" in panel
