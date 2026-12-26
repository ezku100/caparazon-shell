import QtQuick
import "../../theme"

/*
  Oleaje en GPU — una ola opaca con degradado, al estilo de la Marea del
  modo superior, pero para el borde inferior del escritorio.

  La cresta es la misma curva de siempre (senos desfasados con tanh para
  que no salgan picos planos): la amplitud sigue a los graves y la
  velocidad a los agudos. Antes la pintaba un Canvas por CPU (el relleno a
  pantalla completa ahogaba la shell); ahora la dibuja un ShaderEffect:
  la CPU sólo integra la fase y las envolventes (unos pocos floats a
  60 Hz) y el píxel entero lo pinta la GPU cada frame del compositor, así
  que es fluido también en gráficos integrados.

  Los colores son uniformes vivos: al cambiar el estilo de color la ola
  se repinta sola con la paleta nueva.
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

    // Envolventes y fase: lo único que la CPU actualiza. La GPU hace el
    // resto por píxel.
    property real bass: 0
    property real treble: 0
    property real phase: 0
    property real lastTick: 0

    // Bucle de fotogramas propio: el paso del tiempo no lo marca el
    // sampler. Si la publicación de niveles se atasca un instante, la ola
    // sigue rodando a la misma velocidad (el avance integra dt).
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
        // El rectángulo entero es el lienzo (el shader cubre todo el
        // item, en cualquier borde); el movimiento sale de los uniformes.
        property real uPhase: root.phase
        // Amplitud de cresta: 10% del alto en reposo, hasta el grosor
        // elegido con los graves a tope (tope 90 %: nunca toca el borde).
        property real uSpan: 0.10
            + (Math.max(0.10, Math.min(0.90, root.thickness)) - 0.10)
            * Math.pow(root.bass, 0.85)
        property real uPixelH: Math.max(1, height)
        // Halo ancho (mitad de 7 px) y filete (mitad de 2.2 px), en UV.
        property real uHaloW: 3.5 / Math.max(1, height)
        property real uEdgeW: 1.1 / Math.max(1, height)
        // Colores vivos: cambian con el estilo de color activo.
        property color uPrimary: palette.primary
        property color uTertiary: palette.tertiary

        vertexShader: "swell.vert.qsb"
        fragmentShader: "swell.frag.qsb"
    }
}
