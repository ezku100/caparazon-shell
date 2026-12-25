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

    // Grosor configurable de las barras: fracción del paso entre barras
    // (0 = conservar barSpacing/barRadius de siempre). El redondeo va de
    // 0 (cuadrada) a 1 (cápsula completa).
    property real barWidthRatio: 0
    property real barRounding: -1
    // Altura máxima de las barras (fracción del alto): < 1 deja aire
    // arriba para que los picos no toquen el borde de la franja.
    property real barHeightRatio: 1.0

    // Equivalente para las barras sólidas del visualizador de fondo.
    property real solidWidthRatio: 0.70
    property real solidRounding: 1.0

    // Altura máxima de la onda (fracción del alto). 0.9 = la de siempre.
    property real waveAmplitude: 0.9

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

    // Modo Marea: una ola rellena anclada al borde superior y creciendo
    // hacia abajo. Se dibuja en una sola figura Shape (un paso de render),
    // con muestreo denso proporcional al ancho (~4 px entre puntos) y un
    // trazo continuo de 2 px. El relleno se traslapa por dentro del borde y
    // a los lados para que no asomen rendijas ni rebabas claras.
    property bool mareaStyle: false
    // Efecto de la ola de Modo Marea: "ola", "bajamar", "orilla", "halo",
    // "bicolor", "pulso" o "rompeolas".
    property string mareaEffect: "ola"
    property real mareaMinHeight: Theme.barHeight
    property real mareaMaxHeight: Math.round(Theme.barHeight * 1.5)
    property color mareaColor: Theme.m3Surface
    property color mareaEdgeColor: Theme.m3Primary
    property color mareaTertiaryColor: Theme.m3Tertiary
    property real mareaEdgeWidth: 2
    property real mareaGlowWidth: 4
    property real mareaGlowOpacity: 0.12
    // Fase y energía suavizadas que animan la ola (las actualiza el timer).
    property real mareaPhase: 0
    property real mareaBass: 0
    property real mareaTreble: 0
    // Pulso de golpe: sube a 1 con un ataque de graves y decae suave. Lo
    // usa el efecto "pulso" para ensanchar/iluminar la cresta.
    property real mareaBeat: 0
    property double mareaLastTick: 0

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
        onTriggered: {
            root.levels = SpectrumMath.nextLevels(
                wavesAdapter.spec, root.levels, root.playing,
                root.barCount, SpectrumMath.ATTACK, SpectrumMath.RELEASE)
            if (root.mareaStyle)
                root.tickMarea()
        }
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
                (i * w) / (curve.length - 1),
                h - curve[i] * h * root.waveAmplitude));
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


    // Energía suavizada de los graves: sube la amplitud de la ola.
    // Exponente suave para que responda rápido al bajo y gane presencia.
    readonly property real mareaPulse: Math.min(1,
        Math.pow(Math.max(0, root.mareaBass), 0.55) * 1.5)

    // Un tick de Marea: calcula la energía de graves (extremo grave del
    // espectro) y agudos (extremo agudo), las suaviza y avanza la fase.
    // Los graves suben la amplitud; los agudos aceleran el movimiento.
    function tickMarea() {
        const now = Date.now();
        const dt = root.mareaLastTick > 0
            ? Math.min(0.1, Math.max(0.008, (now - root.mareaLastTick) / 1000))
            : 0.033;
        root.mareaLastTick = now;

        let bassSum = 0;
        let bassCount = 0;
        let trebleSum = 0;
        let trebleCount = 0;
        const levels = root.levels;
        const n = levels.length;
        if (n > 0) {
            const bassEnd = Math.max(1, Math.floor(n * 0.22));
            for (let i = 0; i < bassEnd; ++i) {
                bassSum += Number(levels[i]) || 0;
                bassCount += 1;
            }
            const trebleStart = Math.max(bassEnd, Math.floor(n * 0.62));
            for (let i = trebleStart; i < n; ++i) {
                trebleSum += Number(levels[i]) || 0;
                trebleCount += 1;
            }
        }
        const bassTarget = bassCount > 0
            ? Math.min(1, (bassSum / bassCount) * 3.4) : 0;
        const trebleTarget = trebleCount > 0
            ? Math.min(1, (trebleSum / trebleCount) * 4.0) : 0;
        // Detección sencilla de golpe: un salto de graves con umbral y
        // enfriamiento para no retitilar en cada frame de un bajo sostenido.
        const bassRise = bassTarget - root.mareaBass;
        if (bassTarget > 0.42 && bassRise > 0.08 && root.mareaBeat < 0.35)
            root.mareaBeat = 1;
        else
            root.mareaBeat = Math.max(0, root.mareaBeat - dt * 2.8);
        root.mareaBass += (bassTarget - root.mareaBass)
            * (bassTarget > root.mareaBass ? 0.38 : 0.06);
        root.mareaTreble += (trebleTarget - root.mareaTreble)
            * (trebleTarget > root.mareaTreble ? 0.32 : 0.05);

        // En silencio (agudos a cero) la deriva sigue siendo lenta pero
        // perceptible; los agudos aceleran el avance.
        const speed = 1.0 + root.mareaTreble * 2.4;
        root.mareaPhase += dt * speed;
    }

    // Altura de la onda en t (0..1 a lo ancho, con 4 px de margen a cada
    // lado). Cuatro frecuencias distintas evitan que el patrón se repita
    // y dan a la ola más ondulaciones visibles.
    function mareaY(t, phase) {
        const h = root.height;
        const lineW = Math.max(1, root.mareaEdgeWidth);
        const minH = Math.max(0, Math.min(h, Math.round(root.mareaMinHeight)));
        const maxH = Math.max(minH,
            Math.min(h, Math.round(root.mareaMaxHeight)));
        const topY = minH;
        const bottomY = Math.max(topY, maxH - lineW * 0.5);
        const midY = (topY + bottomY) * 0.5;
        const beatAmp = root.mareaEffect === "pulso"
            ? 1 + 0.28 * root.mareaBeat : 1;
        const amp = (bottomY - topY) * 0.5
            * (0.42 + 0.58 * root.mareaPulse) * beatAmp;
        const wave =
            0.36 * Math.sin(2 * Math.PI * 4 * t + phase)
            + 0.28 * Math.sin(2 * Math.PI * 7 * t - phase * 1.31 + 0.9)
            + 0.21 * Math.sin(2 * Math.PI * 13 * t + phase * 0.73 + 1.7)
            + 0.15 * Math.sin(2 * Math.PI * 19 * t - phase * 1.9 + 3.4);
        const norm = Math.max(-1, Math.min(1, wave * 1.3));
        return Math.max(topY, Math.min(bottomY, midY + norm * amp));
    }

    // Puntos de la curva: muestreo denso proporcional al ancho (un punto
    // cada ~4 px, entre 192 y 640). Antes eran 64 puntos para 19 ciclos de
    // onda: apenas 3 muestras por ciclo, y el trazo salía facetado y
    // pixelado al moverse. La x queda fraccionaria para que el
    // antialiasing y el trazo de 2 px no bailen entre píxeles enteros.
    function mareaControlPoints() {
        const pts = [];
        const w = root.width;
        const h = root.height;
        if (!root.mareaStyle || w <= 0 || h <= 0)
            return pts;
        const phase = root.mareaPhase;
        const count = Math.max(192, Math.min(640, Math.round(w / 4)));
        for (let i = 0; i < count; ++i) {
            const t = i / (count - 1);
            pts.push({
                x: -4 + (w + 8) * t,
                y: root.mareaY(t, phase)
            });
        }
        return pts;
    }

    // Curva muestreada una sola vez por frame; el relleno y el trazo la
    // comparten para no recalcularla 30 veces por tick.
    readonly property var mareaPoints: root.mareaControlPoints()

    // Relleno de la ola: de la parte superior (y=-1, para no dejar rendija
    // en el borde) hasta pasar por debajo de la línea y de su brillo, y de
    // x=-4 a w+8. Así el trazo se apoya siempre en el relleno opaco y su
    // antialiasing no se mezcla con el fondo claro, que dejaba píxeles
    // blanquecinos entre el borde y el fondo.
    readonly property list<point> mareaFillPath: {
        const path = [];
        const w = root.width;
        const h = root.height;
        if (!root.mareaStyle || w <= 0 || h <= 0)
            return path;
        const curve = root.mareaPoints;
        if (!curve || curve.length < 2)
            return path;
        const lineW = Math.max(1, root.mareaEdgeWidth);
        const underlap = Math.max(lineW, root.mareaGlowWidth) * 0.5 + 1;
        path.push(Qt.point(-4, -1));
        for (let i = 0; i < curve.length; ++i) {
            path.push(Qt.point(curve[i].x,
                Math.min(h, curve[i].y + underlap)));
        }
        path.push(Qt.point(curve[curve.length - 1].x, -1));
        return path;
    }

    // Trazo continuo de la curva (un solo PathPolyline para la línea y
    // otro para su brillo). Partir el trazo en tramos por el degradado
    // hacía que se vieran juntas y desgarros al moverse.
    readonly property list<point> mareaStrokePath: {
        const pts = [];
        const curve = root.mareaPoints;
        if (!curve || curve.length < 2)
            return pts;
        for (let i = 0; i < curve.length; ++i)
            pts.push(Qt.point(curve[i].x, curve[i].y));
        return pts;
    }

    // Efecto "rompeolas": la barra recta sólida ocupa el alto normal de
    // la barra y el Oleaje se dibuja colgando de su borde inferior, en el
    // espacio restante hasta el máximo del visualizador. El relleno va de
    // la base recta de la barra a la cresta ondulada.
    readonly property list<point> mareaDiqueFillPath: {
        const path = [];
        const w = root.width;
        const h = root.height;
        if (!root.mareaStyle || w <= 0 || h <= 0)
            return path;
        const curve = root.mareaPoints;
        if (!curve || curve.length < 2)
            return path;
        const barH = Math.max(0,
            Math.min(h, Math.round(root.mareaMinHeight)));
        path.push(Qt.point(-4, barH));
        for (let i = 0; i < curve.length; ++i)
            path.push(Qt.point(curve[i].x,
                Math.max(barH, Math.min(h, curve[i].y))));
        path.push(Qt.point(curve[curve.length - 1].x, barH));
        return path;
    }

    // Barra recta y sólida con el color de fondo del estilo activo. Un
    // filo tenue en su borde inferior y una sombra corta debajo separan la
    // barra del Oleaje que cuelga de ella, sin añadir una línea dura.
    Rectangle {
        id: mareaStraightBar
        visible: root.mareaStyle && root.mareaEffect === "rompeolas"
        x: 0
        y: 0
        width: root.width
        height: Math.max(0,
            Math.min(root.height, Math.round(root.mareaMinHeight)))
        color: root.mareaColor
    }

    Rectangle {
        id: mareaStraightBarEdge
        visible: root.mareaStyle && root.mareaEffect === "rompeolas"
        z: 2
        x: 0
        y: Math.max(0, mareaStraightBar.height - 1)
        width: root.width
        height: 1
        color: Qt.rgba(root.mareaEdgeColor.r,
            root.mareaEdgeColor.g, root.mareaEdgeColor.b, 0.38)
    }

    Rectangle {
        id: mareaStraightBarShadow
        visible: root.mareaStyle && root.mareaEffect === "rompeolas"
        z: 1
        x: 0
        y: mareaStraightBar.height
        width: root.width
        height: Math.max(0,
            Math.min(6, root.height - mareaStraightBar.height))
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop {
                position: 0
                color: Qt.rgba(0, 0, 0, 0.24)
            }
            GradientStop {
                position: 1
                color: Qt.rgba(0, 0, 0, 0)
            }
        }
    }

    // Efecto base "ola", "bajamar" y "pulso": relleno con degradado
    // vertical del color de fondo del estilo al de énfasis. Sin trazo, para
    // que el antialiasing de la curva no deje píxeles blancos.
    Shape {
        id: mareaShape
        anchors.fill: parent
        visible: root.mareaStyle && (root.mareaEffect === "ola"
            || root.mareaEffect === "bajamar"
            || root.mareaEffect === "pulso")
        antialiasing: true
        smooth: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillGradient: LinearGradient {
                x1: 0; y1: 0
                x2: 0; y2: root.height
                GradientStop { position: 0; color: root.mareaColor }
                GradientStop {
                    // Efecto "bajamar": el degradado arranca en el borde
                    // inferior de la barra normal, lo más abajo que puede
                    // quedar sin desaparecer con la ola en su punto mínimo.
                    position: root.height > 0
                        ? root.mareaEffect === "bajamar"
                            ? Math.min(1, Theme.barHeight / root.height)
                            : Math.min(1, (Theme.barHeight * 0.5) / root.height)
                        : 1
                    color: root.mareaColor
                }
                GradientStop { position: 1; color: root.mareaEdgeColor }
            }
            strokeColor: "transparent"

            PathPolyline {
                path: root.mareaFillPath
            }
        }
    }

    // Efecto "marea bicolor": el cuerpo sigue siendo el fondo del estilo y
    // la cresta pasa de acento primario a terciario.
    Shape {
        id: mareaBicolorShape
        anchors.fill: parent
        visible: root.mareaStyle && root.mareaEffect === "bicolor"
        antialiasing: true
        smooth: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillGradient: LinearGradient {
                x1: 0; y1: 0
                x2: 0; y2: root.height
                GradientStop { position: 0; color: root.mareaColor }
                GradientStop {
                    position: root.height > 0
                        ? Math.min(1, (Theme.barHeight * 0.5) / root.height)
                        : 1
                    color: root.mareaEdgeColor
                }
                GradientStop { position: 1; color: root.mareaTertiaryColor }
            }
            strokeColor: "transparent"

            PathPolyline {
                path: root.mareaFillPath
            }
        }
    }

    // Efecto "pulso de golpe": el degradado base y una cresta con halo que
    // se ensancha y aviva con cada ataque de graves.
    Shape {
        id: mareaPulseHaloShape
        anchors.fill: parent
        visible: root.mareaStyle && root.mareaEffect === "pulso"
        antialiasing: true
        smooth: true
        preferredRendererType: Shape.CurveRenderer
        opacity: 0.16 + 0.60 * root.mareaBeat

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.mareaEdgeColor
            strokeWidth: root.mareaGlowWidth + 5 * root.mareaBeat
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: root.mareaStrokePath
            }
        }
    }

    Shape {
        id: mareaPulseEdgeShape
        anchors.fill: parent
        visible: root.mareaStyle && root.mareaEffect === "pulso"
        antialiasing: true
        smooth: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: root.mareaEdgeColor
            strokeWidth: root.mareaEdgeWidth + 1.8 * root.mareaBeat
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: root.mareaStrokePath
            }
        }
    }

    // Efectos "orilla" (Cresta) y "halo" (Cresta con halo): relleno plano
    // con el color de fondo del estilo y un trazo en la cresta con el de
    // énfasis.
    Shape {
        id: mareaSolidShape
        anchors.fill: parent
        visible: root.mareaStyle && (root.mareaEffect === "orilla"
            || root.mareaEffect === "halo")
        antialiasing: true
        smooth: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: root.mareaColor
            strokeColor: "transparent"

            PathPolyline {
                path: root.mareaFillPath
            }
        }
    }

    // Halo suave bajo el trazo de "halo" (Cresta con halo).
    Shape {
        id: mareaHaloShape
        anchors.fill: parent
        visible: root.mareaStyle && root.mareaEffect === "halo"
        antialiasing: true
        smooth: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.rgba(root.mareaEdgeColor.r,
                root.mareaEdgeColor.g, root.mareaEdgeColor.b,
                Math.min(0.55, root.mareaGlowOpacity * 2.5))
            strokeWidth: root.mareaGlowWidth * 2
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: root.mareaStrokePath
            }
        }
    }

    Shape {
        id: mareaEdgeShape
        anchors.fill: parent
        visible: root.mareaStyle && (root.mareaEffect === "orilla"
            || root.mareaEffect === "halo")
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
                path: root.mareaStrokePath
            }
        }
    }

    // Efecto "rompeolas": Oleaje en el espacio restante bajo la barra
    // recta, con el degradado horizontal primario → terciario de Oleaje y
    // su cresta resaltada.
    Shape {
        id: mareaDiqueWaveShape
        anchors.fill: parent
        visible: root.mareaStyle && root.mareaEffect === "rompeolas"
        antialiasing: true
        smooth: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillGradient: LinearGradient {
                x1: 0; y1: 0
                x2: root.width; y2: 0
                GradientStop { position: 0; color: root.mareaEdgeColor }
                GradientStop { position: 1; color: root.mareaTertiaryColor }
            }
            strokeColor: "transparent"

            PathPolyline {
                path: root.mareaDiqueFillPath
            }
        }
    }

    Shape {
        id: mareaDiqueEdgeShape
        anchors.fill: parent
        visible: root.mareaStyle && root.mareaEffect === "rompeolas"
        antialiasing: true
        smooth: true
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            fillColor: "transparent"
            strokeColor: Qt.lighter(root.mareaEdgeColor, 1.30)
            strokeWidth: root.mareaEdgeWidth
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin

            PathPolyline {
                path: root.mareaStrokePath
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
        // Con grosor configurable la separación se deriva del paso para que
        // cada barra mida exactamente la fracción pedida.
        spacing: root.barWidthRatio > 0
            ? Math.max(0, width * (1 - root.barWidthRatio)
                / Math.max(1, root.rowBars - 1))
            : root.barSpacing
        visible: !root.waveStyle && !root.symmetric && !root.solidStyle
            && !root.mareaStyle && root.hasActivity

        Repeater {
            model: root.rowBars

            delegate: Rectangle {
                id: bar

                readonly property real level: index < root.shownLevels.length
                    ? root.shownLevels[index]
                    : 0

                width: root.barWidthRatio > 0
                    ? (parent.width / Math.max(1, root.rowBars))
                        * root.barWidthRatio
                    : (parent.width - (root.rowBars - 1) * parent.spacing)
                        / Math.max(1, root.rowBars)
                height: Math.max(2,
                    level * parent.height * root.barHeightRatio)
                anchors.bottom: parent.bottom
                radius: root.barRounding >= 0
                    ? width * 0.5 * root.barRounding
                    : Math.min(root.barRadius, width / 2)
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
        readonly property real barWidth: Math.max(2,
            pitch * Math.max(0.1, Math.min(1, root.solidWidthRatio)))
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
                radius: width * 0.5 * Math.max(
                    0, Math.min(1, root.solidRounding))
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
