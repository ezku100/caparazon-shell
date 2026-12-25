"""Contrato del dock inteligente (auto-oculto con modo anclado en configs).

El QML no se puede ejecutar en un test, así que aquí se comprueba el
cableado: que el dock lea el modo de su configuración, que el interruptor
viva en Configs de la shell (sin botón de pin en el dock), que se quede
quieto con un menú abierto y que los estados sigan saliendo de la librería.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"
README = REPOSITORY_ROOT / "README.md"


def test_the_theme_declares_the_auto_hide_tokens() -> None:
    """La franja sensible y la gracia de ocultado salen del tema."""
    contents = THEME.read_text(encoding="utf-8")

    assert "property int dockHotEdge: 16" in contents
    assert "property int dockHideGrace: 600" in contents
    assert "property int touchRevealHold: 6000" in contents


def test_the_dock_reads_the_pin_from_its_config() -> None:
    """El pin vive en dock.json y se llama dockPinned."""
    contents = DOCK.read_text(encoding="utf-8")

    assert "property bool dockPinned: false" in contents
    assert (
        "readonly property bool dockPinned: pinsAdapter.dockPinned === true"
    ) in contents


def test_the_dock_toggles_the_pin_and_saves_it() -> None:
    """El dock ya no alterna el pin: el interruptor vive en configs."""
    contents = DOCK.read_text(encoding="utf-8")

    assert "togglePin" not in contents
    assert "dockPinned = !dockPinned" not in contents


def test_the_dock_shows_a_pin_button() -> None:
    """El dock no pinta ningún botón de pin."""
    contents = DOCK.read_text(encoding="utf-8")

    assert "window-pin" not in contents
    assert "window-unpin" not in contents
    assert "pinButton" not in contents


def test_the_dock_stays_while_a_menu_is_open() -> None:
    """Con un menú abierto el dock no se esconde."""
    contents = DOCK.read_text(encoding="utf-8")

    assert "menuOpen" in contents
    assert "onTriggered: if (!dock.menuOpen) dock.pointerOnDock = false" in contents
    assert "onMenuOpenChanged" in contents


def test_the_hover_detector_is_not_blocked_by_the_app_icons() -> None:
    """El detector de hover vive en la raíz de la ventana.

    Los MouseArea de los iconos de apps y de los botones multimedia se
    quedan con el hover: un handler hermano de hitArea lo perdería y el
    dock se escondería en pleno uso.
    """
    contents = DOCK.read_text(encoding="utf-8")

    hit_block = contents.split("id: hitArea", 1)[1].split("\n    }", 1)[0]
    assert "HoverHandler" not in hit_block
    # Sólo el del dock, en la raíz. El de la tarjeta del reproductor vive en
    # MusicWidget.qml y únicamente despliega los controles.
    assert contents.count("HoverHandler {") == 1


def test_the_dock_uses_the_anchored_state() -> None:
    """Los estados vienen de la librería, con el pin como entrada."""
    contents = DOCK.read_text(encoding="utf-8")

    assert "DockSmartHide.stateFor(dock.dockPinned, dock.pointerOnDock)" in contents
    assert "DockSmartHide.exclusiveZone(dock.dockPinned, dock.metrics)" in contents


def test_the_readme_documents_the_auto_hide_and_the_anchor() -> None:
    """El README explica el auto-ocultado y el modo anclado desde configs."""
    contents = README.read_text(encoding="utf-8").lower()

    assert "oculto" in contents
    assert "anclado" in contents
    assert "configs de caparazón shell" in contents


def test_the_mask_uses_the_visible_window_and_covers_the_real_surface() -> None:
    """La ventana medida incluye sombra/hueco; la máscara mide el plástico real."""
    contents = DOCK.read_text(encoding="utf-8")

    assert "readonly property int dockWindowThickness:" in contents
    assert "Theme.dockHeight + Theme.shadowPad + dock.maxFloatingLift" in contents
    metrics_start = contents.index("readonly property var metrics:")
    metrics_end = contents.index("// Rectángulo de la superficie visible", metrics_start)
    metrics = contents[metrics_start:metrics_end]
    assert "surfaceWidth: dock.dockWindowWidth" in metrics
    assert "surfaceHeight: dock.dockWindowHeight" in metrics
    assert "dockLength: dock.dockWidth" in metrics
    assert "dockThickness: Theme.dockHeight" in metrics
    assert "hotEdge: Theme.dockHotEdge" in metrics
    assert "bottomGap: dock.floatingLift" in metrics
    assert "position: dock.position" in metrics

    # Se parte de maskRect (API de la librería) y se traslada sólo el hueco
    # flotante o el ancla vertical; oculta deja la franja caliente en el filo.
    assert "readonly property var smartMaskRect:" in contents
    assert "DockSmartHide.maskRect(dock.smartState, dock.metrics)" in contents
    assert "readonly property var maskRect:" in contents
    assert "const base = dock.smartMaskRect;" in contents
    assert "x: base.x" in contents
    assert "x: body.x" in contents
    assert "y: body.y" in contents
    assert "readonly property var bodyWindowRect:" in contents


def test_the_dock_window_touches_the_screen_edge() -> None:
    """La isla flotante se separa por dentro; la ventana no deja hueco al filo."""
    contents = DOCK.read_text(encoding="utf-8")

    assert "top: dock.atTop ? dock.bottomGap : 0" not in contents
    assert "bottom: dock.atBottom ? dock.bottomGap : 0" not in contents
    assert "left: dock.atLeft ? dock.bottomGap : 0" not in contents
    assert "right: dock.atRight ? dock.bottomGap : 0" not in contents


def test_the_dock_proximity_and_exclusive_zone_include_the_floating_gap() -> None:
    """Flotante separado del filo: proximidad y reserva cubren grosor + hueco."""
    contents = DOCK.read_text(encoding="utf-8")

    assert "dockThickness: Theme.dockHeight + dock.floatingLift" in contents
    assert "bottomGap: dock.floatingLift" in contents
    assert "DockSmartHide.exclusiveZone(dock.dockPinned, dock.metrics)" in contents
