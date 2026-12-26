import QtQuick
import "../../theme"

/*
  Lluvia digital en GPU — columnas de glifos que caen al ritmo.

  La CPU sólo integra la fase y la envolvente de energía; el shader pinta
  las columnas, la cola de cada estela, los glifos y el brillo por banda
  leída de una textura de datos de 128 celdas.

  Mejoras comunes: sensibilidad/ganancia, ataque/caída, color propio o
  del tema y Timer pausado cuando el visualizador no se ve.
*/
Item {
    id: root

    property bool active: false
    property bool playing: false
    // Densidad de columnas (0..1) y velocidad de caída.
    property real density: 0.6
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
    property real phase: 0
    property real lastTick: 0

    readonly property var texLevels: {
        const packed = new Array(128).fill(0);
        const lv = feed.levels;
        const n = Math.min(128, lv.length);
        for (let i = 0; i < n; ++i)
            packed[i] = Math.max(0, Math.min(1, Number(lv[i]) || 0));
        return packed;
    }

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
        let sum = 0;
        for (let i = 0; i < lv.length; ++i)
            sum += Number(lv[i]) || 0;
        const mean = lv.length > 0 ? sum / lv.length : 0;
        const target = Math.min(1, Math.pow(mean * 3.2, 0.9));
        root.energy += (target - root.energy)
            * (target > root.energy ? 0.28 : 0.06);
        root.phase += dt * Math.max(0.1, root.speed)
            * (0.55 + 0.95 * root.energy);
    }

    LevelsTexture {
        id: dataTexture
        active: root.active
        levels: root.texLevels
        rows: 1
    }

    ShaderEffect {
        anchors.fill: parent

        property var uData: dataTexture.texture
        property real uW: Math.max(1, width)
        property real uH: Math.max(1, height)
        property real uPhase: root.phase
        property real uEnergy: root.energy
        property real uDensity: root.density
        property color uPrimary: palette.primary
        property color uTertiary: palette.tertiary
        property color uSecondary: palette.secondary

        vertexShader: "rain.vert.qsb"
        fragmentShader: "rain.frag.qsb"
    }
}
