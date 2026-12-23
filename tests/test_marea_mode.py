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

    # El relleno nace de y=0 (borde superior) y la curva marca el borde
    # inferior entre el mínimo y el máximo, también en silencio. Las olas
    # son más estrechas (96 bandas), los niveles se realzan y el borde
    # inferior lleva un trazo de énfasis suavizado.
    assert "property bool mareaStyle: false" in spectrum
    assert "property real mareaMinHeight: Theme.barHeight" in spectrum
    assert "property real mareaMaxHeight: Math.round(Theme.barHeight * 1.5)" in spectrum
    assert "property color mareaColor: Theme.m3Surface" in spectrum
    assert "property color mareaEdgeColor: Theme.m3Primary" in spectrum
    assert "property real mareaEdgeWidth: 2" in spectrum
    assert "property real mareaGain: 1.35" in spectrum
    assert "property real mareaGamma: 0.65" in spectrum
    assert "readonly property list<point> mareaEdge:" in spectrum
    assert "readonly property list<point> mareaFill:" in spectrum
    assert "pts.push(Qt.point(0, 0));" in spectrum
    assert "minY + v * (maxY - minY)" in spectrum
    assert "Math.pow(Math.min(1, v * root.mareaGain)," in spectrum
    assert "SpectrumMath.smoothCurve(levels, 8)" in spectrum
    assert "fillColor: root.mareaColor" in spectrum
    assert "fillColor: \"transparent\"" in spectrum
    assert "strokeColor: root.mareaEdgeColor" in spectrum
    assert "strokeWidth: root.mareaEdgeWidth" in spectrum
    assert "capStyle: ShapePath.RoundCap" in spectrum
    assert "joinStyle: ShapePath.RoundJoin" in spectrum
    assert "antialiasing: true" in spectrum
    assert "smooth: true" in spectrum
    # Las curvas se pintan con el renderizador con antialiasing: el trazo
    # de énfasis no sale escalonado.
    assert spectrum.count("preferredRendererType: Shape.CurveRenderer") == 2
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
