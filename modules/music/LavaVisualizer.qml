import QtQuick
import "../../theme"

/*
  Lava / Metaballs en GPU — burbujas de lava que hierven con los graves.

  La CPU sólo integra fase y envolventes (energía, graves, agudos); el
  shader suma seis campos metaball y pinta el cuerpo, el núcleo caliente y
  el halo por píxel.

  Mejoras comunes: sensibilidad/ganancia, ataque/caída, color propio o
  del tema y Timer pausado cuando el visualizador no se ve.
*/
Item {
    id: root

    property bool active: false
    property bool playing: false
    // Tamaño de las burbujas (0.5..1.5) y velocidad de la animación.
    property real scale: 1.0
    property real speed: 1.0

    // Mejoras comunes.
    property real gain: 1.0
    property real attack: 0.45
    property real release: 0.35
    property bool useCustomColor: false
    property color customColor: "#ff7a5c"

    VisualizerPalette {
        id: palette
        useCustom: root.useCustomColor
        customColor: root.customColor
    }

    LevelsSource {
        id: feed
        active: root.active
        playing: root.playing
        bars: 64
        gain: root.gain
        attack: root.attack
        release: root.release
    }

    property real energy: 0
    property real bass: 0
    property real treble: 0
    property real phase: 0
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

    function tick() {
        const now = Date.now() / 1000;
        const dt = root.lastTick > 0
            ? Math.min(0.1, Math.max(0.004, now - root.lastTick))
            : 0.034;
        root.lastTick = now;

        const lv = feed.levels;
        const n = lv.length;
        let sum = 0;
        let bassSum = 0;
        let bassN = 0;
        let trebleSum = 0;
        let trebleN = 0;
        const bassEnd = Math.max(1, Math.floor(n * 0.22));
        const trebleStart = Math.max(bassEnd, Math.floor(n * 0.62));
        for (let i = 0; i < n; ++i) {
            const v = Number(lv[i]) || 0;
            sum += v;
            if (i < bassEnd) {
                bassSum += v;
                bassN += 1;
            }
            if (i >= trebleStart) {
                trebleSum += v;
                trebleN += 1;
            }
        }
        const mean = n > 0 ? sum / n : 0;
        const energyT = Math.min(1, Math.pow(mean * 3.2, 0.9));
        const bassT = bassN > 0 ? Math.min(1, (bassSum / bassN) * 3.4) : 0;
        const trebleT = trebleN > 0 ? Math.min(1, (trebleSum / trebleN) * 4.0) : 0;

        const up = 0.26;
        const down = 0.06;
        root.energy += (energyT - root.energy)
            * (energyT > root.energy ? up : down);
        root.bass += (bassT - root.bass) * (bassT > root.bass ? 0.34 : 0.06);
        root.treble += (trebleT - root.treble)
            * (trebleT > root.treble ? 0.30 : 0.05);
        root.phase += dt * Math.max(0.1, root.speed)
            * (0.45 + 0.85 * root.bass);
    }

    ShaderEffect {
        anchors.fill: parent

        property real uW: Math.max(1, width)
        property real uH: Math.max(1, height)
        property real uPhase: root.phase
        property real uEnergy: root.energy
        property real uBass: root.bass
        property real uTreble: root.treble
        property real uScale: root.scale
        property color uPrimary: palette.primary
        property color uTertiary: palette.tertiary
        property color uSecondary: palette.secondary

        vertexShader: "lava.vert.qsb"
        fragmentShader: "lava.frag.qsb"
    }
}
