import QtQuick
import "../../theme"

/*
  Aurora en GPU — cintas de luz que ondean sobre el borde inferior.

  Tres "cortinas" de color (primario, terciario y secundario) cuya
  amplitud y velocidad siguen la energía de los graves y los agudos.
  La CPU sólo integra la fase y la energía (dos floats a 60 Hz); la forma
  de las cintas, su encaje en la franja y el gradiente que se apaga en
  los bordes se calculan por píxel en la GPU, así que el coste de CPU es
  despreciable y escala igual en gráficos integrados.
*/
Item {
    id: root

    property bool active: false
    property bool playing: false

    LevelsSource {
        id: feed
        active: root.active
        playing: root.playing
        bars: 64
        gain: root.gain
        attack: root.attack
        release: root.release
    }

    // Mejoras comunes: sensibilidad, envolventes, color y velocidad; las
    // propias de Aurora: grosor/altura, nº de cintas y respuesta de agudos.
    property real gain: 1.0
    property real attack: 0.45
    property real release: 0.35
    property bool useCustomColor: false
    property color customColor: "#ff7a5c"
    property real thickness: 1.0
    property int ribbons: 3
    property real speed: 1.0
    property real treble: 0

    VisualizerPalette {
        id: palette
        useCustom: root.useCustomColor
        customColor: root.customColor
    }

    property real phase: 0
    property real energy: 0
    property real lastTick: 0

    Timer {
        interval: 16
        repeat: true
        running: root.active && root.visible
        onTriggered: root.tick()
    }

    Connections {
        target: feed
        function onLevelsChanged() {
            root.tick();
        }
    }

    function smooth(current, target, up, down) {
        return current + (target - current) * (target > current ? up : down);
    }

    function tick() {
        const now = Date.now() / 1000;
        const dt = root.lastTick > 0
            ? Math.min(0.1, Math.max(0.004, now - root.lastTick))
            : 0.033;
        root.lastTick = now;

        const lv = feed.levels;
        const n = lv.length;
        let bass = 0;
        const bassN = Math.min(10, n);
        for (let i = 0; i < bassN; ++i)
            bass += Number(lv[i]) || 0;
        bass = bassN > 0 ? bass / bassN : 0;

        let treble = 0;
        let trebleN = 0;
        const from = Math.floor(n * 0.6);
        for (let i = from; i < n; ++i) {
            treble += Number(lv[i]) || 0;
            trebleN += 1;
        }
        treble = trebleN > 0 ? treble / trebleN : 0;

        root.energy = root.smooth(root.energy,
            Math.min(1, Math.pow(bass * 1.6, 0.9)), 0.16, 0.05);
        root.treble = root.smooth(root.treble,
            Math.min(1, treble * 4.0), 0.22, 0.06);
        root.phase += dt * root.speed * (0.45 + treble * 1.7);
    }

    ShaderEffect {
        anchors.fill: parent

        property real uPhase: root.phase
        property real uEnergy: root.energy
        property real uTreble: root.treble
        property real uPixelH: Math.max(1, height)
        property int uRibbons: root.ribbons
        property real uThickness: root.thickness
        property color uPrimary: palette.primary
        property color uTertiary: palette.tertiary
        property color uSecondary: palette.secondary

        vertexShader: "aurora.vert.qsb"
        fragmentShader: "aurora.frag.qsb"
    }
}
