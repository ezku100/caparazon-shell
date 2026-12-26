import QtQuick
import "../../theme"

/*
  Retrowave en GPU — paisaje synthwave con sol, montañas y rejilla.

  La CPU sólo integra fase y envolventes (energía y graves); el shader
  pinta el cielo degradado, el sol con bandas, las montañas, el horizonte
  y la rejilla en perspectiva que avanza con el ritmo.

  Mejoras comunes: sensibilidad/ganancia, ataque/caída, color propio o
  del tema y Timer pausado cuando el visualizador no se ve.
*/
Item {
    id: root

    property bool active: false
    property bool playing: false
    // Velocidad de avance de la rejilla y del pulso.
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
        const bassEnd = Math.max(1, Math.floor(n * 0.22));
        for (let i = 0; i < n; ++i) {
            const v = Number(lv[i]) || 0;
            sum += v;
            if (i < bassEnd) {
                bassSum += v;
                bassN += 1;
            }
        }
        const mean = n > 0 ? sum / n : 0;
        const energyT = Math.min(1, Math.pow(mean * 3.2, 0.9));
        const bassT = bassN > 0 ? Math.min(1, (bassSum / bassN) * 3.4) : 0;

        root.energy += (energyT - root.energy)
            * (energyT > root.energy ? 0.28 : 0.06);
        root.bass += (bassT - root.bass) * (bassT > root.bass ? 0.34 : 0.06);
        root.phase += dt * Math.max(0.1, root.speed)
            * (0.55 + 0.90 * root.bass);
    }

    ShaderEffect {
        anchors.fill: parent

        property real uW: Math.max(1, width)
        property real uH: Math.max(1, height)
        property real uPhase: root.phase
        property real uEnergy: root.energy
        property real uBass: root.bass
        property color uPrimary: palette.primary
        property color uTertiary: palette.tertiary
        property color uSecondary: palette.secondary

        vertexShader: "retrowave.vert.qsb"
        fragmentShader: "retrowave.frag.qsb"
    }
}
