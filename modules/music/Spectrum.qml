import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Shapes
import "../../theme"
import "SpectrumMath.js" as SpectrumMath

/*
  Espectro de audio del modo compacto de Música.

  Dibuja las barras que publica el sampler (modules/music/spectrumfeed.py) en
  ~/.cache/caparazon/waves.json. El suavizado y el degradado del tema están
  en SpectrumMath.js, que se puede probar con node.

  El sampler sólo corre mientras `active` es true: en modo normal no gasta
  CPU. `playing` decide si las barras muestran el espectro o decaen a cero.
*/
Item {
    id: root

    // Visible y con sampler en marcha.
    property bool active: false

    // Hay reproducción: si no, las barras decaen en vez de congelarse.
    property bool playing: false

    property int barCount: SpectrumMath.BARS

    // Barras visibles para el ancho disponible: cava publica 128 bandas,
    // pero el modo compacto pinta 32 y el visualizador de fondo interpolaba
    // para no verse como bloques enormes en pantallas anchas. 0 = usar
    // barCount tal cual, sin remuestreo.
    property int detailBars: 0

    // Aspecto de las barras: márgenes, separación y radio. El visualizador
    // de fondo las pega a los bordes y les da un margen mínimo.
    property real barInset: 16
    property real barSpacing: 3
    property real barRadius: 2

    // Modo onda: una curva suave en vez de barras. Se usa de fondo en la
    // tarjeta de perfil, así que va translúcida.
    property bool waveStyle: false

    // Modo lateral del modo compacto de Música: barras altas simétricas
    // respecto a la línea central horizontal, repartidas a ambos lados de
    // la carátula y desvaneciéndose hacia el centro.
    property bool symmetric: false

    // Barras sólidas del visualizador de fondo: barras finas y numerosas,
    // opacas y con el degradado del modo compacto, creciendo sólo hacia
    // arriba desde el borde inferior sin redondeo visible en la base.
    property bool solidStyle: false

    // Modo Marea: silueta rellena anclada al borde superior y creciendo
    // hacia abajo. Nunca baja del alto mínimo (ni en silencio) ni pasa del
    // máximo; el color es el fondo del estilo activo y el borde inferior
    // lleva el color de énfasis para que la silueta no se pierda.
    property bool mareaStyle: false
    property real mareaMinHeight: Theme.barHeight
    property real mareaMaxHeight: Math.round(Theme.barHeight * 1.5)
    property color mareaColor: Theme.m3Surface
    property color mareaEdgeColor: Theme.m3Primary
    property real mareaEdgeWidth: 2
    // Realce de los niveles: la música suele llegar baja y la onda apenas
    // se percibía. Se gana algo de amplitud y se empujan los niveles medios
    // sin recortar los picos.
    property real mareaGain: 1.35
    property real mareaGamma: 0.65

    // Niveles suavizados del último frame, de 0 a 1. Es `list<real>` y no
    // `property var` por el mismo motivo que la lista de bytes: guardado en
    // una `var`, QML lo devuelve como QVariant y su conversión a JavaScript
    // revienta Quickshell 0.3.2 al recargar.
    property list<real> levels: []

    implicitHeight: 64

    // El sampler (spectrumfeed.py; se detiene con spectrumfeed[.]py) vive en
    // el singleton SpectrumFeed: varios espectros pueden estar activos a la
    // vez y sólo se para cuando se va el último cliente.
    property bool holdingFeed: false

    function syncFeed() {
        if (root.active && !root.holdingFeed) {
            root.holdingFeed = true;
            SpectrumFeed.acquire();
        } else if (!root.active && root.holdingFeed) {
            root.holdingFeed = false;
            SpectrumFeed.release();
        }
    }

    onActiveChanged: {
        root.syncFeed();
        if (!root.active)
            root.levels = [];
    }

    Component.onCompleted: root.syncFeed()

    Component.onDestruction: {
        if (root.holdingFeed) {
            root.holdingFeed = false;
            SpectrumFeed.release();
        }
    }

    // Los bytes que publica el sampler. La lista es `list<int>` y no
    // `property var` a propósito: con `var` el JsonAdapter entrega una
    // QVariantList y al convertirla a JavaScript Quickshell 0.3.2
    // reventaba (QJSEngine::create) cada vez que recargaba la shell.
    FileView {
        id: waves
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: Quickshell.env("HOME") + "/.cache/caparazon/waves.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: wavesAdapter
            property list<int> spec: []
        }
    }

    // A 30 fps, como publica el sampler: a 12 el espectro se veía a saltos y
    // no parecía seguir el ritmo.
    Timer {
        running: root.active
        interval: 33
        repeat: true
        onTriggered: root.levels = SpectrumMath.nextLevels(
            wavesAdapter.spec, root.levels, root.playing,
            root.barCount, SpectrumMath.ATTACK, SpectrumMath.RELEASE)
    }

    // Niveles que se pintan como barras: con detailBars se interpolan los
    // niveles a lo ancho de la pantalla; en el panel bastan los originales.
    readonly property list<real> shownLevels: root.detailBars > 0
        ? SpectrumMath.resampleLevels(root.levels, root.detailBars)
        : root.levels
    readonly property int rowBars: root.detailBars > 0
        ? root.detailBars
        : root.barCount

    // Hay actividad si alguna banda está por encima del suelo. Sin música
    // los niveles caen a cero y la onda desaparece.
    readonly property bool hasActivity: {
        for (let i = 0; i < root.levels.length; ++i) {
            if (root.levels[i] > 0.01)
                return true;
        }
        return false;
    }

    // La onda: la curva de los niveles, suavizada con Catmull-Rom para que
    // salga redondeada. Los extremos tocan el borde inferior, de donde nace.
    readonly property list<point> waveStroke: {
        const pts = [];
        if (root.barCount < 2 || wave.width <= 0)
            return pts;

        // Los niveles que falten cuentan como cero.
        const levels = [];
        for (let i = 0; i < root.barCount; ++i)
            levels.push(i < root.levels.length ? root.levels[i] : 0);

        const curve = SpectrumMath.smoothCurve(levels, 6);
        if (curve.length < 2)
            return pts;

        const w = wave.width;
        const h = wave.height;
        for (let i = 0; i < curve.length; ++i) {
            pts.push(Qt.point(
                (i * w) / (curve.length - 1), h - curve[i] * h * 0.9));
        }
        return pts;
    }

    // El relleno es la misma onda cerrada por abajo: cuelga de la curva y
    // no se ve ningún borde porque este trazo no lleva stroke.
    readonly property list<point> waveFill: {
        const pts = root.waveStroke.slice();
        if (pts.length < 2)
            return pts;
        pts.push(Qt.point(wave.width, wave.height));
        pts.push(Qt.point(0, wave.height));
        pts.push(pts[0]);
        return pts;
    }


    // Curva del Modo Marea: el borde inferior de la silueta, entre el alto
    // mínimo (la barra) y el máximo (1.5 veces la barra). Se muestrea con
    // más puntos y bandas más estrechas para que las olas no sean tan
    // anchas y el borde salga fino. En silencio queda una banda plana del
    // alto mínimo, así la barra siempre tiene relleno detrás.
    readonly property list<point> mareaEdge: {
        const pts = [];
        const w = root.width;
        if (!root.mareaStyle || w <= 0)
            return pts;
        const count = Math.max(2, root.barCount);
        const levels = [];
        for (let i = 0; i < count; ++i) {
            let v = i < root.levels.length ? Number(root.levels[i]) : 0;
            if (!isFinite(v))
                v = 0;
            v = Math.max(0, Math.min(1, v));
            v = Math.min(1, Math.pow(Math.min(1, v * root.mareaGain),
                root.mareaGamma));
            levels.push(v);
        }
        const curve = SpectrumMath.smoothCurve(levels, 8);
        if (curve.length < 2)
            return pts;
        const edgeHalf = Math.max(0, root.mareaEdgeWidth) * 0.5;
        const minH = Math.max(0, root.mareaMinHeight);
        const maxH = Math.max(minH, root.mareaMaxHeight);
        const minY = Math.min(maxH - edgeHalf,
            Math.max(edgeHalf, minH));
        const maxY = Math.max(minY, maxH - edgeHalf);
        for (let i = 0; i < curve.length; ++i) {
            const v = Math.max(0, Math.min(1, curve[i]));
            const x = (i * w) / (curve.length - 1);
            pts.push(Qt.point(x, minY + v * (maxY - minY)));
        }
        return pts;
    }

    // Relleno del Modo Marea: cierra la curva por el borde superior (y=0).
    readonly property list<point> mareaFill: {
        const pts = [];
        const w = root.width;
        const curve = root.mareaEdge;
        if (!root.mareaStyle || w <= 0 || curve.length < 2)
            return pts;
        pts.push(Qt.point(0, 0));
        for (let i = 0; i < curve.length; ++i)
            pts.push(curve[i]);
        pts.push(Qt.point(w, 0));
        pts.push(Qt.point(0, 0));
        return pts;
    }

    // ── Modo Marea ────────────────────────────────────────────────────
    // Relleno y borde en Shapes separados: el relleno queda debajo y el
    // trazo de énfasis encima, sin que la marea lo tape.
    Shape {
        id: mareaShape
        anchors.fill: parent
        visible: root.mareaStyle
        antialiasing: true
        smooth: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.mareaColor
            strokeColor: "transparent"

            PathPolyline {
                path: root.mareaFill
            }
        }
    }

    Shape {
        id: mareaEdgeShape
        anchors.fill: parent
        visible: root.mareaStyle
        antialiasing: true
        smooth: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.mareaEdgeColor
            strokeWidth: root.mareaEdgeWidth
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: root.mareaEdge
            }
        }
    }

    // ── Modo onda ─────────────────────────────────────────────────────
    // Relleno y trazo van en Shapes separados, no en dos ShapePath del
    // mismo Shape: ahí el orden de dibujado no es el que se declara y el
    // relleno se ponía encima de la onda tapándola. Como son dos Items
    // hermanos, el de abajo se pinta primero.
    //
    // El relleno se cierra por abajo con una recta, pero como no lleva
    // trazo ese borde no se ve. El trazo dibuja sólo la onda, así que
    // tampoco saca líneas rectas en los laterales.
    Shape {
        id: waveFillShape
        anchors.fill: parent
        visible: root.waveStyle && root.hasActivity

        ShapePath {
            // El color de acento del tema, translúcido. El trazo se anula
            // explícitamente: por defecto el ShapePath pinta un borde.
            fillColor: Qt.alpha(Theme.m3Primary, 0.34)
            strokeColor: "transparent"

            PathPolyline {
                path: root.waveFill
            }
        }
    }

    Shape {
        id: wave
        anchors.fill: parent
        visible: root.waveStyle && root.hasActivity

        ShapePath {
            // Sólo la onda, en el color de acento. Sin relleno.
            fillColor: "transparent"
            strokeColor: Theme.m3Primary
            strokeWidth: 1.5
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: root.waveStroke
            }
        }
    }

    Row {
        anchors.fill: parent
        anchors.leftMargin: root.barInset
        anchors.rightMargin: root.barInset
        spacing: root.barSpacing
        visible: !root.waveStyle && !root.symmetric && !root.solidStyle
            && !root.mareaStyle && root.hasActivity

        Repeater {
            model: root.rowBars

            delegate: Rectangle {
                id: bar

                readonly property real level: index < root.shownLevels.length
                    ? root.shownLevels[index]
                    : 0

                width: (parent.width - (root.rowBars - 1) * parent.spacing)
                    / Math.max(1, root.rowBars)
                height: Math.max(2, level * parent.height)
                anchors.bottom: parent.bottom
                radius: Math.min(root.barRadius, width / 2)
                color: SpectrumMath.mixColor(
                    Theme.m3Primary, Theme.m3Tertiary, index, root.rowBars)
            }
        }
    }

    // ── Barras sólidas ────────────────────────────────────────────────
    // Barras finas y numerosas con el degradado del modo compacto, sin
    // transparencia ni desvanecido. Crecen sólo hacia arriba y la base se
    // alarga más allá del borde inferior para que último redondeo quede
    // recortado por la pantalla y no se note de dónde nacen.
    Item {
        id: solidBars
        anchors.fill: parent
        // Sin sonido (silencio o pausa) no deja rastro de barras mínimas.
        visible: root.solidStyle && root.hasActivity

        readonly property int totalBars: Math.max(1, root.rowBars)
        readonly property real pitch: width / totalBars
        readonly property real barWidth: Math.max(2, pitch * 0.70)
        readonly property real maxBarHeight: height * 0.86

        Repeater {
            model: solidBars.totalBars

            delegate: Rectangle {
                id: solidBar
                required property int index

                readonly property real level: index < root.shownLevels.length
                    ? root.shownLevels[index]
                    : 0
                // La altura visible nunca baja de medio ancho: así la
                // cápsula conserva el radio superior y su base queda
                // siempre fuera del borde de la pantalla.
                readonly property real visibleHeight: Math.max(
                    solidBars.barWidth / 2,
                    SpectrumMath.sideHeight(level) * solidBars.maxBarHeight)

                // Las bandas en silencio no se dibujan: evita la fila de
                // muñones pegados al borde cuando no suena nada.
                visible: level > 0.01
                x: index * solidBars.pitch
                    + (solidBars.pitch - solidBars.barWidth) / 2
                width: solidBars.barWidth
                height: visibleHeight + width / 2
                y: solidBars.height - visibleHeight
                radius: width / 2
                color: SpectrumMath.mixColor(
                    Theme.m3Primary, Theme.m3Tertiary,
                    index, solidBars.totalBars)
            }
        }
    }

    // ── Modo lateral: barras simétricas de los dos lados ───────────────
    // Cada lado lleva las 32 bandas del espectro como barras verticales que
    // crecen hacia arriba y hacia abajo desde la línea central. La opacidad
    // se desvanece hacia el centro para dejar la carátula despejada. El
    // componente ocupa toda la tarjeta y el panel lo coloca detrás del
    // álbum y del título.
    Item {
        id: sideBars
        anchors.fill: parent
        visible: root.symmetric
        // En pausa el visualizador desaparece del todo en vez de quedarse
        // como una fila de puntos: se funde y deja sólo la carátula.
        opacity: root.playing ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
        }

        // La mitad de barras por lado con el doble de grosor: los pares de
        // bandas de cava se promedian y las barras se notan mucho mejor sin
        // perder el degradado ni la simetría.
        readonly property int barsPerSide: Math.max(1, Math.ceil(root.barCount / 2))
        readonly property int totalBars: barsPerSide * 2
        readonly property real pitch: width / Math.max(1, totalBars)
        readonly property real barWidth: Math.max(6, pitch * 0.80)
        readonly property real maxBarHeight: height * 0.86
        readonly property real centerY: height * 0.5

        Repeater {
            model: sideBars.totalBars

            delegate: Rectangle {
                id: sideBar
                required property int index

                readonly property bool leftSide: index < sideBars.barsPerSide
                // Cada lado recorre las bandas de fuera hacia el centro;
                // así los dos lados no son un espejo exacto y se mueven
                // como un visualizador estéreo.
                readonly property int band: (leftSide
                    ? index
                    : index - sideBars.barsPerSide) * 2
                readonly property real level: {
                    const first = band < root.levels.length
                        ? root.levels[band] : 0;
                    const second = band + 1 < root.levels.length
                        ? root.levels[band + 1] : 0;
                    return (first + second) / 2;
                }

                x: index * sideBars.pitch
                    + (sideBars.pitch - sideBars.barWidth) / 2
                width: sideBars.barWidth
                height: Math.max(4,
                    SpectrumMath.sideHeight(level) * sideBars.maxBarHeight)
                y: sideBars.centerY - height / 2
                radius: width / 2
                opacity: SpectrumMath.sideOpacity(index, sideBars.totalBars)
                color: SpectrumMath.mixColor(
                    Theme.m3Primary, Theme.m3Tertiary,
                    index, sideBars.totalBars)
            }
        }
    }
}
