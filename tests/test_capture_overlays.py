"""Los overlays de la shell se apartan antes de la captura de Spectacle."""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SHELL = REPOSITORY_ROOT / "shell.qml"
CLOCK = REPOSITORY_ROOT / "modules" / "bar" / "Clock.qml"
QUICK = REPOSITORY_ROOT / "modules" / "secondmenu" / "QuickSettingsPanel.qml"
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"


def test_shell_closes_overlays_when_capture_app_is_active() -> None:
    contents = SHELL.read_text(encoding="utf-8")

    assert "function isCaptureApp(" in contents
    assert 'text.indexOf("spectacle") >= 0' in contents
    assert "function closeOverlaysForCapture()" in contents
    assert "state.opened = false;" in contents
    assert "state.closing = false;" in contents
    assert "state.activeScreen = null;" in contents
    assert "shellRoot.closeOverlaysForCapture()" in contents
    assert 'target: "overlays"' in contents
    assert "function close(): void" in contents
    assert "trayMenuState.active = null;" in contents


def test_capture_triggers_close_overlays_before_launching_spectacle() -> None:
    clock = CLOCK.read_text(encoding="utf-8")
    quick = QUICK.read_text(encoding="utf-8")

    assert 'Quickshell.execDetached(["caparazon-shell-ipc", "overlays", "close"])' in clock
    assert "screenshotLaunchTimer.restart()" in clock
    assert "id: screenshotLaunchTimer" in clock
    assert 'Quickshell.execDetached(["caparazon-shell-ipc", "overlays", "close"])' in quick
    assert "screenshotLaunchTimer.restart()" in quick
    assert "id: screenshotLaunchTimer" in quick
    # El comando de captura sigue siendo el mismo contrato.
    assert 'command: ["caparazon-wm", "screenshot"]' in quick


def test_configs_links_to_the_single_bar_dock_panel() -> None:
    panel = (REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml").read_text(
        encoding="utf-8"
    )
    menu = SECOND_MENU.read_text(encoding="utf-8")

    assert "signal openBarDockRequested()" in panel
    assert "Abrir Barra y dock" in panel
    assert "onOpenBarDockRequested" in menu
    assert 'root.menuState.category = "barra-dock"' in menu
    # Las opciones de barra/dock ya no se duplican en Configs.
    assert "ShellLayout.setBarPosition(" not in panel
    assert "setDockAnchored(" not in panel
    assert "barPositionRows" not in panel
