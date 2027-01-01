"""Contrato de la forma Cápsula y del modo pegado/flotante.

Cápsula (ShellLayout.shellShape) cambia sólo la forma de barra y dock a un
rectángulo redondeado común; menús y tarjetas conservan su forma. El modo
pegado/flotante aplica sólo a Cápsula y Retro: cada pieza elige por separado
si toca el filo (Pegada) o flota con un aire elegible (5, 10, 15 o 20 px).
Caparazón siempre nace pegada al filo. El dock conserva su alto de siempre;
lo que se aprieta en Cápsula es el aire lateral.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"
LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
APP_MENU = REPOSITORY_ROOT / "modules" / "appmenu" / "AppMenu.qml"
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_the_theme_declares_capsule_radius_gap_and_side_pad() -> None:
    theme = contents(THEME)

    assert "readonly property int capsuleRadius: ShellLayout.shellRetro ? 0 : 16" in theme
    assert "readonly property int floatingGap: 10" in theme
    # El dock no crece en Cápsula: el alto es el de siempre en ambos
    # estilos (4 px de aire vertical alrededor de los iconos de 44 px).
    assert "dockHeightCapsule" not in theme
    # A lo largo del filo el cristal se acerca a los iconos de los
    # extremos: menos aire visible en los lados del rectángulo redondeado.
    assert "readonly property int dockPadCapsule: 14" in theme


def test_legacy_style_keys_migrate_to_shape_and_border() -> None:
    """display.json antiguo guardaba forma y filo en una sola clave
    (shellStyle). Al cargar se parte en shellShape + shellBorder."""
    layout = contents(LAYOUT)

    assert "readonly property bool shellCapsule" in layout
    assert 'root.shellShape === "capsula"' in layout
    assert 'root.shellShape === "retro"' in layout
    # Migración de las seis claves legadas a las tres formas nuevas.
    assert "function legacyShellShape(style)" in layout
    assert 'if (style === "borde")\n            return "caparazon";' in layout
    assert 'if (style === "liso")\n            return "caparazon";' in layout
    assert 'if (style === "capsula-borde")\n            return "capsula";' in layout
    assert 'if (style === "capsula-liso")\n            return "capsula";' in layout
    assert 'if (style === "retro-borde")\n            return "retro";' in layout
    assert 'if (style === "retro-liso")\n            return "retro";' in layout
    # El sufijo "borde" de la clave legada enciende el filo.
    assert "function legacyShellBorder(style)" in layout
    assert 'return style === "borde" || style === "capsula-borde"\n            || style === "retro-borde";' in layout


def test_bar_and_dock_attachment_persist_separately() -> None:
    layout = contents(LAYOUT)
    adapter = layout.split("JsonAdapter {", 1)[1]

    assert "property bool barAttachedToEdge: true" in layout
    assert "property bool dockAttachedToEdge: true" in layout
    assert "function setBarAttachedToEdge(value)" in layout
    assert "function setDockAttachedToEdge(value)" in layout
    assert "onBarAttachedToEdgeChanged: if (!root.syncing) root.save()" in layout
    assert "onDockAttachedToEdgeChanged: if (!root.syncing) root.save()" in layout
    assert r'\"barAttachedToEdge\"' in layout
    assert r'\"dockAttachedToEdge\"' in layout
    assert "property bool barAttachedToEdge: true" in adapter
    assert "property bool dockAttachedToEdge: true" in adapter
    assert "root.barAttachedToEdge = adapter.barAttachedToEdge !== false" in layout
    assert "root.dockAttachedToEdge = adapter.dockAttachedToEdge !== false" in layout

    # El aire de la pieza suelta se elige por elemento (5, 10, 15 o 20 px) y
    # se persiste igual que el pegado.
    assert "readonly property var floatingGapOptions: [5, 10, 15, 20]" in layout
    assert "property int barFloatingGap: 10" in layout
    assert "property int dockFloatingGap: 10" in layout
    assert "function validFloatingGap(value)" in layout
    assert "function setBarFloatingGap(value)" in layout
    assert "function setDockFloatingGap(value)" in layout
    assert "onBarFloatingGapChanged: if (!root.syncing) root.save()" in layout
    assert "onDockFloatingGapChanged: if (!root.syncing) root.save()" in layout
    assert r'\"barFloatingGap\"' in layout
    assert r'\"dockFloatingGap\"' in layout
    assert "property int barFloatingGap: 10" in adapter
    assert "property int dockFloatingGap: 10" in adapter
    assert "root.validFloatingGap(adapter.barFloatingGap)" in layout
    assert "root.validFloatingGap(adapter.dockFloatingGap)" in layout


def test_the_panel_offers_three_shapes_and_a_separate_attachment_per_element() -> None:
    panel = contents(PANEL)

    for key in ('key: "caparazon"', 'key: "capsula"', 'key: "retro"'):
        assert key in panel
    for label in ('label: "Caparazón"', 'label: "Cápsula"', 'label: "Retro"'):
        assert label in panel
    for shape in ('shape: "caparazon"', 'shape: "capsula"', 'shape: "retro"'):
        assert shape in panel

    # Las cinco formas viven en una sola fila: cada una con su vista previa
    # grande encima del nombre.
    assert "columns: 5" in panel
    assert "font.pixelSize: 9" in panel
    # Pegar/flotar sólo existe en Cápsula y Retro: Caparazón siempre nace
    # pegada al filo, así que el toggle vive detrás del gate de cápsula.
    assert 'label: attachRow.attached ? "Pegada al borde" : "Pegada"' in panel
    assert "visible: ShellLayout.shellCapsule" in panel
    assert "ShellLayout.barAttachedToEdge" in panel
    assert "ShellLayout.dockAttachedToEdge" in panel
    assert "ShellLayout.setBarAttachedToEdge(!ShellLayout.barAttachedToEdge)" in panel
    assert "ShellLayout.setDockAttachedToEdge(!ShellLayout.dockAttachedToEdge)" in panel

    # Al soltar la pieza del filo se habilita el selector de aire (5/10/15);
    # pegado se queda en su sitio, atenuado y sin responder, para que la fila
    # no cambie de tamaño.
    assert "floatingGapRows" in panel
    assert "ShellLayout.floatingGapOptions" in panel
    assert "ShellLayout.setBarFloatingGap(parseInt(key, 10))" in panel
    assert "ShellLayout.setDockFloatingGap(parseInt(key, 10))" in panel
    assert "available: !attachRow.attached" in panel


def test_the_capsule_changes_only_bar_and_dock_geometry() -> None:
    bar = contents(BAR)
    dock = contents(DOCK)

    for contents_ in (bar, dock):
        assert "ShellLayout.shellCapsule" in contents_
        assert "ShellLayout.barAttachedToEdge" in contents_ or "ShellLayout.dockAttachedToEdge" in contents_
        assert "Theme.capsuleRadius" in contents_
        # La forma antigua (rt/rb) sigue viva para los estilos Caparazón.
        assert "property int rt:" in contents_
        assert "property int rb:" in contents_
    # El aire lo elige el usuario por elemento; cada pieza lee el suyo.
    assert "ShellLayout.barFloatingGap" in bar
    assert "ShellLayout.dockFloatingGap" in dock

    # Los menús y tarjetas no cambian de silueta con Cápsula: sólo su borde
    # de énfasis sigue la variante Borde/Liso.
    for menu in (contents(APP_MENU), contents(SECOND_MENU)):
        assert "shellCapsule" not in menu


def test_the_bar_floats_once_from_the_attached_edge_and_keeps_its_mask_at_the_edge() -> None:
    bar = contents(BAR)

    assert "readonly property bool capsule: ShellLayout.shellCapsule && !bar.marea" in bar
    # El aire sólo aplica a Cápsula y Retro: Caparazón siempre nace pegada
    # al filo. Marea conserva su barra transparente a todo lo ancho.
    assert "readonly property int capsuleGap: ShellLayout.shellCapsule && !bar.marea" in bar
    assert "&& !ShellLayout.barAttachedToEdge ? ShellLayout.barFloatingGap : 0" in bar

    # La ventana sólo crece en el eje corto; los márgenes laterales de la
    # barra no cambian. El frame es el que se separa del filo.
    assert "? Theme.barHeight + Theme.shadowPad + bar.capsuleGap" in bar
    assert ": Theme.barHeight + Theme.shadowPad + bar.capsuleGap)" in bar
    assert "bar.atLeft ? bar.capsuleGap : parent.width - bar.capsuleGap - width" in bar
    assert "? parent.height - bar.capsuleGap - height" in bar
    assert ": bar.capsuleGap)" in bar

    # La máscara recibe el aire y la reserva anclada lo suma.
    assert "floatGap: bar.capsuleGap" in bar
    assert "+ (bar.anchored ? bar.capsuleGap : 0)" in bar

    # En Modo Marea no hay cápsula visible ni aire extra.
    assert "bar.marea ? Math.round(Theme.barHeight * 1.5)" in bar


def test_the_dock_floats_once_from_the_attached_edge_and_keeps_its_mask_at_the_edge() -> None:
    dock = contents(DOCK)

    assert "readonly property bool capsule: ShellLayout.shellCapsule" in dock
    # El aire sólo aplica a Cápsula y Retro: Caparazón siempre nace pegada.
    assert "readonly property int capsuleGap: ShellLayout.shellCapsule" in dock
    assert "&& !ShellLayout.dockAttachedToEdge ? ShellLayout.dockFloatingGap : 0" in dock

    assert "implicitWidth: Theme.dockHeight + Theme.shadowPad + dock.capsuleGap" in dock
    assert "implicitHeight: Theme.dockHeight + Theme.shadowPad + dock.capsuleGap" in dock
    assert "floatGap: dock.capsuleGap" in dock
    assert "readonly property int edgeGap: dock.capsuleGap" in dock
    assert "frame.edgeGap - hideOffset" in dock
    assert "parent.height - frame.edgeGap - height + hideOffset" in dock
    assert "DockSmartHide.exclusiveZone(dock.dockPinned, dock.metrics)" in dock


def test_the_capsule_dock_keeps_its_height_and_tightens_only_the_sides() -> None:
    """El dock cápsula conserva el alto de siempre (los iconos de 44 px
    respiran 4 px arriba y abajo, como en Caparazón). Lo que se aprieta en
    Cápsula es el aire lateral: el rectángulo redondeado dejaba a la vista
    el shadowPad que el labio cóncavo disimulaba.
    """
    dock = contents(DOCK)

    # Sin alto cápsula: ventana, frame, recorte y escondite miden con el
    # alto de siempre en ambos estilos.
    assert "dockHeightCapsule" not in dock
    assert "dock.bodyHeight" not in dock
    assert dock.count("Theme.dockHeight") >= 5
    assert "dockThickness: Theme.dockHeight" in dock

    # El aire a lo largo del filo (los extremos del dock) se aprieta en
    # Cápsula: el frame ya no se extiende (lengthPad = 0) y el ancho
    # interno del contenido lleva el aire de los extremos (contentPad).
    assert "readonly property int lengthPad: dock.capsule ? 0 : Theme.shadowPad" in dock
    assert dock.count("2 * dock.lengthPad") >= 4
    assert "readonly property int contentPad: dock.capsule" in dock
    assert "2 * Theme.dockPadCapsule : 2 * Theme.padH + 16" in dock
    assert "dock.restContent + dock.contentPad" in dock
    assert "dock.contentLength + dock.contentPad" in dock
    # El grueso perpendicular al filo conserva el shadowPad de la sombra.
    assert "implicitWidth: Theme.dockHeight + Theme.shadowPad + dock.capsuleGap" in dock


def test_capsule_uses_all_four_convex_corners_in_both_surfaces() -> None:
    bar = contents(BAR)
    dock = contents(DOCK)

    # Cada silueta tiene una rama Cápsula con las cuatro esquinas convexas
    # usando el mismo radio (rc) y conserva la rama Caparazón cóncava.
    for contents_ in (bar, dock):
        assert "readonly property int rc: Theme.capsuleRadius" in contents_
        assert contents_.count("radiusX: capsule ? rc") >= 4 or contents_.count(
            "radiusX: glassPath.capsule ? glassPath.rc"
        ) >= 4
    assert 'shape: "capsula"' in contents(PANEL)


def test_capsule_drops_the_lip_compensation_from_the_content_margins() -> None:
    """Los extremos no arrastran la compensación del labio de Caparazón.

    El margen de los extremos de la barra descuenta el labio cóncavo
    (radiusTop) para que el contenido no flote sobre el vaciado. Cápsula no
    tiene labio: sus esquinas son convexas y el contenido debe quedar al
    padding de siempre, no 18 px más adentro.
    """
    bar = contents(BAR)

    assert "readonly property int edgeInset: bar.capsule ? 0 : Theme.radiusTop" in bar
    # El margen horizontal y los dos extremos de la barra vertical comparten
    # el inset: nada vuelve a sumar radiusTop a mano.
    assert "+ bar.edgeInset + Theme.padH" in bar
    assert bar.count("Theme.padH + bar.edgeInset") == 2
    assert "Theme.padH + Theme.radiusTop" not in bar


def test_capsule_shape_does_not_depend_on_the_color_palette() -> None:
    for path in (BAR, DOCK):
        surface = contents(path)
        assert "ThemeStyle" not in surface
    layout = contents(LAYOUT)
    capsule_block = layout[layout.index("readonly property bool shellCapsule"):]
    capsule_block = capsule_block.split("readonly property bool shellAccentBorder", 1)[0]
    assert "ThemeStyle" not in capsule_block
