"""Contrato del Modo Marea: interruptor, posiciones guardadas y persistencia.

El Modo Marea vive en ShellLayout: al activarlo la barra pasa arriba y el dock
abajo sin tocar sus preferencias de posición, y guarda posiciones y anchos
previos en display.json para restaurarlos al desactivarlo o tras reiniciar la
shell. El interruptor sustituye a la tile "Captura" en Configs rápidas sin
borrar la lógica de captura.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"
SHELL = REPOSITORY_ROOT / "shell.qml"
QUICK = REPOSITORY_ROOT / "modules" / "secondmenu" / "QuickSettingsPanel.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_the_layout_persists_the_marea_state_and_snapshots() -> None:
    layout = contents(LAYOUT)

    for prop in (
        "property bool mareaActive: false",
        'property string savedBarPosition: "top"',
        'property string savedDockPosition: "bottom"',
        "property real savedBarWidth: 0.88",
        "property int savedDockWidth: 0",
        "property real barWidth: 0.88",
        "property bool mareaSwitching: false",
    ):
        assert prop in layout
    for key in (
        r'\"barWidth\"',
        r'\"mareaActive\"',
        r'\"savedBarPosition\"',
        r'\"savedDockPosition\"',
        r'\"savedBarWidth\"',
        r'\"savedDockWidth\"',
    ):
        assert key in layout
    assert "property bool mareaActive: false" in layout.split("JsonAdapter {", 1)[1]
    assert "adapter.mareaActive === true" in layout
    assert "function applyMareaSwitch()" in layout


def test_the_marea_mode_forces_top_and_bottom_positions() -> None:
    layout = contents(LAYOUT)
    shell = contents(SHELL)

    assert 'root.mareaActive ? "top" : root.barPosition' in layout
    assert 'root.mareaActive ? "bottom" : root.dockPosition' in layout
    assert "position: ShellLayout.effectiveBarPosition" in shell
    assert "position: ShellLayout.effectiveDockPosition" in shell


def test_the_marea_transition_retracts_bar_and_dock_before_switching() -> None:
    layout = contents(LAYOUT)
    bar = contents(BAR)
    dock = contents(DOCK)

    assert "ShellLayout.mareaSwitching" in bar
    assert "&& !ShellLayout.mareaSwitching" in bar
    assert "property real reveal: 0" in dock
    assert "onMareaSwitchingChanged()" in dock
    assert "ShellLayout.mareaSwitching ? 0 : 1" in dock
    assert "onMareaActiveChanged()" in dock
    assert "dock.dockWidth = ShellLayout.savedDockWidth;" in dock
    assert "ShellLayout.effectiveBarWidth" in bar


def test_the_quick_settings_toggle_replaces_capture_without_removing_it() -> None:
    quick = contents(QUICK)

    assert 'title: "Modo Marea"' in quick
    assert "active: ShellLayout.mareaOn" in quick
    assert "onActivated: ShellLayout.toggleMarea()" in quick
    assert 'title: "Captura"' not in quick
    # La lógica de captura se queda: función y proceso siguen disponibles.
    assert "function takeScreenshot()" in quick
    assert 'command: ["caparazon-wm", "screenshot"]' in quick


def test_the_marea_bar_spans_full_width_without_background() -> None:
    layout = contents(LAYOUT)
    bar = contents(BAR)

    assert "root.mareaActive ? 1.0 : root.barWidth" in layout
    assert "ShellLayout.effectiveBarWidth" in bar
    assert "readonly property bool marea: ShellLayout.mareaActive" in bar
    # Márgenes laterales a cero en horizontal; el contenido conserva su
    # edgeMargin y al salir vuelve el margen normal.
    assert ": (bar.marea ? 0 : bar.sideMargin - Theme.shadowPad)" in bar
    # Fondo y sombra se funden a transparente solo con el modo activo.
    assert "opacity: bar.marea ? 0 : 1" in bar
    assert bar.count("opacity: bar.marea ? 0 : 1") == 2
    assert bar.count("Behavior on opacity") >= 2
    assert "bar.marea ? parent.width : parent.width - 2 * Theme.shadowPad" in bar
