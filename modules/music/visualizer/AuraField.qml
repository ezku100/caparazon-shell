pragma ComponentBehavior: Bound
import QtQuick
import "../../../theme"

/*
  El espectro como campo de borde vivo: doce sectores fluyen por los bordes
  elegidos de la pantalla —un raíl, un marco abierto o un perímetro unido—
  como una sola corriente orgánica en vez de una fila de barras.

  Adaptado de Ryoku (https://github.com/ryoku-dev/ryoku), GPL-3.0:
  ui/AuraField.qml y ui/shaders/aura.frag(.qsb); a su vez el shader porta el
  visualizador orgánico de bordes de iNiR (GPL-3.0). Caparazón Shell es GPL-3.0;
  ver docs/visualizer-ryoku.md.

  Geometría y color solamente: quien llama pliega y suaviza las bandas (ver
  lib/aura.js) y pasa los doce sectores vivos con sus picos; el shader pinta
  a partir de ahí. Los colores por defecto salen de token de Theme de Caparazón
  en vez de la paleta fija de Ryoku.
*/
Item {
    id: root

    // Doce niveles suavizados de sector, 0..1, y doce picos que decaen.
    property var bands: []
    property var peaks: []

    // Qué bordes llevan el campo ("top", "right", "bottom", "left") y cuánto
    // entra la corriente hacia dentro en píxeles.
    property var edges: ["left", "right"]
    property real depth: 180

    // Composición en cada borde: proporción que cubre, dónde se apoya el tramo
    // (0..1), desvanecido en los extremos y radio al que se redondea en las
    // esquinas. `join` "auto" funde dos bordes adyacentes de largo completo en
    // un solo campo; "separate" deja a cada uno su raíl.
    property real span: 1.0
    property real position: 0.5
    property real taper: 0.14
    property real cornerRadius: 24
    property string join: "auto"
    property real cornerBlend: 0.55
    property string flow: "clockwise"

    // Los cuatro vocabularios del aspecto: el material del que se corta la
    // corriente, la forma en que se mueve, el efecto que cabalga y cómo pasea
    // la paleta por el borde.
    property string material: "silk"
    readonly property int materialIndex: Math.max(0,
        ["silk", "aurora", "contour", "liquid"].indexOf(root.material))
    property string shape: "flow"
    readonly property int shapeIndex: Math.max(0,
        ["flow", "ribbon", "cells", "filament"].indexOf(root.shape))
    property string effect: "clean"
    readonly property int effectIndex: Math.max(0,
        ["clean", "shimmer", "echo", "prism", "bloom", "caustic", "afterglow"]
            .indexOf(root.effect))
    property string colorMode: "flow"
    readonly property int colorModeIndex: Math.max(0,
        ["flow", "spectrum", "pulse", "static"].indexOf(root.colorMode))

    // Cuerpo y luz: cómo de sólida se lee la corriente, cómo de brillante su
    // cresta, cuánto se derrama el halo y qué parte del espectro recorre.
    property real bodyOpacity: 0.32
    property real crestStrength: 0.9
    property real glow: 0.52
    property real glowSpread: 0.48
    property real audioRange: 0.78
    property real thickness: 0.22
    property real detail: 0.42
    property real effectStrength: 0.38

    // Los motores que el shader entrega a cada parte de la banda.
    property real bassDrive: 0.88
    property real trebleDrive: 0.68
    property real transientStrength: 0.9
    property real beatGlow: 0.64

    // Movimiento y actividad, suavizados por quien llama.
    property real phase: 0
    property real idleMotion: 0.14
    property real energy: 0
    property real pulse: 0
    property real onset: 0
    property real compression: 0.12
    property real sensitivity: 1.0
    property real pulseStrength: 0.9
    property real colorSpeed: 0.35

    // Rampa tríadica: tres colores del tema que la paleta recorre por el borde.
    property color primaryColor: Theme.m3Primary
    property color secondaryColor: Theme.m3Tertiary
    property color tertiaryColor: Theme.m3Secondary

    property bool active: true

    readonly property bool drawing: root.active && root.bands
        && root.bands.length >= 2 && root.width > 1 && root.height > 1

    function hasEdge(name) {
        var e = root.edges;
        if (!e)
            return false;
        if (typeof e === "string")
            return e.split(/[,\s]+/).indexOf(name) >= 0;
        return e.indexOf ? e.indexOf(name) >= 0 : false;
    }

    // Alcance por borde, recortado para que un depth mayor que la pantalla
    // nunca deje que un raíl cubra el borde opuesto.
    function depthFor(axisPx) {
        var ax = Number(axisPx);
        if (!isFinite(ax) || ax <= 0)
            return 24;
        var d = Number(root.depth);
        if (!isFinite(d))
            d = 180;
        return Math.max(24, Math.min(d, ax * 0.45));
    }

    function level(value) {
        var n = Number(value);
        return isFinite(n) ? Math.max(0, Math.min(1, n)) : 0;
    }

    function slot(src, base) {
        var s = (src && src.length) ? src : [];
        return Qt.vector4d(root.level(s[base]), root.level(s[base + 1]),
                           root.level(s[base + 2]), root.level(s[base + 3]));
    }

    ShaderEffect {
        id: fx
        anchors.fill: parent
        visible: root.drawing
        blending: true
        fragmentShader: Qt.resolvedUrl("shaders/aura.frag.qsb")

        property vector2d resolution: Qt.vector2d(width, height)
        property vector4d edges: Qt.vector4d(root.hasEdge("top") ? 1 : 0,
                                             root.hasEdge("right") ? 1 : 0,
                                             root.hasEdge("bottom") ? 1 : 0,
                                             root.hasEdge("left") ? 1 : 0)
        property vector4d depths: Qt.vector4d(root.depthFor(height),
                                              root.depthFor(width),
                                              root.depthFor(height),
                                              root.depthFor(width))
        property vector4d geometry: Qt.vector4d(root.span, root.position,
                                                root.taper, root.cornerRadius)
        property vector4d material: Qt.vector4d(root.thickness, root.detail,
                                                 root.glow, root.materialIndex)
        property vector4d appearance: Qt.vector4d(root.bodyOpacity, root.crestStrength,
                                                  root.glowSpread, root.audioRange)
        property vector4d response: Qt.vector4d(root.bassDrive, root.trebleDrive,
                                                 root.transientStrength, root.beatGlow)
        property vector4d effects: Qt.vector4d(root.effectIndex, root.effectStrength,
                                               root.colorModeIndex, root.shapeIndex)
        property vector4d topology: Qt.vector4d(root.join !== "separate" ? 1 : 0,
                                                 root.flow === "counterclockwise" ? -1 : 1,
                                                 root.cornerBlend, 0)
        property vector4d motion: Qt.vector4d(root.phase, root.idleMotion,
                                              root.colorSpeed, root.sensitivity)
        property vector4d activity: Qt.vector4d(root.energy,
                                                root.pulse * root.pulseStrength,
                                                root.onset, root.compression)
        property vector4d bandsA: root.slot(root.bands, 0)
        property vector4d bandsB: root.slot(root.bands, 4)
        property vector4d bandsC: root.slot(root.bands, 8)
        property vector4d peaksA: root.slot(root.peaks, 0)
        property vector4d peaksB: root.slot(root.peaks, 4)
        property vector4d peaksC: root.slot(root.peaks, 8)
        property vector4d primaryColor: Qt.vector4d(root.primaryColor.r, root.primaryColor.g,
                                                    root.primaryColor.b, 1)
        property vector4d secondaryColor: Qt.vector4d(root.secondaryColor.r,
                                                      root.secondaryColor.g,
                                                      root.secondaryColor.b, 1)
        property vector4d tertiaryColor: Qt.vector4d(root.tertiaryColor.r,
                                                     root.tertiaryColor.g,
                                                     root.tertiaryColor.b, 1)
    }
}
