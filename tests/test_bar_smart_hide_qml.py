"""Contrato QML del modo dinámico de la barra.

Los tests de ``test_bar_smart_hide.py`` cubren el cálculo puro; éstos vigilan
el cableado: que la barra consulte ese módulo, que el puntero la devuelva y
que el interruptor de Configs persista el modo en display.json.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"
LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
SHELL = REPOSITORY_ROOT / "shell.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"
BAR_DOCK = REPOSITORY_ROOT / "modules" / "secondmenu" / "BarDockPanel.qml"


def test_the_theme_declares_the_dynamic_bar_tokens() -> None:
    """El filo sensible y la gracia viven en el tema, como los del dock."""
    contents = THEME.read_text(encoding="utf-8")

    assert "property int barHotEdge: 16" in contents
    assert "property int barHideGrace: 600" in contents
    assert "property int touchRevealHold: 6000" in contents


def test_the_layout_persists_whether_the_bar_is_anchored() -> None:
    """El modo se guarda junto al resto de la disposición."""
    contents = LAYOUT.read_text(encoding="utf-8")

    assert "property bool barAnchored: true" in contents
    assert "root.barAnchored = adapter.barAnchored !== false" in contents
    assert '\\"barAnchored\\":' in contents
    assert "onBarAnchoredChanged: if (!root.syncing) root.save()" in contents
    assert "function setBarAnchored(value)" in contents


def test_the_shell_passes_the_mode_to_every_bar() -> None:
    """La barra de cada monitor sigue el modo elegido en Configs."""
    contents = SHELL.read_text(encoding="utf-8")

    # La barra usa la variante efectiva: en Modo Marea siempre va anclada.
    assert "anchored: ShellLayout.effectiveBarAnchored" in contents


def test_the_bar_uses_the_shared_smart_hide_calculation() -> None:
    """Estado, máscara y franja reservada salen del módulo puro."""
    contents = BAR.read_text(encoding="utf-8")

    assert '"BarSmartHide.js" as BarSmartHide' in contents
    assert "BarSmartHide.stateFor(bar.anchored, bar.pointerOnBar)" in contents
    assert "BarSmartHide.exclusiveZone(bar.anchored, Theme.barHeight," in contents
    assert "bar.shapeEdgeInset)" in contents
    assert "BarSmartHide.maskRect(bar.smartState" in contents


def test_the_puck_reveals_the_bar_and_the_grace_hides_it() -> None:
    """El puntero la llama; al salir, una gracia evita cierres en falso."""
    contents = BAR.read_text(encoding="utf-8")

    assert "HoverHandler {" in contents
    assert "interval: Theme.barHideGrace" in contents
    assert "onTriggered: if (!bar.menuOpen && bar.pointerLeft)" in contents
    assert "onMenuOpenChanged: if (!menuOpen && pointerLeft)" in contents


def test_the_hover_detector_lives_outside_the_hit_area() -> None:
    """Vive en la raíz para que sus hermanos no le roben el hover."""
    contents = BAR.read_text(encoding="utf-8")
    hit_start = contents.index("id: hitArea")

    assert contents.count("HoverHandler {") == 1
    assert contents.index("HoverHandler {") > hit_start


def test_the_bar_only_appears_when_it_should() -> None:
    """Anclada siempre; dinámica sólo con el puntero encima."""
    contents = BAR.read_text(encoding="utf-8")

    assert 'bar.shown && (bar.anchored || bar.smartState === "revealed")' in contents


def test_the_bar_uses_the_dock_style_slide_show_hide() -> None:
    """La barra se desliza fuera de pantalla con fundido, igual que el dock."""
    contents = BAR.read_text(encoding="utf-8")
    bar_hide = (REPOSITORY_ROOT / "modules" / "bar" / "BarSmartHide.js").read_text(
        encoding="utf-8"
    )

    assert "function barOffset(state, metrics)" in bar_hide
    assert 'return state === "hidden" ? thickness + pad : 0;' in bar_hide
    assert "BarSmartHide.barOffset(bar.smartState" in contents
    assert "readonly property int hideOffset:" in contents
    assert "parent.height - height + hideOffset" in contents
    assert "-hideOffset" in contents
    assert 'opacity: bar.smartState === "hidden"' in contents
    assert "duration: Theme.dur; easing.type: Easing.OutCubic" in contents
    assert "Connections {" in contents
    assert "function onMareaSwitchingChanged()" in contents


def test_the_configs_panel_switches_between_bar_and_dock() -> None:
    """El panel único Barra y dock alterna los controles de barra y dock."""
    contents = BAR_DOCK.read_text(encoding="utf-8")

    assert "property string configuring" in contents
    assert "value: root.configuring" in contents
    assert 'options: root.configuring === "bar"' in contents
    assert "ShellLayout.setBarPosition(key)" in contents
    assert "ShellLayout.setDockPosition(key)" in contents


def test_the_configs_panel_offers_the_bar_mode() -> None:
    """Barra y dock permite alternar dinámica/anclada sin tocar el JSON."""
    contents = BAR_DOCK.read_text(encoding="utf-8")

    assert "readonly property var barModeRows" in contents
    assert 'ShellLayout.effectiveBarAnchored ? "anchored" : "dynamic"' in contents
    assert (
        'ShellLayout.setBarAnchored(key === "anchored")' in contents
    )
