import QtQuick
import "../../theme"

/*
  Oleaje Cristal en GPU — la misma ola de Oleaje, pero esculpida en vidrio.

  Conserva los cuatro armónicos, la fase integrada por la CPU a 60 Hz y la
  amplitud que siguen a graves y agudos; el cuerpo deja de ser opaco y pasa
  a ser una lámina de cristal translúcida, teñida junto a la cresta y más
  clara hacia el fondo, con bisel iluminado, filo perla, cáustica interior,
  eco de refracción, dispersión sutil y grano estático. Los colores salen
  de la paleta efectiva y el Timer se pausa cuando el visualizador no se ve.
*/
Item {
    id: root

    property bool active: false
    property bool playing: false
    // Grosor de la ola: fracción máxima del alto que puede alcanzar la
    // cresta con los graves a tope (0.72 = la altura de siempre).
    property real thickness: 0.72
    // Mejoras comunes: sensibilidad, envolventes y color propio/tema.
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

    // Envolventes y fase: lo único que la CPU actualiza.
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
            : 0.033;
        root.lastTick = now;

        const lv = feed.levels;
        const n = lv.length;

        let bassSum = 0;
        const bassN = Math.max(1, Math.floor(n * 0.22));
        for (let i = 0; i < bassN; ++i)
            bassSum += Number(lv[i]) || 0;
        const bassTarget = Math.min(1, (bassSum / bassN) * 3.2);

        let trebleSum = 0;
        const trebleStart = Math.max(bassN, Math.floor(n * 0.62));
        for (let i = trebleStart; i < n; ++i)
            trebleSum += Number(lv[i]) || 0;
        const trebleTarget = n - trebleStart > 0
            ? Math.min(1, (trebleSum / (n - trebleStart)) * 4.0)
            : 0;

        root.bass += (bassTarget - root.bass)
            * (bassTarget > root.bass ? 0.34 : 0.06);
        root.treble += (trebleTarget - root.treble)
            * (trebleTarget > root.treble ? 0.32 : 0.05);
        root.phase += dt * (1.0 + root.treble * 2.4);
    }

    ShaderEffect {
        anchors.fill: parent
        property real uPhase: root.phase
        property real uSpan: 0.10
            + (Math.max(0.10, Math.min(0.90, root.thickness)) - 0.10)
            * Math.pow(root.bass, 0.85)
        property real uPixelH: Math.max(1, height)
        property real uW: Math.max(1, width)
        property real uH: Math.max(1, height)
        property color uPrimary: palette.primary
        property color uSecondary: palette.secondary
        property color uTertiary: palette.tertiary
        property color uSurface: palette.surface

        vertexShader: "glassswell.vert.qsb"
        fragmentShader: "glassswell.frag.qsb"
    }
}
