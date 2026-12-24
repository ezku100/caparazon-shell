"""Contrato de controles táctiles para la ROG Ally.

Comprueba que las interacciones que antes dependían sólo del hover, del clic
derecho o de la rueda tengan un camino táctil: revelar barra/dock tocando el
filo, pulsación larga para menús contextuales y deslizadores que no pierden
el arrastre frente al Flickable del panel.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
DOCK_APP = REPOSITORY_ROOT / "modules" / "dock" / "DockApp.qml"
APP_TILE = REPOSITORY_ROOT / "modules" / "appmenu" / "AppTile.qml"
VOLUME_CHIP = REPOSITORY_ROOT / "modules" / "bar" / "VolumeChip.qml"
TRAY = REPOSITORY_ROOT / "modules" / "bar" / "Tray.qml"
QUICK_SLIDER = REPOSITORY_ROOT / "modules" / "secondmenu" / "QuickSlider.qml"
MUSIC = REPOSITORY_ROOT / "modules" / "secondmenu" / "MusicPanel.qml"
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
