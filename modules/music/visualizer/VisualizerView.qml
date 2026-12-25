pragma ComponentBehavior: Bound
import QtQuick
import "../../../theme"
import "../LightningSpectrum.qml"
import "../SwellVisualizer.qml"
import "../LedVisualizer.qml"
import "../AuroraVisualizer.qml"
import "../EmbersVisualizer.qml"
import "../SparklesVisualizer.qml"
import "lib/color.js" as VisualizerColor

/*
  Vista del visualizador de fondo (geometría y color). Adaptado de Ryoku
  (GPL-3.0; ver docs/visualizer-ryoku.md): combina VisualizerFeed, los campos
  SpectrumField/AuraField, LightningSpectrum y la paleta de Theme.
*/
Item {
    id: root

    // Configuración normalizada; si no se pasa o llega nula se usa una
    // instancia neutra para no leer propiedades de null en los bindings.
    property VizItem cfg: fallbackCfg
    // La ventana de fondo sólo existe mientras el visualizador está activado.
    property bool active: true
    // Latido de preview en silencio (por si se usa desde un futuro editor).
    property bool demo: false
    // Tras este tiempo sin señal, incluso la onda de reposo se desvanece.
    readonly property int silenceTimeout: 4000
    property bool silenceHidden: false
    property real silenceFade: root.silenceHidden && !root.demo ? 0 : 1

    Behavior on silenceFade {
        NumberAnimation {
            duration: Theme.dur * 2
            easing.type: Easing.OutQuart
        }
    }

    readonly property string style: root.cfg ? root.cfg.styleId : "bars"
    readonly property bool aura: root.style === "aura"
    readonly property bool lightning: root.style === "lightning"
    readonly property bool ambientStyle: root.style === "swell"
        || root.style === "led" || root.style === "aurora"
        || root.style === "embers" || root.style === "sparkles"
    readonly property bool polar: field.polar
    readonly property int govTier: root.aura ? auraMotion.govTier : motion.govTier

    VizItem {
        id: fallbackCfg
    }

    // Fuente de audio compartida: cava a 128 bandas y, para `line`, la onda
    // real del monitor capturada por el backend Go.
    VisualizerFeed {
        id: feed
        active: root.active && root.visible && !root.ambientStyle
        wantWaveform: root.active && root.visible && root.style === "line"
    }

    readonly property bool soundActive: root.demo || feed.sourceSounding
        || (root.style === "line" && feed.waveSounding)

    Timer {
        id: silenceTimer
        interval: root.silenceTimeout
        repeat: false
        running: root.active && root.visible && !root.soundActive
            && !root.demo && !root.silenceHidden
        onTriggered: root.silenceHidden = true
    }

    onSoundActiveChanged: if (root.soundActive || root.demo)
        root.silenceHidden = false
    onDemoChanged: if (root.demo)
        root.silenceHidden = false

    VisualizerAuraMotion {
        id: auraMotion
        cfg: root.cfg ? root.cfg : fallbackCfg
        demo: root.demo
        active: root.visible && root.active && root.aura
        sourceLevels: feed.levels
        sourceSounding: feed.sourceSounding
        fps: root.cfg ? root.cfg.fps : 60
        adaptive: root.cfg ? root.cfg.adaptive : true
    }

    VisualizerMotion {
        id: motion
        cfg: root.cfg ? root.cfg : fallbackCfg
        style: root.style
        demo: root.demo
        active: root.visible && root.active && !root.aura
            && !root.lightning && !root.ambientStyle
        sourceLevels: feed.levels
        sourceSounding: feed.sourceSounding
            || (root.style === "line" && feed.waveSounding)
        sourceWaveform: feed.waveSamples
        sourceWaveSounding: feed.waveSounding
        sourceWaveReady: feed.waveReady
        fps: root.cfg ? root.cfg.fps : 60
        adaptive: root.cfg ? root.cfg.adaptive : true
    }

    // Paleta del tema en formato plano para las funciones puras de color.js
    // (así no se llama a Qt.lighter/darker con colores ajenos a Theme.*).
    readonly property var themePrimary: ({
        r: Theme.m3Primary.r, g: Theme.m3Primary.g, b: Theme.m3Primary.b, a: 1
    })
    readonly property var themeTertiary: ({
        r: Theme.m3Tertiary.r, g: Theme.m3Tertiary.g, b: Theme.m3Tertiary.b, a: 1
    })
    readonly property var themeSecondary: ({
        r: Theme.m3Secondary.r, g: Theme.m3Secondary.g, b: Theme.m3Secondary.b, a: 1
    })

    // Ocho paradas de color barridas a lo largo del espectro. Un gradiente de
    // dos colores fijadas gana; un solo color fijado camina de oscuro a claro
    // sin salirse del tono; sin color propio manda la paleta del tema.
    readonly property var ramp: {
        if (root.cfg && root.cfg.gradient && root.cfg.hasCustomColor
                && root.cfg.hasColor2) {
            var g0 = VisualizerColor.parseHex(root.cfg.rawColor);
            var g1 = VisualizerColor.parseHex(root.cfg.rawColor2);
            if (g0 && g1)
                return VisualizerColor.rampFromTwo(g0, g1, 8);
        }
        if (root.cfg && root.cfg.hasCustomColor) {
            var base = VisualizerColor.parseHex(root.cfg.rawColor);
            if (base)
                return VisualizerColor.walk(base, 8, 0.36);
        }
        return VisualizerColor.rampFromTwo(root.themePrimary, root.themeTertiary, 8);
    }

    // Tríada del campo aura: una tríada fijada gana; un solo color fijado se
    // respeta caminando su tono; sin nada fijado usan los tokens del tema.
    readonly property var auraTriad: {
        if (root.cfg && root.cfg.hasAuraTriad) {
            var a0 = VisualizerColor.parseHex(root.cfg.rawColor);
            var a1 = VisualizerColor.parseHex(root.cfg.rawAuraColor2);
            var a2 = VisualizerColor.parseHex(root.cfg.rawAuraColor3);
            if (a0 && a1 && a2)
                return [a0, a1, a2];
        }
        if (root.cfg && root.cfg.hasCustomColor) {
            var base = VisualizerColor.parseHex(root.cfg.rawColor);
            if (base)
                return VisualizerColor.triadFromBase(base);
        }
        return [root.themePrimary, root.themeTertiary, root.themeSecondary];
    }

    // Los colores planos de color.js se convierten a color de QML sólo aquí,
    // para no pasar objetos JS a una propiedad `color` (que espera un color
    // convertible) ni usar constantes Qt.rgba.
    function channel(value) {
        var n = Number(value);
        return isFinite(n) ? Math.max(0, Math.min(1, n)) : 0;
    }

    function toColor(c) {
        if (!c)
            return Theme.m3Primary;
        return Qt.rgba(root.channel(c.r), root.channel(c.g), root.channel(c.b), 1);
    }

    // Caja que ocupa el aspecto, para guías o para futuros editores.
    readonly property rect boxRect: root.aura
        ? Qt.rect(0, 0, root.width, root.height)
        : field.boxRect

    SpectrumField {
        id: field
        anchors.fill: parent
        visible: root.active && root.visible && !root.aura
            && !root.lightning && !root.ambientStyle

        levels: motion.levels
        peaks: motion.peaks
        energy: motion.energy
        fade: motion.fade * root.silenceFade
        ramp: root.ramp

        style: root.style
        shape: root.cfg ? root.cfg.shape : "rounded"
        thickness: root.cfg ? root.cfg.thickness : 0.58
        reflection: root.cfg ? root.cfg.reflection : 0.1
        segments: root.cfg ? root.cfg.segments : 10
        // cfg es dueño de la regla: el control de picos no hace nada donde no
        // aplica, como en Ryoku.
        peakCaps: root.cfg ? (root.cfg.peaks && root.cfg.peaksApply) : false
        glow: root.cfg ? root.cfg.bloom : 0.6
        boxX: root.cfg ? root.cfg.x : 0
        boxY: root.cfg ? root.cfg.y : 0.58
        boxW: root.cfg ? root.cfg.w : 1
        boxH: root.cfg ? root.cfg.h : 0.42
        grow: root.cfg ? root.cfg.grow : "up"
        angle: root.cfg ? root.cfg.angle : 0
        tiltX: root.cfg ? root.cfg.tiltX : 0
        tiltY: root.cfg ? root.cfg.tiltY : 0
        spin: motion.spinDeg
        flipped: root.cfg ? root.cfg.mirror : false
        phase: motion.phase
    }

    // Estilos ambientales: ocupan la franja inferior como en su diseño
    // original y usan su propio LevelsSource sobre el sampler compartido.
    Item {
        id: ambientStage

        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }
        height: Math.round(parent.height * 0.25)
        visible: root.active && root.visible && root.ambientStyle

        SwellVisualizer {
            anchors.fill: parent
            visible: root.style === "swell"
            active: root.active && root.visible && root.style === "swell"
            playing: root.active && root.visible
        }

        LedVisualizer {
            anchors.fill: parent
            visible: root.style === "led"
            active: root.active && root.visible && root.style === "led"
            playing: root.active && root.visible
        }

        AuroraVisualizer {
            anchors.fill: parent
            visible: root.style === "aurora"
            active: root.active && root.visible && root.style === "aurora"
            playing: root.active && root.visible
        }

        EmbersVisualizer {
            anchors.fill: parent
            visible: root.style === "embers"
            active: root.active && root.visible && root.style === "embers"
            playing: root.active && root.visible
        }

        SparklesVisualizer {
            anchors.fill: parent
            visible: root.style === "sparkles"
            active: root.active && root.visible && root.style === "sparkles"
            playing: root.active && root.visible
        }
    }

    LightningSpectrum {
        id: lightning
        anchors.fill: parent
        visible: root.active && root.visible && root.lightning
        active: root.active && root.visible && root.lightning
        playing: root.lightning && !root.silenceHidden && (feed.sourceSounding
            || (root.cfg ? root.cfg.idleWave : true))
        opacity: root.silenceFade
        values: feed.levels
        colorLow: root.cfg && root.cfg.hasCustomColor
            ? root.cfg.customColor : Theme.m3Primary
        colorMid: root.cfg && root.cfg.hasCustomColor
            ? root.cfg.customColor : Theme.m3Primary
        colorHigh: root.cfg && root.cfg.hasCustomColor
            ? root.cfg.customColor : Theme.m3Tertiary
    }

    AuraField {
        id: auraField
        anchors.fill: parent
        visible: root.active && root.visible && root.aura
        active: root.active && root.visible && auraMotion.fade > 0.002
            && root.silenceFade > 0.002

        bands: auraMotion.bands
        peaks: auraMotion.peaks
        energy: auraMotion.energy
        pulse: auraMotion.pulse
        onset: auraMotion.onset
        phase: auraMotion.phase

        edges: root.cfg ? root.cfg.auraEdges : ["left", "right"]
        depth: root.cfg ? root.cfg.auraDepth : 180
        span: root.cfg ? root.cfg.auraSpan : 1.0
        taper: root.cfg ? root.cfg.auraTaper : 0.14
        cornerRadius: root.cfg ? root.cfg.auraCornerRadius : 24
        join: root.cfg ? root.cfg.auraJoin : "auto"
        cornerBlend: root.cfg ? root.cfg.auraCornerBlend : 0.55
        flow: root.cfg ? root.cfg.auraFlow : "clockwise"
        material: root.cfg ? root.cfg.auraMaterial : "silk"
        shape: root.cfg ? root.cfg.auraShape : "flow"
        effect: root.cfg ? root.cfg.auraEffect : "clean"
        effectStrength: root.cfg ? root.cfg.auraEffectStrength : 0.38
        colorMode: root.cfg ? root.cfg.auraColorMode : "flow"
        colorSpeed: root.cfg ? root.cfg.auraColorSpeed : 0.35
        bodyOpacity: root.cfg ? root.cfg.auraBodyOpacity : 0.32
        crestStrength: root.cfg ? root.cfg.auraCrestStrength : 0.9
        glow: root.cfg ? root.cfg.auraGlow : 0.52
        glowSpread: root.cfg ? root.cfg.auraGlowSpread : 0.48
        audioRange: root.cfg ? root.cfg.auraAudioRange : 0.78
        thickness: root.cfg ? root.cfg.auraThickness : 0.22
        detail: root.cfg ? root.cfg.auraDetail : 0.42
        bassDrive: root.cfg ? root.cfg.auraBassDrive : 0.88
        trebleDrive: root.cfg ? root.cfg.auraTrebleDrive : 0.68
        transientStrength: root.cfg ? root.cfg.auraTransient : 0.9
        beatGlow: root.cfg ? root.cfg.auraBeatGlow : 0.64
        compression: root.cfg ? root.cfg.auraCompression : 0.12
        sensitivity: root.cfg ? root.cfg.auraSensitivity : 0.72
        idleMotion: root.cfg ? root.cfg.auraIdleMotion : 0.14
        pulseStrength: 0.9
        primaryColor: root.toColor(root.auraTriad[0])
        secondaryColor: root.toColor(root.auraTriad[1])
        tertiaryColor: root.toColor(root.auraTriad[2])
        opacity: (root.cfg ? root.cfg.auraOpacity : 1.0) * auraMotion.fade
            * root.silenceFade
    }
}
