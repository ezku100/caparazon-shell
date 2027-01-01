import Quickshell
import Quickshell.Io
import QtQuick
import "../../theme"
import "SpectrumMath.js" as SpectrumMath

/*
  Espectro de audio del modo compacto de Música y base de los estilos de
  fondo Escamas, Mareas y Núcleo, además del Modo Marea.

  La CPU sólo lee waves.json, suaviza los niveles con SpectrumMath y avanza
  la energía/fase de Modo Marea; todo el dibujo (barras, ondas, sólidas,
  las siete variantes de Marea y las barras laterales del compacto) lo hace
  `spectrum.frag` por píxel a partir de una textura de datos de 128 celdas.
  No queda ningún Shape ni Rectangle de pintura por frame.

  El sampler sólo corre mientras `active` es true y el Timer se pausa si el
  item no está visible. `playing` decide si las barras muestran el espectro
  o decaen a cero.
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
    // hacia abajo. Sus siete efectos los resuelve el shader.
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

    // Mejoras comunes: sensibilidad, ataque/caída y color propio o del tema.
    property real gain: 1.0
    property real attack: SpectrumMath.ATTACK
    property real release: SpectrumMath.RELEASE
    property bool useCustomColor: false
    property color customColor: "#ff7a5c"

    VisualizerPalette {
        id: palette
        useCustom: root.useCustomColor
        customColor: root.customColor
    }

    readonly property int mareaEffectIndex:
        root.mareaEffect === "bajamar" ? 1
        : root.mareaEffect === "orilla" ? 2
        : root.mareaEffect === "halo" ? 3
        : root.mareaEffect === "bicolor" ? 4
        : root.mareaEffect === "pulso" ? 5
        : root.mareaEffect === "rompeolas" ? 6
        : root.mareaEffect === "nieve" ? 7
        : 0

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
        watchChanges: false
        printErrors: false

        JsonAdapter {
            id: wavesAdapter
            property list<int> spec: []
        }
    }

    // A 30 fps como publica el sampler: a 12 el espectro se veía a saltos.
    // En Modo Marea la ola baja a 20 fps: el movimiento es lento y la fase
    // se integra igual. Una lectura por tick: el tick recarga él mismo
    // waves.json. El Timer se pausa si la ventana no se ve.
    Timer {
        running: root.active && root.visible && !GameMode.active
        interval: root.mareaStyle ? 50 : 33
        repeat: true
        onTriggered: {
            waves.reload();
            const next = SpectrumMath.nextLevels(
                wavesAdapter.spec, root.levels, root.playing,
                root.barCount, root.attack, root.release);
            const g = Number(root.gain);
            if (isFinite(g) && g !== 1.0) {
                for (let i = 0; i < next.length; ++i)
                    next[i] = Math.min(1, Math.max(0, next[i] * g));
            }
            root.levels = next;
            if (root.mareaStyle)
                root.tickMarea();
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

    // Textura de datos de 128 celdas: los niveles que come el shader.
    readonly property var texLevels: {
        const src = root.shownLevels;
        const packed = new Array(128);
        for (let i = 0; i < 128; ++i)
            packed[i] = i < src.length ? Number(src[i]) || 0 : 0;
        return packed;
    }

    // Hay actividad si alguna banda está por encima del suelo. Sin música
    // los niveles caen a cero y la onda desaparece.
    readonly property bool hasActivity: {
        for (let i = 0; i < root.levels.length; ++i) {
            if (root.levels[i] > 0.01)
                return true;
        }
        return false;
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

    LevelsTexture {
        id: spectrumTexture
        active: root.active
        levels: root.texLevels
        rows: 1
    }

    ShaderEffect {
        id: spectrumEffect
        anchors.fill: parent

        visible: root.mareaStyle || root.symmetric || root.hasActivity
        opacity: root.symmetric ? (root.playing ? 1 : 0) : 1

        Behavior on opacity {
            NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
        }

        property var uData: spectrumTexture.texture
        property int uMode: root.mareaStyle ? 3
            : root.symmetric ? 4
            : root.waveStyle ? 1
            : root.solidStyle ? 2 : 0
        property int uEffect: root.mareaEffectIndex
        property int uHasActivity: root.hasActivity ? 1 : 0
        property real uW: Math.max(1, width)
        property real uH: Math.max(1, height)
        property real uInset: root.barInset
        property real uSpacing: root.barSpacing
        property real uRadius: root.barRadius
        property real uWidthRatio: root.barWidthRatio
        property real uRounding: root.barRounding
        property real uSolidWidth: root.solidWidthRatio
        property real uSolidRounding: root.solidRounding
        property real uWaveAmp: root.waveAmplitude
        property real uBarHeightRatio: root.barHeightRatio
        property real uCount: root.symmetric ? root.barCount : root.rowBars
        property real uDataCount: root.symmetric
            ? Math.max(1, root.levels.length)
            : Math.max(1, root.shownLevels.length)
        property real uMinH: root.mareaMinHeight
        property real uMaxH: root.mareaMaxHeight
        property real uEdgeW: root.mareaEdgeWidth
        property real uGlowW: root.mareaGlowWidth
        property real uGlowOp: root.mareaGlowOpacity
        property real uPhase: root.mareaPhase
        property real uPulse: root.mareaPulse
        property real uBass: root.mareaBass
        property real uTreble: root.mareaTreble
        property real uBeat: root.mareaBeat
        property color uPrimary: palette.primary
        property color uTertiary: palette.tertiary
        property color uMareaColor: root.mareaColor
        property color uMareaEdge: root.useCustomColor
            ? palette.primary : root.mareaEdgeColor
        property color uMareaTertiary: root.useCustomColor
            ? palette.tertiary : root.mareaTertiaryColor

        vertexShader: "spectrum.vert.qsb"
        fragmentShader: "spectrum.frag.qsb"
    }
}
