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

    // Modo onda: una curva suave en vez de barras. Se usa de fondo en la
    // tarjeta de perfil, así que va translúcida.
    property bool waveStyle: false

    // Niveles suavizados del último frame, de 0 a 1. Es `list<real>` y no
    // `property var` por el mismo motivo que la lista de bytes: guardado en
    // una `var`, QML lo devuelve como QVariant y su conversión a JavaScript
    // revienta Quickshell 0.3.2 al recargar.
    property list<real> levels: []

    implicitHeight: 64

    onActiveChanged: {
        if (active) {
            // El propio sampler se guarda de duplicados: si ya hay uno con
            // este datadir, el nuevo se sale solo.
            feed.running = true;
        } else {
            stopSampler();
            root.levels = [];
        }
    }

    function stopSampler() {
        if (feedStop.running)
            return;

        feedStop.running = true;
    }

    // Arranca el sampler de cava.
    Process {
        id: feed
        command: [
            "python3",
            Quickshell.shellPath("modules/music/spectrumfeed.py"),
            Quickshell.env("HOME") + "/.cache/caparazon"
        ]
    }

    // Para el sampler. El patrón con corchetes no coincide con el propio
    // pkill, así que no se mata a sí mismo.
    Process {
        id: feedStop
        command: ["pkill", "-f", "spectrumfeed[.]py"]
    }

    // Los bytes que publica el sampler. La lista es `list<int>` y no
    // `property var` a propósito: con `var` el JsonAdapter entrega una
    // QVariantList y al convertirla a JavaScript Quickshell 0.3.2
    // reventaba (QJSEngine::create) cada vez que recargaba la shell.
    FileView {
        id: waves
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
            fillColor: Qt.alpha(Theme.m3Primary, 0.18)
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
        anchors.leftMargin: 16
        anchors.rightMargin: 16
        spacing: 3
        visible: !root.waveStyle

        Repeater {
            model: root.barCount

            delegate: Rectangle {
                id: bar

                readonly property real level: index < root.levels.length
                    ? root.levels[index]
                    : 0

                width: (parent.width - (root.barCount - 1) * parent.spacing)
                    / root.barCount
                height: Math.max(2, level * parent.height)
                anchors.bottom: parent.bottom
                radius: Math.min(2, width / 2)
                color: SpectrumMath.mixColor(
                    Theme.m3Primary, Theme.m3Tertiary, index, root.barCount)
            }
        }
    }
}
