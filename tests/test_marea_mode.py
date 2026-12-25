"""Contrato del Modo Marea: interruptor, posiciones guardadas y persistencia.

El Modo Marea vive en ShellLayout: al activarlo la barra pasa arriba y queda
anclada (nunca dinámica); el dock conserva su borde salvo que estuviera
arriba (reservado para la barra) y no puede elegirse arriba mientras el
modo está activo. Guarda posiciones y el ancho previo de la barra en
display.json para restaurarlos al desactivarlo o tras reiniciar la shell.
El ancho del dock no se guarda ni se fuerza: el dock lo deriva siempre de
su contenido. El interruptor sustituye a la tile "Captura" en Configs
rápidas sin borrar la lógica de captura.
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
    ):
        assert key in layout
    assert "property bool mareaActive: false" in layout.split("JsonAdapter {", 1)[1]
    assert "adapter.mareaActive === true" in layout
    assert "function applyMareaSwitch()" in layout
    # El ancho del dock es derivado (targetWidth); no se persiste ni se pisa.
    assert "savedDockWidth" not in layout
    assert "liveDockWidth" not in layout


def test_the_marea_mode_pins_the_bar_top_and_keeps_the_dock_movable() -> None:
    layout = contents(LAYOUT)
    shell = contents(SHELL)

    # La barra va siempre arriba en Modo Marea.
    assert 'root.mareaActive ? "top" : root.barPosition' in layout
    # El dock puede ir donde el usuario quiera salvo arriba (el borde es de
    # la barra); si estuviera arriba, se queda abajo hasta salir del modo.
    assert 'root.mareaActive && root.dockPosition === "top"' in layout
    assert '? "bottom"' in layout
    assert ": root.dockPosition" in layout
    # Y nadie puede fijarlo arriba por otra vía mientras el modo está activo.
    assert 'if (root.mareaActive && value === "top")' in layout
    assert "position: ShellLayout.effectiveBarPosition" in shell
    assert "position: ShellLayout.effectiveDockPosition" in shell


def test_the_marea_mode_forces_the_bar_anchored() -> None:
    layout = contents(LAYOUT)
    shell = contents(SHELL)
    panel = contents(REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml")

    # Una barra dinámica se escondería y el visualizador quedaría huérfano:
    # en Modo Marea la barra va siempre anclada; la preferencia del usuario
    # se conserva y vuelve al salir del modo.
    assert "readonly property bool effectiveBarAnchored" in layout
    assert "root.mareaActive ? true : root.barAnchored" in layout
    assert "anchored: ShellLayout.effectiveBarAnchored" in shell
    # La opción Dinámica queda deshabilitada mientras el modo está activo.
    assert "disabled: ShellLayout.mareaActive" in panel
    assert "disabled === true" in contents(
        REPOSITORY_ROOT / "modules" / "secondmenu" / "SegmentedChoice.qml")


def test_the_marea_transition_retracts_bar_and_dock_before_switching() -> None:
    layout = contents(LAYOUT)
    bar = contents(BAR)
    dock = contents(DOCK)

    assert "ShellLayout.mareaSwitching" in bar
    assert "&& !ShellLayout.mareaSwitching" in bar
    assert "property real reveal: 0" in dock
    assert "onMareaSwitchingChanged()" in dock
    assert "ShellLayout.mareaSwitching ? 0 : 1" in dock
    assert "ShellLayout.effectiveBarWidth" in bar


def test_the_dock_keeps_sizing_itself_from_its_content() -> None:
    dock = contents(DOCK)

    # Regresión: al salir de Modo Marea se forzaba dockWidth al ancho
    # guardado, que podía quedar obsoleto y hacer que el widget de música y
    # los iconos se salieran del dock. El dock sigue calculando targetWidth.
    assert "savedDockWidth" not in dock
    assert "liveDockWidth" not in dock
    assert "dock.dockWidth =" not in dock
    assert "readonly property int targetWidth" in dock
    assert "dockWidth = targetWidth;" in dock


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


def test_the_marea_visualizer_is_a_top_anchored_filled_wave() -> None:
    visualizer_path = REPOSITORY_ROOT / "modules" / "music" / "MareaVisualizer.qml"
    spectrum = contents(REPOSITORY_ROOT / "modules" / "music" / "Spectrum.qml")
    visualizer = contents(visualizer_path)

    assert visualizer_path.is_file()
    assert "readonly property real minHeight: Theme.barHeight" in visualizer
    assert "Math.round(Theme.barHeight * 1.5)" in visualizer
    assert "readonly property int waveBars: 96" in visualizer
    assert "barCount: root.waveBars" in visualizer
    assert "MprisPlayer" in visualizer
    assert "isPlaying" in visualizer
    assert "mareaStyle: true" in visualizer
    assert "mareaMinHeight: root.minHeight" in visualizer
    assert "mareaMaxHeight: root.maxHeight" in visualizer
    assert "mareaColor: Theme.m3Surface" in visualizer
    assert "mareaEdgeColor: Theme.m3Primary" in visualizer
    assert "mareaEdgeWidth: 2" in visualizer
    assert "mareaGlowWidth: 4" in visualizer
    assert "mareaGlowOpacity: 0.12" in visualizer

    # Una sola capa: el interruptor de dos capas se retiró y ya no hay
    # Canvas (el Shape con CurveRenderer rinde mejor y no cuesta CPU).
    assert "mareaSecondLayer" not in spectrum
    assert "secondLayer" not in visualizer
    assert "Canvas" not in spectrum

    # Una sola figura Shape: relleno con degradado vertical (el color de
    # fondo del estilo hasta la mitad de la altura de la barra y de ahí al
    # color de énfasis), sin trazo para que el antialiasing de la curva no
    # deje píxeles blancos al moverse la ola.
    assert "property bool mareaStyle: false" in spectrum
    assert "property real mareaMinHeight: Theme.barHeight" in spectrum
    assert "property real mareaMaxHeight: Math.round(Theme.barHeight * 1.5)" in spectrum
    assert "property color mareaColor: Theme.m3Surface" in spectrum
    assert "property color mareaEdgeColor: Theme.m3Primary" in spectrum
    assert "property real mareaEdgeWidth: 2" in spectrum
    assert "property real mareaGlowWidth: 4" in spectrum
    assert "property real mareaGlowOpacity: 0.12" in spectrum
    assert "id: mareaShape" in spectrum
    assert "property string mareaEffect: \"ola\"" in spectrum
    assert "property string effect: \"ola\"" in visualizer
    assert "property color mareaTertiaryColor: Theme.m3Tertiary" in spectrum
    assert "mareaTertiaryColor: Theme.m3Tertiary" in visualizer
    assert "mareaEffect: root.effect" in visualizer
    assert "# tres Shapes de Marea (degradado, relleno plano, borde)" not in spectrum
    assert spectrum.count("preferredRendererType: Shape.CurveRenderer") == 9
    # El relleno es un LinearGradient vertical: fondo del estilo hasta la
    # mitad de la barra y después hacia el color de énfasis.
    assert "fillGradient: LinearGradient" in spectrum
    assert "GradientStop { position: 0; color: root.mareaColor }" in spectrum
    assert "(Theme.barHeight * 0.5) / root.height" in spectrum
    assert 'root.mareaEffect === "bajamar"' in spectrum
    assert "Math.min(1, Theme.barHeight / root.height)" in spectrum
    assert "color: root.mareaEdgeColor" in spectrum
    assert 'strokeColor: "transparent"' in spectrum
    assert "mareaEdgeEndColor" not in spectrum
    assert "mareaEdgeEndColor" not in visualizer

    # Efectos base "ola", "bajamar" y "pulso": relleno con degradado
    # vertical sin trazo; partir el trazo en tramos dejaba juntas visibles.
    marea_block = spectrum[spectrum.index("id: mareaShape"):]
    marea_block = marea_block[:marea_block.index("id: mareaBicolorShape")]
    assert marea_block.count("ShapePath {") == 1
    assert marea_block.count("PathPolyline") == 1
    assert "strokeColor: root.mareaEdgeColor" not in marea_block
    assert "strokeWidth" not in marea_block
    assert "capStyle" not in marea_block
    assert "joinStyle" not in marea_block
    assert "mareaGlowOpacity" not in marea_block
    for key in ('"ola"', '"bajamar"', '"pulso"'):
        assert f'root.mareaEffect === {key}' in marea_block

    # "Marea bicolor": fondo del estilo y degradado primario -> terciario.
    assert "id: mareaBicolorShape" in spectrum
    bicolor_block = spectrum[spectrum.index("id: mareaBicolorShape"):]
    bicolor_block = bicolor_block[:bicolor_block.index("id: mareaPulseHaloShape")]
    assert 'visible: root.mareaStyle && root.mareaEffect === "bicolor"' in bicolor_block
    assert "color: root.mareaEdgeColor" in bicolor_block
    assert "color: root.mareaTertiaryColor" in bicolor_block
    assert "path: root.mareaFillPath" in bicolor_block

    # "Pulso de golpe": halo y cresta que crecen con mareaBeat.
    assert "property real mareaBeat: 0" in spectrum
    assert "const bassRise = bassTarget - root.mareaBass;" in spectrum
    assert "if (bassTarget > 0.42 && bassRise > 0.08 && root.mareaBeat < 0.35)" in spectrum
    assert "root.mareaBeat = 1;" in spectrum
    assert "root.mareaBeat = Math.max(0, root.mareaBeat - dt * 2.8);" in spectrum
    assert "const beatAmp = root.mareaEffect === \"pulso\"" in spectrum
    assert "? 1 + 0.28 * root.mareaBeat : 1;" in spectrum
    assert "* (0.42 + 0.58 * root.mareaPulse) * beatAmp;" in spectrum
    assert "id: mareaPulseHaloShape" in spectrum
    assert "id: mareaPulseEdgeShape" in spectrum
    pulse_halo = spectrum[spectrum.index("id: mareaPulseHaloShape"):]
    pulse_halo = pulse_halo[:pulse_halo.index("id: mareaPulseEdgeShape")]
    assert 'visible: root.mareaStyle && root.mareaEffect === "pulso"' in pulse_halo
    assert "opacity: 0.16 + 0.60 * root.mareaBeat" in pulse_halo
    assert "strokeWidth: root.mareaGlowWidth + 5 * root.mareaBeat" in pulse_halo
    pulse_edge = spectrum[spectrum.index("id: mareaPulseEdgeShape"):]
    pulse_edge = pulse_edge[:pulse_edge.index("id: mareaSolidShape")]
    assert "strokeWidth: root.mareaEdgeWidth + 1.8 * root.mareaBeat" in pulse_edge
    assert "path: root.mareaStrokePath" in pulse_edge

    # "Orilla" y "Orilla con halo": relleno plano sin degradado, trazo de
    # énfasis y halo suave opcional.
    assert "id: mareaSolidShape" in spectrum
    assert "id: mareaHaloShape" in spectrum
    assert "id: mareaEdgeShape" in spectrum
    solid_block = spectrum[spectrum.index("id: mareaSolidShape"):]
    solid_block = solid_block[:solid_block.index("id: mareaHaloShape")]
    assert "fillColor: root.mareaColor" in solid_block
    assert "fillGradient" not in solid_block
    assert "path: root.mareaFillPath" in solid_block
    assert 'root.mareaEffect === "orilla"' in solid_block
    assert 'root.mareaEffect === "halo"' in solid_block
    halo_block = spectrum[spectrum.index("id: mareaHaloShape"):]
    halo_block = halo_block[:halo_block.index("id: mareaEdgeShape")]
    assert 'visible: root.mareaStyle && root.mareaEffect === "halo"' in halo_block
    assert "Math.min(0.55, root.mareaGlowOpacity * 2.5)" in halo_block
    assert "strokeWidth: root.mareaGlowWidth * 2" in halo_block
    edge_block = spectrum[spectrum.index("id: mareaEdgeShape"):]
    edge_block = edge_block[:edge_block.index("Rectangle {")]
    assert "strokeColor: root.mareaEdgeColor" in edge_block
    assert "strokeWidth: root.mareaEdgeWidth" in edge_block
    assert "path: root.mareaStrokePath" in edge_block
    assert 'root.mareaEffect === "orilla"' in edge_block
    assert 'root.mareaEffect === "halo"' in edge_block

    # "Rompeolas": barra recta sólida de fondo del estilo y Oleaje en el
    # espacio restante, con degradado horizontal primario -> terciario.
    assert "id: mareaStraightBar" in spectrum
    assert "id: mareaStraightBarEdge" in spectrum
    assert "id: mareaStraightBarShadow" in spectrum
    assert "id: mareaDiqueWaveShape" in spectrum
    assert "id: mareaDiqueEdgeShape" in spectrum
    bar_block = spectrum[spectrum.index("id: mareaStraightBar"):]
    bar_block = bar_block[:bar_block.index("id: mareaShape")]
    assert 'visible: root.mareaStyle && root.mareaEffect === "rompeolas"' in bar_block
    assert "color: root.mareaColor" in bar_block
    assert "Math.round(root.mareaMinHeight)" in bar_block
    # Un filo tenue y una sombra corta separan la barra recta del Oleaje.
    assert "y: Math.max(0, mareaStraightBar.height - 1)" in bar_block
    assert "height: 1" in bar_block
    assert "0.38)" in bar_block
    assert "y: mareaStraightBar.height" in bar_block
    assert "Math.min(6, root.height - mareaStraightBar.height)" in bar_block
    assert "Gradient {" in bar_block
    assert "Qt.rgba(0, 0, 0, 0.24)" in bar_block
    assert "Qt.rgba(0, 0, 0, 0)" in bar_block
    assert "readonly property list<point> mareaDiqueFillPath" in spectrum
    assert "path.push(Qt.point(-4, barH));" in spectrum
    assert "Math.max(barH, Math.min(h, curve[i].y))" in spectrum
    dique_block = spectrum[spectrum.index("id: mareaDiqueWaveShape"):]
    dique_block = dique_block[:dique_block.index("id: mareaDiqueEdgeShape")]
    assert "x1: 0; y1: 0" in dique_block
    assert "x2: root.width; y2: 0" in dique_block
    assert "color: root.mareaEdgeColor" in dique_block
    assert "color: root.mareaTertiaryColor" in dique_block
    assert "path: root.mareaDiqueFillPath" in dique_block
    dique_edge = spectrum[spectrum.index("id: mareaDiqueEdgeShape"):]
    dique_edge = dique_edge[:dique_edge.index("// ── Modo onda")]
    assert 'visible: root.mareaStyle && root.mareaEffect === "rompeolas"' in dique_edge
    assert "Qt.lighter(root.mareaEdgeColor, 1.30)" in dique_edge
    assert "path: root.mareaStrokePath" in dique_edge

    for chunked in ("mareaChunks", "mareaSegment", "mareaEdgeMix", "mareaBand"):
        assert chunked not in spectrum
    assert "readonly property var mareaPoints" in spectrum
    assert "readonly property list<point> mareaStrokePath" in spectrum

    # Muestreo denso proporcional al ancho (un punto cada ~4 px) con cuatro
    # frecuencias para que no se repita y se vean más ondas. Antes 64 puntos
    # dejaban apenas 3 muestras por ciclo de la frecuencia más alta y el
    # borde salía facetado; la x queda fraccionaria para que el trazo no
    # baile entre píxeles enteros.
    assert "function mareaControlPoints()" in spectrum
    assert "Math.max(192, Math.min(640, Math.round(w / 4)))" in spectrum
    assert "for (let i = 0; i < count; ++i)" in spectrum
    assert "const t = i / (count - 1);" in spectrum
    assert "x: -4 + (w + 8) * t," in spectrum
    assert "Math.PI * 4 * t + phase" in spectrum
    assert "Math.PI * 7 * t - phase * 1.31 + 0.9" in spectrum
    assert "Math.PI * 13 * t + phase * 0.73 + 1.7" in spectrum
    assert "Math.PI * 19 * t - phase * 1.9 + 3.4" in spectrum
    assert "Math.round(-4 + (w + 8) * t)" not in spectrum
    assert "function mareaCurve(pts)" not in spectrum
    assert "const steps = 3;" not in spectrum
    assert "readonly property var mareaPoints: root.mareaControlPoints()" in spectrum
    assert "path.push(Qt.point(-4, -1));" in spectrum

    # El relleno se traslapa a los lados y unos píxeles por debajo de la
    # curva para que el borde curvo no deje rendijas. Sin trazo, blur,
    # MultiEffect ni sombras: el antialiasing quedaba en la propia curva.
    assert "const underlap = Math.max(lineW, root.mareaGlowWidth) * 0.5 + 1;" in spectrum
    assert "curve[i].y + underlap" in spectrum
    assert "path.push(Qt.point(-4, -1));" in spectrum
    for forbidden in ("MultiEffect", "DropShadow", "layer.enabled", "blur"):
        assert forbidden not in spectrum

    # Graves suben la amplitud; agudos aceleran la fase, con suavizado.
    assert "property real mareaPhase: 0" in spectrum
    assert "property real mareaBass: 0" in spectrum
    assert "property real mareaTreble: 0" in spectrum
    assert "function tickMarea()" in spectrum
    assert "root.mareaBass +=" in spectrum
    assert "root.mareaTreble +=" in spectrum
    assert "const speed = 1.0 + root.mareaTreble * 2.4;" in spectrum
    assert "visible: root.mareaStyle" in spectrum
    assert "&& !root.mareaStyle && root.hasActivity" in spectrum


def test_the_marea_visualizer_only_runs_while_the_mode_is_active() -> None:
    bar = contents(BAR)

    assert 'import "../music"' in bar
    assert "id: mareaVisualizer" in bar
    assert "active: bar.marea && bar.shown" in bar
    assert "MareaVisualizer {" in bar
    assert "bar.marea ? Math.round(Theme.barHeight * 1.5)" in bar


def test_the_shared_sampler_restarts_if_it_dies_with_clients() -> None:
    feed = contents(REPOSITORY_ROOT / "theme" / "SpectrumFeed.qml")

    # Al recargar la shell, el pkill de la instancia anterior puede matar al
    # sampler recién lanzado; si hay clientes debe relanzarse solo para que
    # los visualizadores no se queden congelados.
    assert "onExited:" in feed
    assert "if (root.clients > 0 && !rearmTimer.running)" in feed
    assert "rearmTimer.restart();" in feed



def test_marea_mode_has_a_persistent_visual_effect_selector() -> None:
    layout = contents(LAYOUT)
    adapter = layout.split("JsonAdapter {", 1)[1]
    bar = contents(BAR)
    panel = contents(REPOSITORY_ROOT / "modules" / "secondmenu" / "DesignPanel.qml")

    # El efecto se elige entre los siete nombres temáticos y se guarda en
    # display.json junto al resto del Modo Marea. Las claves viejas
    # actual/bajo/borde se migran al leerlas.
    assert layout.count('property string mareaEffect: "ola"') == 2
    assert 'property string mareaEffect: "ola"' in adapter
    assert "function validMareaEffect(value)" in layout
    assert 'value === "ola" || value === "bajamar"' in layout
    assert '|| value === "orilla" || value === "bicolor"' in layout
    assert '|| value === "pulso" || value === "halo"' in layout
    assert '|| value === "rompeolas"' in layout
    assert "function canonicalMareaEffect(value)" in layout
    assert "if (value === \"bajo\")" in layout
    assert 'return "bajamar";' in layout
    assert "if (value === \"borde\")" in layout
    assert 'return "orilla";' in layout
    assert "function setMareaEffect(value)" in layout
    assert "onMareaEffectChanged: if (!root.syncing) root.save()" in layout
    assert '\\"mareaEffect\\":\\"' in layout
    assert 'root.mareaEffect = root.canonicalMareaEffect(adapter.mareaEffect)' in layout

    # El selector vive en Diseño, junto al visualizador de fondo, y el
    # visualizador de Modo Marea recibe el efecto elegido. Con siete
    # opciones usa el desplegable compacto que abre hacia arriba.
    for key in ('key: "ola"', 'key: "bajamar"', 'key: "orilla"',
                'key: "halo"', 'key: "bicolor"', 'key: "pulso"',
                'key: "rompeolas"'):
        assert key in panel
    for label in ('label: "Ola"', 'label: "Bajamar"', 'label: "Cresta"',
                  'label: "Cresta con halo"', 'label: "Marea bicolor"',
                  'label: "Pulso de golpe"', 'label: "Rompeolas"'):
        assert label in panel
    for old in ("Actual", "Degradado bajo", 'label: "Borde"',
                'label: "Orilla"', 'label: "Orilla con halo"'):
        assert old not in panel
    assert 'text: "Efecto Marea"' in panel
    selector = panel[panel.index('text: "Efecto Marea"'):]
    selector = selector[:selector.index('// Columna derecha')]
    assert "DropdownChoice {" in selector
    assert "compact: true" in selector
    assert "opensUpward: true" in selector
    assert "visibleRows: root.mareaEffectRows.length" in selector
    assert "options: root.mareaEffectRows" in selector
    assert "value: ShellLayout.mareaEffect" in selector
    assert "ShellLayout.setMareaEffect(key)" in selector
    assert "SegmentedChoice {" not in selector
    assert "effect: ShellLayout.mareaEffect" in bar
