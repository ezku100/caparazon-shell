"""La barra horizontal centra sus módulos en la franja visible.

El `frame` mide `barHeight + shadowPad`, así que su centro vertical queda
6 px del lado interior: los módulos parecían pegados al borde en vez de
centrados. El ancla buena es el centro de la franja visible, y en el eje
vertical de la columna el centro del frame sí coincide con el de la barra.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
LAUNCHER_BUTTON = REPOSITORY_ROOT / "modules" / "bar" / "LauncherButton.qml"


def test_the_bar_defines_the_visible_vertical_center() -> None:
    """El centro vertical descuenta el aire de la sombra por abajo."""
    contents = BAR.read_text(encoding="utf-8")

    assert "readonly property real barCenterY" in contents
    # El centro sigue a la barra desplazada por la forma (labio, contenida o
    # píldora) y descuenta el aire de la sombra por abajo.
    assert "parent.height - bar.shapeEdgeInset - Theme.barHeight / 2" in contents
    assert "bar.shapeEdgeInset + Theme.barHeight / 2" in contents
    assert "id: barCenterV" in contents


def test_the_horizontal_groups_hang_from_the_visible_center() -> None:
    """Los grupos horizontales se anclan al centro de la franja."""
    contents = BAR.read_text(encoding="utf-8")

    assert contents.count("verticalCenter: barCenterV.verticalCenter") == 3
    # El reloj se centra en la franja visible mediante el carril central.
    assert "x: Math.round(horizontalBar.centerLaneX())" in contents


def test_only_the_vertical_middle_group_uses_the_frame_center() -> None:
    """En vertical el frame ocupa todo el alto, así que su centro sirve."""
    contents = BAR.read_text(encoding="utf-8")

    assert contents.count("verticalCenter: parent.verticalCenter") == 1


def test_the_launcher_kanji_has_no_permanent_background() -> None:
    """El kanji va limpio: el círculo aparece sólo al pasar el puntero."""
    contents = LAUNCHER_BUTTON.read_text(encoding="utf-8")

    assert "root.vertical" not in contents
    assert "property bool vertical" not in contents
    assert 'hover.hovered ? Theme.chipHover : "transparent"' in contents


def test_the_horizontal_ends_keep_a_margin_from_the_lip() -> None:
    """El lanzador y el apagado no se pegan al filo del labio."""
    contents = BAR.read_text(encoding="utf-8")

    assert "readonly property int compactEdgePadding: 8" in contents
    assert "readonly property int edgeMargin: bar.lipShape" in contents
    assert "? bar.sideMargin + Theme.radiusTop + Theme.padH" in contents
    assert ": bar.sideMargin + bar.compactEdgePadding" in contents
    assert "readonly property int verticalEndMargin: bar.lipShape" in contents
    assert contents.count("Margin: bar.verticalEndMargin") == 2
    # Un margen por extremo; el valor ya descuenta el labio del trazo y la
    # separación lateral de la forma contenida/píldora.
    assert contents.count("Margin: bar.edgeMargin") == 2
