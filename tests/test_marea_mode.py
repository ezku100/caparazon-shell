"""Contrato del Modo Marea: interruptor, posiciones guardadas y persistencia.

El Modo Marea vive en ShellLayout: al activarlo la barra pasa arriba y el dock
abajo sin tocar sus preferencias de posición, y guarda posiciones y el ancho
previo de la barra en display.json para restaurarlos al desactivarlo o tras
reiniciar la shell. El ancho del dock no se guarda ni se fuerza: el dock lo
deriva siempre de su contenido. El interruptor sustituye a la tile "Captura"
en Configs rápidas sin borrar la lógica de captura.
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

    # Una sola figura Shape: relleno opaco con solape lateral y bajo la
    # línea, brillo ancho tenue y línea continua de 2 px con trazo nativo.
    assert "property bool mareaStyle: false" in spectrum
    assert "property real mareaMinHeight: Theme.barHeight" in spectrum
    assert "property real mareaMaxHeight: Math.round(Theme.barHeight * 1.5)" in spectrum
    assert "property color mareaColor: Theme.m3Surface" in spectrum
    assert "property color mareaEdgeColor: Theme.m3Primary" in spectrum
    assert "property real mareaEdgeWidth: 2" in spectrum
    assert "property real mareaGlowWidth: 4" in spectrum
    assert "property real mareaGlowOpacity: 0.12" in spectrum
    assert "id: mareaShape" in spectrum
    assert spectrum.count("preferredRendererType: Shape.CurveRenderer") == 1
    assert "fillColor: root.mareaColor" in spectrum
    assert 'strokeColor: "transparent"' in spectrum
    assert "mareaEdgeEndColor" not in spectrum
    assert "mareaEdgeEndColor" not in visualizer

    # La línea y su brillo son trazos nativos continuos: un solo
    # PathPolyline cada uno. Partirlos en tramos para un degradado dejaba
    # juntas visibles y se desgarraba al moverse.
    marea_block = spectrum[spectrum.index("id: mareaShape"):]
    marea_block = marea_block[:marea_block.index("// ── Modo onda")]
    assert marea_block.count("ShapePath {") == 3
    assert marea_block.count("PathPolyline") == 3
    assert "strokeColor: root.mareaEdgeColor" in marea_block
    assert "strokeWidth: root.mareaEdgeWidth" in marea_block
    assert "strokeWidth: root.mareaGlowWidth" in marea_block
    assert marea_block.count("capStyle: ShapePath.RoundCap") == 2
    assert marea_block.count("joinStyle: ShapePath.RoundJoin") == 2
    assert "fillGradient" not in marea_block
    for chunked in ("mareaChunks", "mareaSegment", "mareaEdgeMix", "mareaBand"):
        assert chunked not in spectrum
    assert "readonly property var mareaPoints" in spectrum
    assert "readonly property list<point> mareaStrokePath" in spectrum

    # 64 puntos de control con tres frecuencias para que no se repita. La
    # curva se suaviza con Catmull-Rom (3 tramos por segmento) para que no
    # se vean esquinas de polilínea; la x se redondea a píxel entero y la y
    # queda fraccionaria para que la ola se mueva fluida a 30 fps.
    assert "function mareaControlPoints()" in spectrum
    assert "for (let i = 0; i < 64; ++i)" in spectrum
    assert "Math.PI * 5 * t + phase" in spectrum
    assert "Math.PI * 8 * t - phase * 1.37 + 0.9" in spectrum
    assert "Math.PI * 12 * t + phase * 0.71 + 1.7" in spectrum
    assert "Math.round(-4 + (w + 8) * t)" in spectrum
    assert "function mareaCurve(pts)" in spectrum
    assert "const steps = 3;" in spectrum
    assert "path.push(Qt.point(-4, -1));" in spectrum

    # El relleno se traslapa 4 px a cada lado y pasa por debajo de la línea
    # y de su brillo: el trazo se apoya en el relleno opaco y su
    # antialiasing no se mezcla con el fondo claro (eso dejaba píxeles
    # blanquecinos entre el borde y el fondo). Sin blur, MultiEffect ni
    # sombras.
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
    assert "const speed = 0.85 + root.mareaTreble * 1.85;" in spectrum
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
