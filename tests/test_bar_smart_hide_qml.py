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


def test_the_theme_declares_the_dynamic_bar_tokens() -> None:
    """El filo sensible y la gracia viven en el tema, como los del dock."""
    contents = THEME.read_text(encoding="utf-8")

    assert "property int barHotEdge: 6" in contents
    assert "property int barHideGrace: 600" in contents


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
    assert "BarSmartHide.exclusiveZone(bar.anchored, Theme.barHeight)" in contents
    assert "BarSmartHide.maskRect(bar.smartState" in contents


def test_the_bar_window_waits_for_the_saved_layout() -> None:
    """La ventana nace ya con el modo, el borde y el ancho guardados.

    Quickshell 0.3.2 no envía un cero si el valor cambia mientras se crea la
    ventana: una barra dinámica seguía reservando su franja, y las ventanas
    maximizadas no llegaban al borde.
    """
    assert "visible: bar.shown && ShellLayout.ready" in BAR.read_text(encoding="utf-8")

    layout = LAYOUT.read_text(encoding="utf-8")
    assert "property bool ready: false" in layout
    start = layout.index("function onLoaded() {")
    loaded = layout[start : layout.index("function onLoadFailed", start)]
    # Lo último: antes de mostrar la barra ya están todos los valores.
    assert loaded.rstrip().endswith("root.ready = true;\n        }")


def test_the_bar_still_appears_without_a_readable_layout() -> None:
    """Si el archivo no se puede leer ni crear, valen los de fábrica."""
    layout = LAYOUT.read_text(encoding="utf-8")
    failed = layout[layout.index("function onLoadFailed") :][:400]

    assert "if (!ensureFile.running)" in failed
    assert "root.ready = true;" in failed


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
    assert "onWantsRevealChanged: reveal = bar.wantsReveal ? 1 : 0" in contents


def test_the_configs_panel_switches_between_bar_and_dock() -> None:
    """El selector del encabezado alterna los controles de barra y dock."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "property string configuring" in contents
    assert "value: root.configuring" in contents
    assert 'options: root.configuring === "bar"' in contents
    assert "ShellLayout.setBarPosition(key)" in contents
    assert "ShellLayout.setDockPosition(key)" in contents


def test_the_configs_panel_offers_the_bar_mode() -> None:
    """Configs permite alternar dinámica/anclada sin tocar el JSON."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "readonly property var barModeRows" in contents
    assert 'ShellLayout.effectiveBarAnchored ? "anchored" : "dynamic"' in contents
    assert (
        'ShellLayout.setBarAnchored(key === "anchored")' in contents
    )
