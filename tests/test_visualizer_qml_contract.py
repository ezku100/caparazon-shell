"""Contrato estático del port del visualizador de Ryoku a Caparazón Shell.

Comprueba sin levantar la shell que los 16 estilos, los shaders, todos los
ajustes de SpectrumField/AuraField/VisualizerOptions, la colocación sin
recortes, la fuente de audio compartida, la persistencia y la UI están
cableados; y que el código adaptado (GPL-3.0) no arrastra singletons de Ryoku,
colores fijos ni QtQuick.Controls.
"""

from __future__ import annotations

import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
MUSIC = REPOSITORY_ROOT / "modules" / "music"
ENGINE = MUSIC / "visualizer"
VISUALIZER = MUSIC / "DesktopVisualizer.qml"
SETTINGS = MUSIC / "MusicSettings.qml"
VIEW = ENGINE / "VisualizerView.qml"
MOTION = ENGINE / "VisualizerMotion.qml"
AURA_MOTION = ENGINE / "VisualizerAuraMotion.qml"
FEED = ENGINE / "VisualizerFeed.qml"
FIELD = ENGINE / "SpectrumField.qml"
AURA_FIELD = ENGINE / "AuraField.qml"
VIZ_ITEM = ENGINE / "VizItem.qml"
HEX_FIELD = ENGINE / "VizHexField.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"
CATALOG = ENGINE / "lib" / "viz.js"
DOC = REPOSITORY_ROOT / "docs" / "visualizer-ryoku.md"
STYLE_REFS = REPOSITORY_ROOT / "docs" / "style-references.md"
HEX_COLOR = re.compile(r"#[0-9a-fA-F]{3,8}\b")

CORE_KEYS = [
    "shape", "bars", "thickness", "bloom", "reflection", "idleWave", "mirror",
    "segments", "gain", "smoothing", "peaks", "spin", "x", "y", "w", "h",
    "grow", "angle", "tiltX", "tiltY", "color", "color2", "gradient", "fps",
    "adaptive",
]

AURA_KEYS = [
    "auraEdges", "auraDepth", "auraSpan", "auraTaper", "auraCornerRadius",
    "auraJoin", "auraCornerBlend", "auraFlow", "auraMaterial", "auraShape",
    "auraEffect", "auraEffectStrength", "auraColorMode", "auraColorSpeed",
    "auraColor2", "auraColor3", "auraOpacity", "auraBodyOpacity",
    "auraCrestStrength", "auraGlow", "auraGlowSpread", "auraAudioRange",
    "auraThickness", "auraDetail", "auraBassDrive", "auraTrebleDrive",
    "auraTransient", "auraBeatGlow", "auraCompression", "auraMotionSpeed",
    "auraIdleMotion", "auraAttack", "auraRelease", "auraProfile",
    "auraAccent", "auraSensitivity",
]

ALL_KEYS = ["style"] + CORE_KEYS + AURA_KEYS

AURA_SLIDER_KEYS = [
    "auraDepth", "auraThickness", "auraSpan", "auraTaper", "auraCornerRadius",
    "auraCornerBlend", "auraEffectStrength", "auraColorSpeed", "auraOpacity",
    "auraBodyOpacity", "auraCrestStrength", "auraGlow", "auraGlowSpread",
    "auraAudioRange", "auraDetail", "auraBassDrive", "auraTrebleDrive",
    "auraTransient", "auraBeatGlow", "auraCompression", "auraSensitivity",
    "auraMotionSpeed", "auraIdleMotion", "auraAttack", "auraRelease",
    "auraAccent",
]

AURA_ENUM_KEYS = [
    "auraShape", "auraMaterial", "auraEffect", "auraColorMode", "auraJoin",
    "auraFlow", "auraProfile",
]


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def viz_name(key: str) -> str:
    return "viz" + key[0].upper() + key[1:]


def test_the_16_styles_live_in_the_engine_and_shaders() -> None:
    catalog = contents(CATALOG)
    field = contents(FIELD)
    audio_field = contents(AURA_FIELD)
    view = contents(VIEW)
    shader = contents(ENGINE / "shaders" / "spectrum.frag")
    aura_shader = contents(ENGINE / "shaders" / "aura.frag")

    expected = ["bars", "split", "dots", "segments", "wave", "ribbon",
                "curtain", "line", "helix", "sparks", "frame", "radial",
                "orb", "spiral", "petals", "aura"]
    for key in expected:
        assert f'key: "{key}"' in catalog
    # SpectrumField conoce los 15 estilos del shader SDF; aura va aparte.
    for key in expected[:-1]:
        assert f'"{key}"' in field
    assert "styles: [\"bars\", \"split\", \"dots\", \"segments\", \"wave\"," in field
    assert "shaders/spectrum.frag.qsb" in field
    assert "shaders/aura.frag.qsb" in audio_field
    assert "readonly property bool aura: root.style === \"aura\"" in view
    assert "SpectrumField {" in view and "AuraField {" in view

    assert "#version 440" in shader
    assert "st == 0 || st == 1" in shader
    assert "st == 13" in shader
    for token in ("layout(location = 0) out vec4 fragColor",
                  "mat4 lv0", "vec4 c0", "float style",
                  "float posMode", "float reflectPx", "float pad",
                  "float glowPx", "float peakOn", "float spinRad"):
        assert token in shader
    assert "layout(std140, binding = 0) uniform buf" in aura_shader
    for token in ("vec4 edges", "vec4 depths", "vec4 geometry",
                  "vec4 material", "vec4 appearance", "vec4 response",
                  "vec4 effects", "vec4 topology", "vec4 motion",
                  "vec4 activity", "vec4 bandsA", "vec4 peaksC",
                  "vec4 primaryColor", "vec4 secondaryColor",
                  "vec4 tertiaryColor"):
        assert token in aura_shader
    assert (ENGINE / "shaders" / "spectrum.frag.qsb").stat().st_size > 1000
    assert (ENGINE / "shaders" / "aura.frag.qsb").stat().st_size > 1000


def test_every_setting_is_persisted_and_passed_to_the_engine() -> None:
    settings = contents(SETTINGS)
    root_part, adapter_part = settings.split("JsonAdapter {", 1)
    save_part = settings.split("function save()", 1)[1].split("Process {", 1)[0]
    config_part = settings.split("desktopVisualizerConfig: ({", 1)[1].split(
        "})", 1)[0]
    item = contents(VIZ_ITEM)
    view = contents(VIEW)
    motion = contents(MOTION)
    aura_motion = contents(AURA_MOTION)

    assert "property bool desktopVisualizer: false" in settings
    assert 'property string desktopVisualizerStyle: "bars"' in settings

    for key in CORE_KEYS + AURA_KEYS:
        name = viz_name(key)
        pattern = re.compile(rf"property\s+(?:bool|int|real|string)\s+{name}\b")
        assert pattern.search(root_part), f"falta la propiedad root {name}"
        assert pattern.search(adapter_part), f"falta la propiedad adapter {name}"
        assert f"adapter.{name} = root.{name};" in save_part, (
            f"no se guarda {name}"
        )
        if key == "auraEdges":
            assert '"auraEdges": Viz.edgesFromString(root.vizAuraEdges)' in config_part
        else:
            assert f'"{key}": root.{name}' in config_part, (
                f"no se pasa {key} al motor"
            )
        assert f'item.val("{key}"' in item, f"VizItem no lee {key}"
    assert '"style": root.desktopVisualizerStyle' in config_part
    # Cada ajuste del shader/View se cablea a la propiedad normalizada.
    for key in ("shape", "thickness", "bloom", "reflection", "segments",
                "grow", "angle", "tiltX", "tiltY", "x", "y", "w", "h",
                "fps", "adaptive"):
        assert f"root.cfg.{key}" in view, f"VisualizerView no pasa {key}"
    for key in ("idleWave", "mirror", "peaks", "spin"):
        assert (f"motion.cfg.{key}" in motion
                or f"motion.cfg.{key}" in aura_motion
                or f"root.cfg.{key}" in view), f"falta el cableado de {key}"
    for key in AURA_KEYS:
        if key in ("auraProfile", "auraAccent", "auraMotionSpeed",
                   "auraIdleMotion", "auraAttack", "auraRelease"):
            assert f"motion.cfg.{key}" in aura_motion, f"AuraMotion no lee {key}"
        elif key in ("auraColor2", "auraColor3"):
            raw = "raw" + key[0].upper() + key[1:]
            assert raw in view and raw in item, f"falta la tríada {key}"
        else:
            assert f"root.cfg.{key}" in view, f"VisualizerView no pasa {key}"


def test_setters_validate_and_clamp_like_ryoku() -> None:
    settings = contents(SETTINGS)

    setter = settings.split("function setVizSetting(key, value)", 1)[1].split(
        "function setVizColor(hex)", 1)[0]
    for key in CORE_KEYS + AURA_KEYS:
        if key in ("style", "x", "y", "w", "h"):
            continue
        assert f'case "{key}":' in setter, f"setVizSetting no valida {key}"
    assert "Viz.clampBars" in setter
    assert "Viz.clampThickness" in setter
    assert "Viz.clampBloom" in setter
    assert "Viz.clampReflection" in setter
    assert "Viz.clampSegments" in setter
    assert "Viz.clampGain" in setter
    assert "Viz.clampSmoothing" in setter
    assert "Viz.clampSpin" in setter
    assert "Viz.clampTilt" in setter
    assert "Viz.clampAngle" in setter
    assert "Viz.clampDepth" in setter
    assert "Viz.clampNumber" in setter
    assert "Viz.oneOf" in setter
    assert "VisualizerColor.normalizeHex" in setter
    assert "f <= 37 ? 30 : (f <= 52 ? 45 : 60)" in setter
    assert "function canonicalStyle(value)" in settings
    assert 'if (value === "waves")' in settings
    assert 'if (value === "solid")' in settings
    assert "function moveVizBox(" in settings
    assert "function sizeVizBox(" in settings
    assert "function setVizBox(" in settings
    assert "function rotateViz(" in settings
    assert "function applyVizPlacePreset(" in settings
    for preset in ("centre", "square", "fullwidth", "top", "middle", "bottom"):
        assert f'preset === "{preset}"' in settings
    for action in ("toggleVizMirror", "toggleVizPeaks", "flipVisualizer",
                   "levelVizTilt", "toggleAuraEdge", "clearVizColor",
                   "setVizGradient", "setVizColor", "setVizColor2",
                   "setVizAuraColor2", "setVizAuraColor3"):
        assert f"function {action}(" in settings


def test_the_panel_exposes_every_control_with_ryoku_visibility() -> None:
    panel = contents(PANEL)
    catalog = contents(CATALOG)

    assert "readonly property var desktopVisualizerRows: Viz.styles" in panel
    assert "model: root.desktopVisualizerRows" in panel
    assert 'label: "Bandas"' in panel
    assert "root.vizStyle === \"petals\" ? 4 : 16" in panel
    assert 'setVizSetting("bars"' in panel
    # Colocación: x/y/w/h/ángulo + los seis botones de Ryoku.
    for call in ("sizeVizBox(", "moveVizBox(", "rotateViz(",
                 "applyVizPlacePreset("):
        assert call in panel
    for preset in ("centre", "square", "fullwidth", "top", "middle", "bottom"):
        assert f'key: "{preset}"' in panel
    # Color, reproducción y forma.
    assert "setVizColor(" in panel
    assert "setVizColor2(" in panel
    assert "setVizAuraColor2(" in panel
    assert "setVizAuraColor3(" in panel
    assert "ensureVizStops()" in panel
    assert 'setVizSetting("idleWave"' in panel
    assert "SegmentedChoice {" in panel
    assert "options: root.vizFpsOptions" in panel
    assert '"30", "45", "60"' in panel
    assert 'setVizSetting("adaptive"' in panel
    for key in ("shape", "thickness", "grow", "spin", "reflection", "bloom",
                "segments", "gain", "smoothing", "tiltX", "tiltY",
                "fps", "adaptive", "idleWave", "bars"):
        assert f'setVizSetting("{key}"' in panel or (
            key == "fps" and 'setVizSetting("fps"' in panel
        ), f"la UI no escribe {key}"
    for action in ("toggleVizMirror", "toggleVizPeaks", "flipVisualizer",
                   "levelVizTilt", "toggleAuraEdge"):
        assert f"{action}(" in panel
    # Bloque Campo: los 7 desplegables, los 26 deslizadores y los 4 bordes.
    aura_enum_part = panel.split("vizAuraEnumRows: [", 1)[1].split("]", 1)[0]
    for key in AURA_ENUM_KEYS:
        assert f'key: "{key}"' in aura_enum_part
    aura_slider_part = panel.split("vizAuraSliderRows: [", 1)[1].split(
        "]\n\n    readonly property var vizAuraEdgeRows", 1)[0]
    for key in AURA_SLIDER_KEYS:
        assert f'key: "{key}"' in aura_slider_part, f"falta el deslizador {key}"
    assert "model: root.vizAuraSliderRows" in panel
    assert "model: root.vizAuraEnumRows" in panel
    for edge in ("top", "right", "bottom", "left"):
        assert f'key: "{edge}"' in panel
    assert "model: root.vizAuraEdgeRows" in panel
    # Visibilidad condicional como VisualizerOptions de Ryoku.
    for condition in ("visible: !root.vizAura", "visible: root.vizAura",
                      "visible: root.vizShapeSet", "visible: root.vizGrowSet",
                      "visible: root.vizPolarSet", "visible: root.vizSegSet",
                      "visible: root.vizReflSet", "visible: root.vizBloomSet",
                      "visible: root.vizAura"):
        assert condition in panel
    assert "root.vizStyle === \"petals\" ? 4 : 16" in panel

    # Las listas de opciones salen del catálogo JS, con etiquetas en español.
    for token in ("Viz.shapeValues", "Viz.growValues", "Viz.auraShapes",
                  "Viz.auraMaterials", "Viz.auraEffects", "Viz.auraColorModes",
                  "Viz.auraJoins", "Viz.auraFlows", "Viz.auraProfiles"):
        assert token in panel
    assert '"Redondeadas", "Planas"' in panel
    assert '"Arriba", "Abajo", "Centro", "Izquierda", "Derecha"' in panel
    for label in ("Centro", "Cuadrado", "Ancho completo", "Arriba",
                  "Medio", "Abajo"):
        assert f'label: "{label}"' in panel
    # La tarjeta crece y el Flickable del panel no recorta controles.
    assert "height: implicitHeight" in panel
    assert "contentHeight: body.implicitHeight" in panel
    assert "Flickable {" in panel
    # El catálogo sigue teniendo exactamente los 16 estilos esperados.
    assert catalog.count("{ key:") == 16


def test_layout_is_full_screen_with_placement_box_and_glow_margin() -> None:
    visualizer = contents(VISUALIZER)
    field = contents(FIELD)
    view = contents(VIEW)
    aura = contents(AURA_FIELD)

    # Ventana a pantalla completa, click-through, sin franja.
    for edge in ("top", "left", "right", "bottom"):
        assert f"{edge}: true" in visualizer
    assert "heightFraction" not in visualizer
    assert "exclusiveZone: -2" in visualizer
    assert "mask: Region {" in visualizer
    assert "width: 0" in visualizer and "height: 0" in visualizer
    assert "focusable: false" in visualizer
    assert "WlrLayershell.layer: WlrLayer.Bottom" in visualizer

    # Caja de colocación, recorte de reflejo y margen de bloom/glow en el pase.
    for prop in ("property real boxX", "property real boxY",
                 "property real boxW", "property real boxH",
                 "property string grow", "property real angle",
                 "property real tiltX", "property real tiltY"):
        assert prop in field
    assert "readonly property real margin: Math.ceil(root.glow > 0 ? root.glowPx * 3.5 + 2 : 2 * root.ui)" in field
    assert "x: root.frame ? 0 : root.bx - root.margin" in field
    assert "y: root.frame ? 0 : root.by - root.margin" in field
    assert "width: root.frame ? root.width : root.bw + 2 * root.margin" in field
    assert "height: root.frame ? root.height : root.bh + 2 * root.margin" in field
    assert "readonly property real reflectPx:" in field
    assert "root.acrossFull - root.reflectPx" in field
    assert "property real pad: root.frame ? 0 : root.margin" in field
    assert "PlaceMath.boxMatrix(root.angle, root.tiltX, root.tiltY" in field
    assert "property real posMode:" in field
    for mode in ('root.grow === "down"', 'root.grow === "center"',
                 'root.grow === "left"', 'root.grow === "right"'):
        assert mode in field
    # frame y aura ocupan toda la pantalla; curtain cuelga de la caja/borde.
    assert "readonly property real framePerim: 2 * (root.width + root.height)" in field
    assert 'readonly property bool frame: root.style === "frame"' in field
    assert "root.frame ? Qt.rect(0, 0, root.width, root.height)" in field
    assert '"curtain"' in field
    assert 'root.style !== "curtain"' in field
    assert "anchors.fill: parent" in aura
    assert "property var edges: [\"left\", \"right\"]" in aura
    for side in ("top", "right", "bottom", "left"):
        assert f'hasEdge("{side}")' in aura
    # El render pasa la caja y transformaciones completas a los campos.
    for binding in ("boxX: root.cfg ? root.cfg.x : 0",
                    "boxY: root.cfg ? root.cfg.y : 0.58",
                    "boxW: root.cfg ? root.cfg.w : 1",
                    "boxH: root.cfg ? root.cfg.h : 0.42",
                    'grow: root.cfg ? root.cfg.grow : "up"',
                    "angle: root.cfg ? root.cfg.angle : 0",
                    "tiltX: root.cfg ? root.cfg.tiltX : 0",
                    "tiltY: root.cfg ? root.cfg.tiltY : 0",
                    "spin: motion.spinDeg",
                    "flipped: root.cfg ? root.cfg.mirror : false"):
        assert binding in view
    for binding in ('edges: root.cfg ? root.cfg.auraEdges : ["left", "right"]',
                    "depth: root.cfg ? root.cfg.auraDepth : 180",
                    "span: root.cfg ? root.cfg.auraSpan : 1.0",
                    "taper: root.cfg ? root.cfg.auraTaper : 0.14",
                    "cornerRadius: root.cfg ? root.cfg.auraCornerRadius : 24",
                    'join: root.cfg ? root.cfg.auraJoin : "auto"',
                    'flow: root.cfg ? root.cfg.auraFlow : "clockwise"',
                    'material: root.cfg ? root.cfg.auraMaterial : "silk"',
                    'shape: root.cfg ? root.cfg.auraShape : "flow"',
                    'effect: root.cfg ? root.cfg.auraEffect : "clean"',
                    'colorMode: root.cfg ? root.cfg.auraColorMode : "flow"'):
        assert binding in view
    # aura ocupa toda la pantalla (no hay caja que la recorte).
    assert "opacity: (root.cfg ? root.cfg.auraOpacity : 1.0) * auraMotion.fade" in view


def test_audio_feed_idle_wave_fps_and_governor() -> None:
    feed = contents(FEED)
    motion = contents(MOTION)
    aura_motion = contents(AURA_MOTION)
    settings = contents(SETTINGS)
    visualizer = contents(VISUALIZER)
    panel = contents(PANEL)

    assert "SpectrumFeed.acquire()" in feed
    assert "SpectrumFeed.release()" in feed
    assert "waves.json" in feed
    assert "property list<int> spec" in feed
    assert "SpectrumMath.levelsFromBytes(" in feed
    assert "interval: 33" in feed
    assert "root.sourceSounding = frame.peak > 0.02" in feed
    assert "SpectrumFeed" in feed

    for text in (motion, aura_motion):
        assert "property bool sourceSounding: false" in text
        assert "property var sourceLevels: []" in text
        assert "property int fps: 60" in text
        assert "property bool adaptive: true" in text
        assert "readonly property bool govOn: motion.adaptive" in text
        assert "motion.govOverrun > 1.6" in text
        assert "motion.govOverrun < 1.15" in text
        assert "Math.min(motion.fps, 30)" in text
        assert "Math.min(motion.fps, 24)" in text
        assert "function governor(raw, asked)" in text
    assert "readonly property bool wantIdleWave: motion.cfg.idleWave" in motion
    assert "readonly property bool animating: motion.sourceSounding" in motion
    assert "motion.idleSettled = true" in motion
    assert "function idleLevel(i)" in motion
    assert "function restScope()" in motion
    assert "readonly property bool ambient: motion.cfg.idleWave" in aura_motion
    assert "motion.ambient && !motion.idleSettled" in aura_motion
    assert "AuraMath.applyProfile" in aura_motion
    assert "AuraMath.sectors" in aura_motion
    assert "AuraMath.frame" in aura_motion
    assert "AuraMath.follow" in aura_motion

    assert 'property int vizFps: 60' in settings
    assert "property bool vizAdaptive: true" in settings
    assert "property bool vizIdleWave: true" in settings
    assert 'readonly property bool idleWave: item.val("idleWave", true)' in contents(VIZ_ITEM)
    assert "root.playing" not in visualizer
    assert "isPlaying" not in visualizer
    assert 'options: root.vizFpsOptions' in panel
    assert '["30", "45", "60"]' in panel


def test_no_ryoku_singletons_controls_or_hardcoded_colors() -> None:
    files = [
        VISUALIZER, SETTINGS, PANEL, VIEW, MOTION, AURA_MOTION, FEED,
        FIELD, AURA_FIELD, VIZ_ITEM, HEX_FIELD,
    ]
    for path in files:
        text = contents(path)
        assert "QtQuick.Controls" not in text, path.name
        assert not re.search(r"^\s*import\s+.*Ryoku", text, re.M), path.name
        for forbidden in ("VizCfg.", "Ryoku.Ui", "I18n.tr", "Lithic",
                          "Performance.", "Perf.", "Tokens.ink", "Config.enabled"):
            assert forbidden not in text, f"{path.name}: {forbidden}"
        if path.parent == ENGINE or path.parent == MUSIC:
            assert not HEX_COLOR.search(text), f"{path.name}: hex fijo en QML"
        # Ningún Qt.lighter/darker con colores ajenos a Theme.* en el ámbito
        # de Música (la regla del repo usa la utilidad pura de color.js).
        for match in re.finditer(r"Qt\.(?:lighter|darker)\(([^)]*)", text):
            assert match.group(1).strip().startswith("Theme."), path.name
    # La paleta por defecto sale de tokens de Caparazón; los colores fijos sólo
    # se leen de la configuración como cadenas #rrggbb.
    view = contents(VIEW)
    assert "root.themePrimary" in view and "Theme.m3Primary" in view
    assert "Theme.m3Tertiary" in view and "Theme.m3Secondary" in view
    assert "VisualizerColor.rampFromTwo" in view
    assert "VisualizerColor.walk" in view
    assert "VisualizerColor.triadFromBase" in view
    aura_field = contents(AURA_FIELD)
    assert "property color primaryColor: Theme.m3Primary" in aura_field
    assert "property color secondaryColor: Theme.m3Tertiary" in aura_field
    assert "property color tertiaryColor: Theme.m3Secondary" in aura_field
    assert "Theme.m3Primary" in contents(VIZ_ITEM)


def test_attribution_and_documentation_exist() -> None:
    assert DOC.is_file()
    doc = contents(DOC)
    assert "Ryoku" in doc and "GPL-3.0" in doc
    assert "iNiR" in doc
    assert "docs/style-references.md" in doc or "style-references" in doc
    assert "16" in doc
    assert "spectrum.frag" in doc and "aura.frag" in doc
    # La procedencia queda también enlazada desde las referencias de estilo.
    refs = contents(STYLE_REFS)
    assert "visualizer-ryoku.md" in refs
    assert "GPL-3.0" in refs
