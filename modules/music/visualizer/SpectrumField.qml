pragma ComponentBehavior: Bound
import QtQuick
import "lib/spectrum.js" as SpectrumMath
import "lib/place.js" as PlaceMath

/*
  El espectro de audio, dibujado una vez sobre toda la pantalla.

  Adaptado de Ryoku (https://github.com/ryoku-dev/ryoku), GPL-3.0:
  ui/SpectrumField.qml y ui/shaders/spectrum.frag(.qsb). Caparazón Shell es
  GPL-3.0; ver docs/visualizer-ryoku.md.

  Cada aspecto (los 15 estilos de barras/onda/polar; el campo `aura` tiene su
  propio shader en AuraField) vive en shaders/spectrum.frag. Este ítem
  convierte un array de bandas, una paleta de hasta 8 paradas y un conjunto de
  controles normalizados en los uniformes del shader, y dimensiona el pase al
  rectángulo de la caja más su margen de brillo, para no gastar fragmentos en
  pantalla vacía y para que el bloom nunca se recorte dentro del pase. No
  sabe de movimiento ni de color: los aporta VisualizerView / Motion.
*/
Item {
    id: root

    // 0..1 por banda, ya suavizado. El estilo `line` lee las mismas ranuras
    // como una onda centrada en 0.5.
    property var levels: []
    property var peaks: []
    property real energy: 0
    property real fade: 1
    // Hasta ocho paradas de color barridas a lo largo del espectro.
    property var ramp: []

    property string style: "bars"
    property string shape: "rounded"
    property real thickness: 0.58        // ancho de banda, fracción de su hueco
    property real reflection: 0
    property int segments: 10
    property bool peakCaps: false
    property real glow: 0.6
    property real spin: 0                // grados, integrados por quien llama
    property bool flipped: false         // sólo polares: el anillo entero del revés
    property real phase: 0               // fase de animación en segundos

    // La caja del aspecto, en fracciones de esta superficie: se puede mover y
    // dimensionar en cualquier sitio. Las bandas crecen desde el borde nombrado
    // por `grow`; los aspectos polares se centran en la caja y toman su radio
    // del lado más corto.
    property real boxX: 0
    property real boxY: 0.58
    property real boxW: 1
    property real boxH: 0.42
    property string grow: "up"           // up | down | center | left | right
    // Todo el aspecto gira sobre el centro de la caja, para que un espectro
    // pueda quedar a cualquier ángulo. La caja sigue alineada a los ejes:
    // girar el pase dibujado cuesta una transformación, mientras que girar la
    // geometría obligaría a rotar la matemática de cada banda y su reflejo.
    property real angle: 0               // grados, sentido horario
    // Muy lejos del perfil: un aspecto plano al espectador no se ve.
    property real tiltX: 0               // grados, inclina el borde lejano hacia atrás
    property real tiltY: 0               // grados, inclina un lado hacia atrás

    readonly property var styles: ["bars", "split", "dots", "segments", "wave",
                                   "ribbon", "curtain", "line", "helix", "sparks",
                                   "frame", "radial", "orb", "spiral", "petals"]
    // Un estilo desconocido cae en barras en vez de no pintar nada.
    readonly property int styleIndex: Math.max(0, root.styles.indexOf(root.style))
    // Los polares viven al final; el marco es un aspecto de pantalla completa.
    readonly property bool polar: root.styleIndex >= 11
    readonly property bool frame: root.style === "frame"
    readonly property bool vertical: root.grow === "left" || root.grow === "right"
    readonly property bool centred: (root.grow === "center" && root.style !== "curtain")
        || root.style === "split"

    property bool ready: false
    readonly property bool hasLevels: root.levels !== null && root.levels !== undefined
        && typeof root.levels.length === "number" && root.levels.length > 0
    readonly property int bands: Math.max(1, Math.min(128, root.levels ? root.levels.length : 0))
    readonly property real ui: Math.max(0.75, Math.min(2.5, Math.min(width, height) / 900))

    function safeNumber(value, fallback) {
        var n = Number(value);
        return isFinite(n) ? n : fallback;
    }

    // La caja en píxeles, con un mínimo para que una caja arrastrada conserve
    // un tamaño usable. Los valores se sanean por si llegan de una config
    // antigua o de un binding parcial (NaN/Infinity).
    readonly property real nw: Math.max(0.04, Math.min(1, root.safeNumber(root.boxW, 1)))
    readonly property real nh: Math.max(0.03, Math.min(1, root.safeNumber(root.boxH, 0.42)))
    readonly property real nx: root.safeNumber(root.boxX, 0)
    readonly property real ny: root.safeNumber(root.boxY, 0.58)
    readonly property real bw: Math.max(24, root.nw * root.width)
    readonly property real bh: Math.max(24, root.nh * root.height)
    readonly property real bx: root.nx * root.width
    readonly property real by: root.ny * root.height

    readonly property real acrossFull: root.vertical ? root.bw : root.bh
    readonly property real alongFull: root.vertical ? root.bh : root.bw
    // El marco rodea toda la pantalla: su eje es el perímetro y sus barras
    // crecen hacia dentro hasta una fracción del borde más corto.
    readonly property real framePerim: 2 * (root.width + root.height)
    readonly property real frameDepth: Math.max(6, Math.min(root.width, root.height) * 0.06)
    // Las barras, discos y segmentos con crecimiento central usan todo el
    // recorrido desde el eje (mitad de la caja) en vez del ancho completo;
    // `split`, onda, línea, hélice y chispas ya mitigan su recorrido en el
    // shader y conservan el `maxLen` completo.
    readonly property bool halfSpan: root.centred
        && (root.style === "bars" || root.style === "dots"
            || root.style === "segments")
    readonly property real maxLen: root.frame ? root.frameDepth
        : Math.max(2, Math.round(root.acrossFull - root.reflectPx))
          * (root.halfSpan ? 0.5 : 1)
    readonly property real reflectPx: (root.grow === "up" && !root.polar
        && !root.centred && !root.frame)
        ? Math.round(root.acrossFull * Math.max(0, Math.min(0.3,
            root.safeNumber(root.reflection, 0.1)))) : 0

    // Un anillo tiene sólo cierto perímetro: 64 bandas alrededor de un radio
    // legible dejan astillas de 4 px, así que un aspecto polar pliega el
    // espectro a lo que cabe (unos 14 px por banda, escalado con la pantalla)
    // y promedia el resto. Los pétalos son una celda ancha, no una astilla, y
    // pueden usar todas las bandas que pida el control.
    readonly property int drawBands: root.polar
        ? (root.style === "petals"
            ? Math.max(4, root.bands)
            : Math.max(10, Math.min(root.bands, Math.floor(2 * Math.PI * root.r0 / (14 * root.ui)))))
        : root.bands

    // El brillo se dimensiona a la forma que envuelve, nunca a la pantalla: un
    // faldón más ancho que el hueco entre dos bandas disuelve el espectro en
    // una sola masa.
    readonly property real slotPx: (root.frame ? root.framePerim : root.alongFull) / Math.max(1, root.drawBands)
    readonly property real shapePx: root.frame
        ? Math.max(2, root.framePerim / (root.drawBands * 3) * root.thickness)
        : (root.polar
           ? Math.max(3, 2 * Math.PI * root.r0 / root.drawBands * root.thickness)
           : Math.max(2, root.slotPx * root.thickness))
    readonly property real glowPx: Math.max(1.5, Math.min(root.shapePx * 0.9, 12 * root.ui))
        * (0.35 + 0.65 * Math.max(0, Math.min(1, root.glow)))
    readonly property real margin: Math.ceil(root.glow > 0 ? root.glowPx * 3.5 + 2 : 2 * root.ui)

    // Un aspecto polar se centra en su caja y toma el radio del lado más corto,
    // así una caja cuadrada muestra la forma entera. El orbe es casi todo
    // núcleo y poco recorrido, así que respira; los anillos son casi todo
    // recorrido.
    readonly property real radius: Math.max(6, Math.min(root.bw, root.bh) / 2)
    readonly property real r0: root.radius * (root.style === "orb" ? 0.62 : 0.38)
    readonly property real rMax: root.radius - root.r0

    // La caja más sitio para que caiga el brillo, centrada en la caja para que
    // un giro sobre el centro del pase sea un giro sobre el centro de la caja.
    readonly property rect passRect: Qt.rect(pass.x, pass.y, pass.width, pass.height)
    // La caja en sí, para un anfitrión que dibuje guías de colocación.
    readonly property rect boxRect: root.frame ? Qt.rect(0, 0, root.width, root.height)
        : Qt.rect(root.bx, root.by, root.bw, root.bh)
    // Lo que cubre el aspecto girado, para muestrear el fondo de debajo.
    readonly property rect coverRect: {
        if (root.frame)
            return Qt.rect(0, 0, root.width, root.height);
        var a = root.angle * Math.PI / 180;
        var c = Math.abs(Math.cos(a)), s = Math.abs(Math.sin(a));
        var w = root.bw * c + root.bh * s;
        var h = root.bw * s + root.bh * c;
        return Qt.rect(root.bx + (root.bw - w) / 2, root.by + (root.bh - h) / 2, w, h);
    }

    Item {
        id: pass

        // El marco ocupa toda la pantalla y no gira nunca; el resto de aspectos
        // se apoya en su caja más el margen, centrado para que el giro sobre
        // el centro del pase sea el giro sobre el centro de la caja.
        x: root.frame ? 0 : root.bx - root.margin
        y: root.frame ? 0 : root.by - root.margin
        width: root.frame ? root.width : root.bw + 2 * root.margin
        height: root.frame ? root.height : root.bh + 2 * root.margin
        transform: [
            Scale {
                origin.x: pass.width / 2
                xScale: root.polar && root.flipped ? -1 : 1
            },
            Matrix4x4 {
                matrix: {
                    var m = root.frame
                        ? PlaceMath.flat(PlaceMath.boxMatrix(0, 0, 0, pass.width, pass.height))
                        : PlaceMath.flat(PlaceMath.boxMatrix(root.angle, root.tiltX, root.tiltY,
                                                             pass.width, pass.height));
                    return Qt.matrix4x4(m[0], m[1], m[2], m[3], m[4], m[5], m[6], m[7],
                                        m[8], m[9], m[10], m[11], m[12], m[13], m[14], m[15]);
                }
            }
        ]

        ShaderEffect {
            id: fx
            anchors.fill: parent
            visible: root.fade > 0.002 && root.hasLevels && root.bands > 0
                && root.width > 1 && root.height > 1
            blending: true
            fragmentShader: Qt.resolvedUrl("shaders/spectrum.frag.qsb")

            property real style: root.styleIndex
            property real posMode: root.frame ? 0
                : (root.grow === "down" ? 1
                : (root.grow === "center" ? 2
                : (root.grow === "left" ? 3 : (root.grow === "right" ? 4 : 0))))
            property real pad: root.frame ? 0 : root.margin
            property real bands: root.drawBands
            property real maxLen: root.maxLen
            property real minLen: Math.max(1.5, 2 * root.ui) * (root.fade > 0.9 ? 1 : root.fade)
            property real thickness: Math.max(0.05, Math.min(1, root.thickness))
            property real shapeW: root.shapePx
            property real capR: root.shape === "rounded" ? root.shapePx * 0.5
                                                         : Math.min(2 * root.ui, root.shapePx * 0.2)
            property real segN: Math.max(3, Math.min(24, root.segments))
            property real segGap: Math.max(1.5 * root.ui, root.maxLen / Math.max(3, root.segments) * 0.26)
            property real gapPx: Math.max(2 * root.ui, root.maxLen * 0.06)
            property real glowAmt: Math.max(0, Math.min(1, root.glow))
            property real glowPx: root.glowPx
            property real reflectPx: root.reflectPx
            property real peakOn: root.peakCaps ? 1 : 0
            property real r0: root.r0
            property real rMax: root.rMax
            property real spinRad: root.spin * Math.PI / 180
            property real energy: Math.max(0, Math.min(1, root.energy))
            property real fade: Math.max(0, Math.min(1, root.fade))
            property real aa: 0.85
            property real phase: root.phase
            property vector2d res: Qt.vector2d(width, height)
            property vector2d origin: Qt.vector2d(root.margin + root.bw / 2,
                                                  root.margin + root.bh / 2)

            property vector4d c0: root.stop(0)
            property vector4d c1: root.stop(1)
            property vector4d c2: root.stop(2)
            property vector4d c3: root.stop(3)
            property vector4d c4: root.stop(4)
            property vector4d c5: root.stop(5)
            property vector4d c6: root.stop(6)
            property vector4d c7: root.stop(7)

            property matrix4x4 lv0
            property matrix4x4 lv1
            property matrix4x4 lv2
            property matrix4x4 lv3
            property matrix4x4 lv4
            property matrix4x4 lv5
            property matrix4x4 lv6
            property matrix4x4 lv7
            property matrix4x4 pk0
            property matrix4x4 pk1
            property matrix4x4 pk2
            property matrix4x4 pk3
            property matrix4x4 pk4
            property matrix4x4 pk5
            property matrix4x4 pk6
            property matrix4x4 pk7
        }
    }

    // Una rampa corta mantiene su último color, así una paleta de dos colores
    // sigue barriendo.
    function channel(value) {
        var n = Number(value);
        return isFinite(n) ? Math.max(0, Math.min(1, n)) : 0;
    }

    function stop(i) {
        var r = root.ramp;
        if (!r || r.length === 0)
            return Qt.vector4d(1, 1, 1, 1);
        var c = r[Math.min(i, r.length - 1)];
        if (!c)
            return Qt.vector4d(1, 1, 1, 1);
        return Qt.vector4d(root.channel(c.r), root.channel(c.g),
                           root.channel(c.b), 1);
    }

    // Dieciséis niveles en una mat4, en el orden de filas que desempaqueta el
    // shader.
    function chunk(src, base) {
        var v = new Array(16);
        for (var i = 0; i < 16; i++) {
            var x = (src && typeof src.length === "number"
                && base + i < src.length) ? Number(src[base + i]) : 0;
            v[i] = isFinite(x) ? Math.max(0, Math.min(1, x)) : 0;
        }
        return Qt.matrix4x4(v[0], v[1], v[2], v[3], v[4], v[5], v[6], v[7],
                            v[8], v[9], v[10], v[11], v[12], v[13], v[14], v[15]);
    }

    // Sólo se escriben las matrices que alcanza el número de bandas, para que
    // 64 bandas cuesten cuatro asignaciones por frame y no sesenta y cuatro. Un
    // anillo plegado promedia antes sus grupos para que las bandas calladas
    // sigan tirando su barra hacia abajo en vez de desaparecer.
    readonly property bool needPeaks: root.peakCaps || root.style === "sparks"

    function push() {
        if (!root.ready)
            return;
        var lv = root.levels;
        var pk = root.peaks;
        if (root.drawBands < root.bands) {
            lv = SpectrumMath.resample(lv, root.drawBands);
            if (root.needPeaks)
                pk = SpectrumMath.resample(pk, root.drawBands);
        }
        var n = Math.ceil(root.drawBands / 16);
        for (var i = 0; i < n; i++)
            fx["lv" + i] = root.chunk(lv, i * 16);
        if (root.needPeaks)
            for (var j = 0; j < n; j++)
                fx["pk" + j] = root.chunk(pk, j * 16);
    }

    onLevelsChanged: root.push()
    onPeaksChanged: if (root.needPeaks) root.push()
    onStyleChanged: root.push()
    onDrawBandsChanged: root.push()
    Component.onCompleted: {
        root.ready = true;
        root.push();
    }
}
