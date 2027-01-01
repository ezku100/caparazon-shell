"""El contenido del dock tiene que dejar aire con el borde del cristal.

La fila del dock ocupa todo el alto del cristal (52 px) y dentro caben los
módulos en el orden elegido en Configs: la tarjeta de música, el grupo de
apps y los extras (discos, descargas, papelera), cada uno en su delegado.

Qt 6 quitó la propiedad `alignment` de las filas, así que una `Row` deja a
sus hijos pegados arriba: la tarjeta de música se pegaba al borde superior y
parecía recortada, y el contador de ventanas, que se dibuja sobre la esquina
de su icono, se salía del cristal y lo partían por la mitad.

La fila no mueve a sus hijos en vertical, así que cada delegado se centra
calculando su `y` (y su `x` en la columna). Aquí se comprueba el contrato
con los números que declaran los propios QML: nada llega al borde del
cristal.
"""

from __future__ import annotations

import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]

DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
DOCK_APP = REPOSITORY_ROOT / "modules" / "dock" / "DockApp.qml"
MUSIC_WIDGET = REPOSITORY_ROOT / "modules" / "dock" / "MusicWidget.qml"
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"

# Aire mínimo entre el contenido del dock y el borde del cristal.
MIN_MARGIN = 3

# La forma de centrar un hijo dentro de la fila.
CENTERING = "y: Math.round((dockRow.height - height) / 2)"


def qml(path: Path) -> str:
    """Devuelve el contenido de un archivo QML del repositorio."""
    return path.read_text(encoding="utf-8")


def dock_row() -> str:
    """El bloque de la fila del dock, con sus hijos dentro."""
    contents = qml(DOCK)
    start = contents.index("id: dockRow")
    end = contents.index("\n            }", start)
    return contents[start:end]


def dock_column() -> str:
    """El bloque de la columna del dock, con sus hijos dentro."""
    contents = qml(DOCK)
    start = contents.index("id: dockColumn")
    end = contents.index("\n            }", start)
    return contents[start:end]


def row_delegate() -> str:
    """El delegado que centra cada módulo ordenado dentro de la fila."""
    row = dock_row()
    start = row.index("delegate: Item {")
    end = row.index("\n                    }", start)
    return row[start:end]


def badge() -> str:
    """El rectángulo del contador de ventanas."""
    contents = qml(DOCK_APP)
    start = contents.index("visible: root.instanceCount > 1")
    return contents[start : contents.index("MouseArea {", start)]


def number(source: str, name: str) -> int:
    """El valor entero de una propiedad declarada en un bloque de QML."""
    match = re.search(rf"\b{name}:\s*(-?\d+)", source)
    assert match is not None, f"no se encuentra {name}"
    return int(match.group(1))


def dock_height() -> int:
    """El alto del cristal del dock, según el tema."""
    return number(qml(THEME), "dockHeight")


def row_height() -> int:
    """El alto de la fila: el grosor del cristal, que marca el tema."""
    contents = qml(DOCK)
    assert "height: dock.vertical ? parent.height : Theme.dockHeight" in contents
    return dock_height()


def top_offset(child_height: int) -> int:
    """Cuántos px deja la fila entre el borde superior y un hijo centrado."""
    return (row_height() - child_height) // 2


def test_the_dock_row_has_no_alignment_property() -> None:
    """Qt 6 no tiene `alignment` en las filas: asignarla rompe la carga.

    La fila alinea a sus hijos arriba, así que el centrado va en el `y` de
    cada pieza, no en una propiedad de la fila.
    """
    assert "alignment:" not in dock_row()


def test_the_dock_row_centers_its_items() -> None:
    """El delegado ordenado centra cada módulo (música, apps o extra)
    en la fila; el de la columna hace lo mismo a lo ancho del dock. Qt 6
    no trae alignment: el centrado va en el y/x del delegado."""
    assert CENTERING in row_delegate()
    assert "x: Math.round((dockColumn.width - width) / 2)" in dock_column()


def test_the_music_card_keeps_its_distance_from_the_top_edge() -> None:
    """La tarjeta de música respira por arriba y por abajo.

    Se mide el alto de la tarjeta en horizontal: en columna el widget crece
    hacia abajo con los botones apilados.
    """
    music_height = number(qml(MUSIC_WIDGET), "cardHeight")
    top = top_offset(music_height)

    assert top >= MIN_MARGIN
    assert top + music_height <= row_height() - MIN_MARGIN


def test_the_window_badge_stays_inside_the_glass() -> None:
    """El contador de ventanas no se sale del cristal ni lo roza.

    El contador se dibuja sobre la esquina de su icono; si además sobresale
    hacia arriba, `contentClip` lo parte por la mitad contra el borde.
    """
    app_height = number(qml(DOCK_APP), "implicitHeight")
    badge_height = number(badge(), "height")
    badge_margin = number(badge(), "topMargin")
    top = top_offset(app_height) + badge_margin

    assert top >= MIN_MARGIN
    assert top + badge_height <= row_height()


def test_the_music_progress_ring_hugs_the_cover() -> None:
    """El anillo se mide contra la caja del cover, no contra `parent`.

    Dentro de PathAngleArc, `parent` no es esa caja: usarlo hace que el
    anillo tome el tamaño del widget entero y se ovala a todo lo ancho en
    vez de abrazar la carátula, sobre todo cuando el cover se encoge.
    """
    contents = qml(MUSIC_WIDGET)
    assert "id: coverBox" in contents
    assert contents.count("centerX: coverBox.width / 2") == 2
    assert contents.count("radiusX: coverBox.width / 2 - 2") == 2
    assert "centerX: parent.width / 2" not in contents
