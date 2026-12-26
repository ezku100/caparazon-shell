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


def test_the_marea_visualizer_is_a_top_anchored_gpu_wave() -> None:
    visualizer_path = REPOSITORY_ROOT / "modules" / "music" / "MareaVisualizer.qml"
    spectrum = contents(REPOSITORY_ROOT / "modules" / "music" / "Spectrum.qml")
    frag = contents(REPOSITORY_ROOT / "modules" / "music" / "spectrum.frag")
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

    # Una sola capa GPU: sin Canvas ni Shapes por frame.
    assert "mareaSecondLayer" not in spectrum
    assert "secondLayer" not in visualizer
    assert "Canvas" not in spectrum
    assert "Shape {" not in spectrum
    assert "PathPolyline" not in spectrum
    assert "LinearGradient" not in spectrum

    # API de Marea conservada y expuesta al shader.
    assert "property bool mareaStyle: false" in spectrum
    assert "property real mareaMinHeight: Theme.barHeight" in spectrum
    assert "property real mareaMaxHeight: Math.round(Theme.barHeight * 1.5)" in spectrum
    assert "property color mareaColor: Theme.m3Surface" in spectrum
    assert "property color mareaEdgeColor: Theme.m3Primary" in spectrum
    assert "property real mareaEdgeWidth: 2" in spectrum
    assert "property real mareaGlowWidth: 4" in spectrum
    assert "property real mareaGlowOpacity: 0.12" in spectrum
    assert 'property string mareaEffect: "ola"' in spectrum
    assert "property string effect: \"ola\"" in visualizer
    assert "property color mareaTertiaryColor: Theme.m3Tertiary" in spectrum
    assert "mareaTertiaryColor: Theme.m3Tertiary" in visualizer
    assert "mareaEffect: root.effect" in visualizer

    # Todo el dibujo (barras, ondas, sólidas, Marea y laterales) es GPU.
    assert "ShaderEffect {" in spectrum
    assert "LevelsTexture {" in spectrum
    assert 'vertexShader: "spectrum.vert.qsb"' in spectrum
    assert 'fragmentShader: "spectrum.frag.qsb"' in spectrum
    assert "property int uMode: root.mareaStyle ? 3" in spectrum
    assert "property var uData: spectrumTexture.texture" in spectrum
    assert "running: root.active && root.visible" in spectrum

    # Siete efectos de Marea resueltos por píxel en spectrum.frag.
    for fn in ("drawBars", "drawWaves", "drawSolid", "mareaCurve",
               "strokeOver", "drawMarea", "drawSide"):
        assert f"vec4 {fn}(" in frag or f"float {fn}(" in frag, fn
    assert "if (uMode == 3)" in frag
    assert "acc = drawMarea(pc);" in frag
    assert "acc = drawSide(pc);" in frag
    assert "acc = drawSolid(pc);" in frag
    assert "acc = drawWaves(pc);" in frag
    assert "acc = drawBars(pc);" in frag
    # Sombras del degradado y composición over.
    assert "float underlap = max(uEdgeW, uGlowW) * 0.5 + 1.0;" in frag
    assert "uEffect == 6" in frag          # Rompeolas
    assert "uEffect == 5" in frag          # Pulso de golpe
    assert "uEffect == 4" in frag          # Marea bicolor
    assert "uEffect == 3" in frag          # Cresta con halo
    assert "uEffect == 2" in frag          # Cresta
    assert "uEffect == 1" in frag          # Bajamar
    assert "uEffect == 5 ? 1.0 + 0.28 * uBeat : 1.0;" in frag
    assert "float haloA = 0.16 + 0.60 * uBeat;" in frag
    assert "min(0.55, uGlowOp * 2.5)" in frag
    assert "vec3 lightEdge = min(edgeCol * 1.30, vec3(1.0));" in frag
    assert "fragColor = acc * qt_Opacity;" in frag

    # Graves suben la amplitud; agudos aceleran la fase y el pulso se suaviza.
    assert "property real mareaPhase: 0" in spectrum
    assert "property real mareaBass: 0" in spectrum
    assert "property real mareaTreble: 0" in spectrum
    assert "property real mareaBeat: 0" in spectrum
    assert "function tickMarea()" in spectrum
    assert "root.mareaBass +=" in spectrum
    assert "root.mareaTreble +=" in spectrum
    assert "const bassRise = bassTarget - root.mareaBass;" in spectrum
    assert "if (bassTarget > 0.42 && bassRise > 0.08 && root.mareaBeat < 0.35)" in spectrum
    assert "root.mareaBeat = 1;" in spectrum
    assert "root.mareaBeat = Math.max(0, root.mareaBeat - dt * 2.8);" in spectrum
    assert "const speed = 1.0 + root.mareaTreble * 2.4;" in spectrum
    assert "root.mareaPhase += dt * speed;" in spectrum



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
