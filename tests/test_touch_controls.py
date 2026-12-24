"""Contrato de controles táctiles para la ROG Ally.

Comprueba que las interacciones que antes dependían sólo del hover, del clic
derecho o de la rueda tengan un camino táctil: revelar barra/dock tocando el
filo, pulsación larga para menús contextuales y deslizadores que no pierden
el arrastre frente al Flickable del panel.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
DOCK_APP = REPOSITORY_ROOT / "modules" / "dock" / "DockApp.qml"
APP_TILE = REPOSITORY_ROOT / "modules" / "appmenu" / "AppTile.qml"
VOLUME_CHIP = REPOSITORY_ROOT / "modules" / "bar" / "VolumeChip.qml"
TRAY = REPOSITORY_ROOT / "modules" / "bar" / "Tray.qml"
QUICK_SLIDER = REPOSITORY_ROOT / "modules" / "secondmenu" / "QuickSlider.qml"
MUSIC = REPOSITORY_ROOT / "modules" / "secondmenu" / "MusicPanel.qml"
INTEGRATED = REPOSITORY_ROOT / "modules" / "dock" / "IntegratedDock.qml"
MUSIC_WIDGET = REPOSITORY_ROOT / "modules" / "dock" / "MusicWidget.qml"
WORKSPACES_SERVICE = REPOSITORY_ROOT / "modules" / "bar" / "WorkspacesService.qml"
TOUCH_JS = REPOSITORY_ROOT / "theme" / "TouchGestures.js"
SHELL = REPOSITORY_ROOT / "shell.qml"
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"


def test_bar_and_dock_can_be_revealed_by_touch() -> None:
    theme = THEME.read_text(encoding="utf-8")
    assert "property int dockHotEdge: 16" in theme
    assert "property int barHotEdge: 16" in theme
    assert "property int touchRevealHold: 6000" in theme

    for path in (BAR, DOCK):
        contents = path.read_text(encoding="utf-8")
        assert "id: revealArea" in contents
        assert "onPressed:" in contents
        assert ".touchHide.restart()" in contents
        assert "acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton" in contents


def test_touch_gestures_map_directions_to_actions() -> None:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    script = f"""
const G = require({json.dumps(str(TOUCH_JS))});
const out = {{
  short: G.direction(0, 0, 10, 5, 36),
  right: G.direction(0, 0, 80, 10, 36),
  sideWithDrift: G.direction(0, 0, 45, 55, 36),
  left: G.direction(0, 0, -60, 0, 36),
  down: G.direction(0, 0, 10, 80, 36),
  up: G.direction(0, 0, 0, -60, 36),
  apps: G.actionForSwipe("up"),
  quick: G.actionForSwipe("down"),
  next: G.actionForSwipe("left"),
  prev: G.actionForSwipe("right"),
  empty: G.actionForSwipe("nope"),
  stepNext: G.workspaceStep("left"),
  stepPrev: G.workspaceStep("right"),
  dismissDown: G.isDismissSwipe("down"),
  dismissUp: G.isDismissSwipe("up")
}};
process.stdout.write(JSON.stringify(out));
"""
    result = subprocess.run(
        [node, "-e", script], capture_output=True, text=True, timeout=30, check=False
    )
    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout) == {
        "short": "",
        "right": "right",
        "sideWithDrift": "right",
        "left": "left",
        "down": "down",
        "up": "up",
        "apps": "apps",
        "quick": "quick",
        "next": "workspace-next",
        "prev": "workspace-prev",
        "empty": "",
        "stepNext": 1,
        "stepPrev": -1,
        "dismissDown": True,
        "dismissUp": False,
    }


def test_bar_and_dock_react_to_touch_swipes() -> None:
    theme = THEME.read_text(encoding="utf-8")
    assert "property int touchSwipeThreshold: 36" in theme

    for path in (BAR, DOCK):
        contents = path.read_text(encoding="utf-8")
        assert 'import "../../theme/TouchGestures.js" as TouchGestures' in contents
        assert "TouchGestures.direction(" in contents
        assert "Theme.touchSwipeThreshold" in contents
        assert "function performSwipe(direction)" in contents
        assert "property bool wasRevealed: false" in contents
        assert "wasRevealed = " in contents
        assert "wasRevealed)" in contents

    dock = DOCK.read_text(encoding="utf-8")
    assert "function openAppsMenu()" in dock
    assert "function openQuickMenu()" in dock
    assert "stepWorkspace(" in dock
    assert "property var appMenuState: null" in dock
    assert "property var workspacesService: null" in dock

    bar = BAR.read_text(encoding="utf-8")
    assert "function touchAction(action)" in bar
    assert "bar.performSwipe(direction)" in bar
    assert "bar.workspacesService.stepWorkspace(" in bar


def test_integrated_dock_and_music_widget_forward_swipes() -> None:
    integrated = INTEGRATED.read_text(encoding="utf-8")
    assert "signal swipeRequested(string direction)" in integrated
    assert integrated.count("swipeEnabled: true") >= 4
    assert integrated.count("onSwipeRequested: function(direction)") >= 4

    dock_app = DOCK_APP.read_text(encoding="utf-8")
    assert "signal swipeRequested(string direction)" in dock_app
    assert "property bool swipeEnabled: false" in dock_app
    assert "TouchGestures.direction(" in dock_app
    assert "root.swipeRequested(dir);" in dock_app

    music = MUSIC_WIDGET.read_text(encoding="utf-8")
    assert "signal swipeRequested(string direction)" in music
    assert "property bool swipeEnabled: false" in music
    assert "TouchGestures.direction(" in music
    assert "root.swipeRequested(dir);" in music


def test_workspaces_service_and_shell_wire_touch_actions() -> None:
    workspaces = WORKSPACES_SERVICE.read_text(encoding="utf-8")
    assert "function stepWorkspace(screenName, step)" in workspaces
    assert '"caparazon-wm", "workspace-switch"' in workspaces
    assert "Quickshell.execDetached([" in workspaces

    shell = SHELL.read_text(encoding="utf-8")
    assert "appMenuState: shellRoot.appMenuState" in shell
    assert "workspacesService: workspacesSvc" in shell


def test_touch_reveal_is_kept_while_using_bar_or_dock() -> None:
    bar = BAR.read_text(encoding="utf-8")
    dock = DOCK.read_text(encoding="utf-8")

    assert "bar.touchHide.stop()" in bar
    assert "bar.pointerOnBar = true;" in bar
    assert "dock.touchHide.stop()" in dock
    assert "dock.pointerOnDock = true;" in dock
    assert "function noteTouchActivity()" in dock


def test_long_press_opens_context_menus_on_touch() -> None:
    for path in (DOCK_APP, APP_TILE, VOLUME_CHIP, TRAY):
        contents = path.read_text(encoding="utf-8")
        assert "onPressAndHold:" in contents, path.name

    dock_app = DOCK_APP.read_text(encoding="utf-8")
    assert "signal menuRequested(var anchorItem)" in dock_app
    assert "root.longPressHandled" in dock_app
    assert "root.touchPressed" in dock_app

    volume = VOLUME_CHIP.read_text(encoding="utf-8")
    assert "signal settingsRequested()" in volume
    assert "root.settingsRequested();" in volume


def test_sliders_keep_touch_drags_inside_flickables() -> None:
    quick = QUICK_SLIDER.read_text(encoding="utf-8")
    music = MUSIC.read_text(encoding="utf-8")

    assert quick.count("preventStealing: true") == 1
    assert music.count("preventStealing: true") >= 2
