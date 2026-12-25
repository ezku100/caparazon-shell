pragma ComponentBehavior: Bound
import QtQuick
import "../../../theme"
import "lib/viz.js" as Viz
import "lib/color.js" as VisualizerColor

/*
  Ajustes normalizados del visualizador. Adaptado de Ryoku (GPL-3.0; ver
  docs/visualizer-ryoku.md): convierte la configuración plana en propiedades
  reactivas con alias y límites.
*/
QtObject {
    id: item

    property var data: ({})

    function val(key, def) {
        var d = item.data;
        return (d && d[key] !== undefined && d[key] !== null) ? d[key] : def;
    }

    readonly property string instanceId: "" + item.val("id", "")

    // Los 16 estilos del catálogo de Ryoku; `aura` es el campo de borde que
    // pinta su propio shader y el resto los pinta SpectrumField.
    readonly property var knownStyles: Viz.knownStyles

    readonly property string rawStyle: "" + item.val("style", "bars")
    readonly property bool ambientStyle: Viz.isAmbient(item.rawStyle)
    readonly property string styleId: item.rawStyle === "lightning"
        ? "lightning"
        : (item.ambientStyle ? item.rawStyle : Viz.normalizeStyle(item.rawStyle))
    readonly property bool isPolar: Viz.isPolar(item.styleId)
    readonly property bool isAura: Viz.isAura(item.styleId)
    readonly property bool isFrame: item.styleId === "frame"
    readonly property bool peaksApply: Viz.peaksApply(item.styleId)
    readonly property bool mirrorApplies: Viz.mirrorApplies(item.styleId)

    readonly property string shape: Viz.oneOf("" + item.val("shape", "rounded"),
        Viz.shapeValues, "rounded")
    readonly property int bars: Viz.clampBars(item.styleId, item.val("bars", 64))
    readonly property real thickness: Viz.clampThickness(item.val("thickness", 0.58))
    readonly property real bloom: Viz.clampBloom(item.val("bloom", 0.6))
    readonly property real reflection: Viz.clampReflection(item.val("reflection", 0.1))
    readonly property bool idleWave: item.val("idleWave", true)
    readonly property bool mirror: item.val("mirror", false)
    readonly property int segments: Viz.clampSegments(item.val("segments", 10))
    readonly property real gain: Viz.clampGain(item.val("gain", 1.0))
    readonly property real smoothing: Viz.clampSmoothing(item.val("smoothing", 0.5))
    readonly property bool peaks: item.val("peaks", false)
    readonly property real spin: Viz.clampSpin(item.val("spin", 0))
    // Presupuesto global del visualizador; viaja en el mismo objeto para que
    // el render no dependa de ningún singleton de configuración.
    readonly property int fps: Viz.oneOf(
        Math.round(Number(item.val("fps", 60))), Viz.fpsValues, 60)
    readonly property bool adaptive: item.val("adaptive", true) !== false

    readonly property real x: Viz.clampNumber(item.val("x", 0), 0, 1, 0)
    readonly property real y: Viz.clampNumber(item.val("y", 0.58), 0, 1, 0.58)
    readonly property real w: Viz.clampNumber(item.val("w", 1), 0.04, 1, 1)
    readonly property real h: Viz.clampNumber(item.val("h", 0.42), 0.03, 1, 0.42)
    readonly property string grow: Viz.oneOf("" + item.val("grow", "up"),
        Viz.growValues, "up")
    readonly property real angle: Viz.clampAngle(item.val("angle", 0))
    readonly property real tiltX: Viz.clampTilt(item.val("tiltX", 0))
    readonly property real tiltY: Viz.clampTilt(item.val("tiltY", 0))

    // Color: un #rrggbb normalizado (admite #rgb y mayúsculas) o "" para
    // seguir la paleta del tema. Un gradiente añade una segunda parada; ambas
    // tienen que ser hex válidos. Normalizar aquí garantiza que cualquier
    // configuración, aunque no pase por MusicSettings, llegue igual al motor.
    readonly property string rawColor: VisualizerColor.normalizeHex(item.val("color", ""))
    readonly property string rawColor2: VisualizerColor.normalizeHex(item.val("color2", ""))
    readonly property bool hasCustomColor: item.rawColor !== ""
    readonly property bool hasColor2: item.rawColor2 !== ""
    readonly property color customColor: item.hasCustomColor
        ? item.rawColor : Theme.m3Primary
    readonly property color color2Value: item.hasColor2
        ? item.rawColor2 : Theme.m3Tertiary
    readonly property bool gradient: item.val("gradient", false) === true
        && item.hasCustomColor && item.hasColor2

    // ── el estilo aura ───────────────────────────────────────────────────
    // Los controles del campo de borde van en claves planas `aura*`, como en
    // Ryoku. Cada lector cae en el default del visualizador original para que
    // una entrada a medio escribir nunca pinte negro.
    readonly property var auraEdges: {
        var e = item.val("auraEdges", null);
        if (typeof e === "string")
            return Viz.edgesFromString(e);
        if (e && typeof e.length === "number" && e.length > 0)
            return Viz.edgesFromString(Array.prototype.join.call(e, ","));
        return ["left", "right"];
    }
    readonly property real auraDepth: Viz.clampDepth(item.val("auraDepth", 180))
    readonly property real auraSpan: Viz.clampNumber(item.val("auraSpan", 1.0), 0, 1, 1)
    readonly property real auraTaper: Viz.clampNumber(item.val("auraTaper", 0.14), 0, 0.5, 0.14)
    readonly property real auraCornerRadius: Viz.clampNumber(
        item.val("auraCornerRadius", 24), 0, 64, 24)
    readonly property string auraJoin: Viz.oneOf("" + item.val("auraJoin", "auto"),
        Viz.auraJoins, "auto")
    readonly property real auraCornerBlend: Viz.clampNumber(
        item.val("auraCornerBlend", 0.55), 0, 1, 0.55)
    readonly property string auraFlow: Viz.oneOf("" + item.val("auraFlow", "clockwise"),
        Viz.auraFlows, "clockwise")
    readonly property string auraMaterial: Viz.oneOf("" + item.val("auraMaterial", "silk"),
        Viz.auraMaterials, "silk")
    readonly property string auraShape: Viz.oneOf("" + item.val("auraShape", "flow"),
        Viz.auraShapes, "flow")
    readonly property string auraEffect: Viz.oneOf("" + item.val("auraEffect", "clean"),
        Viz.auraEffects, "clean")
    readonly property real auraEffectStrength: Viz.clampNumber(
        item.val("auraEffectStrength", 0.38), 0, 1, 0.38)
    readonly property string auraColorMode: Viz.oneOf(
        "" + item.val("auraColorMode", "flow"), Viz.auraColorModes, "flow")
    readonly property real auraColorSpeed: Viz.clampNumber(
        item.val("auraColorSpeed", 0.35), 0, 1, 0.35)
    readonly property real auraBodyOpacity: Viz.clampNumber(
        item.val("auraBodyOpacity", 0.32), 0, 1, 0.32)
    readonly property real auraCrestStrength: Viz.clampNumber(
        item.val("auraCrestStrength", 0.9), 0, 1, 0.9)
    readonly property real auraGlow: Viz.clampNumber(item.val("auraGlow", 0.52), 0, 1, 0.52)
    readonly property real auraGlowSpread: Viz.clampNumber(
        item.val("auraGlowSpread", 0.48), 0, 1, 0.48)
    readonly property real auraAudioRange: Viz.clampNumber(
        item.val("auraAudioRange", 0.78), 0, 1, 0.78)
    readonly property real auraThickness: Viz.clampNumber(
        item.val("auraThickness", 0.22), 0.05, 0.6, 0.22)
    readonly property real auraDetail: Viz.clampNumber(item.val("auraDetail", 0.42), 0, 1, 0.42)
    readonly property real auraBassDrive: Viz.clampNumber(
        item.val("auraBassDrive", 0.88), 0, 1.5, 0.88)
    readonly property real auraTrebleDrive: Viz.clampNumber(
        item.val("auraTrebleDrive", 0.68), 0, 1.5, 0.68)
    readonly property real auraTransient: Viz.clampNumber(
        item.val("auraTransient", 0.9), 0, 1, 0.9)
    readonly property real auraBeatGlow: Viz.clampNumber(
        item.val("auraBeatGlow", 0.64), 0, 1, 0.64)
    readonly property real auraCompression: Viz.clampNumber(
        item.val("auraCompression", 0.12), 0, 1, 0.12)
    readonly property real auraMotionSpeed: Viz.clampNumber(
        item.val("auraMotionSpeed", 1.0), 0, 3, 1.0)
    readonly property real auraIdleMotion: Viz.clampNumber(
        item.val("auraIdleMotion", 0.14), 0, 1, 0.14)
    readonly property real auraAttack: Viz.clampNumber(item.val("auraAttack", 1.05), 0.2, 3, 1.05)
    readonly property real auraRelease: Viz.clampNumber(
        item.val("auraRelease", 0.82), 0.2, 3, 0.82)
    readonly property string auraProfile: Viz.oneOf(
        "" + item.val("auraProfile", "flat"), Viz.auraProfiles, "flat")
    readonly property real auraAccent: Viz.clampNumber(item.val("auraAccent", 0.7), 0, 1, 0.7)
    readonly property real auraSensitivity: Viz.clampNumber(
        item.val("auraSensitivity", 0.72), 0, 2, 0.72)
    readonly property real auraOpacity: Viz.clampNumber(
        item.val("auraOpacity", 1.0), 0.2, 1, 1.0)

    // La tríada del campo: la `color` fijada es su primera parada y las dos
    // paradas aura se suman a ella. Sin tríada completa manda el tema. Las
    // cuatro cadenas pasan por normalizeHex, igual que `color`/`color2`.
    readonly property string rawAuraColor2: VisualizerColor.normalizeHex(
        item.val("auraColor2", ""))
    readonly property string rawAuraColor3: VisualizerColor.normalizeHex(
        item.val("auraColor3", ""))
    readonly property bool hasAuraColor2: item.rawAuraColor2 !== ""
    readonly property bool hasAuraColor3: item.rawAuraColor3 !== ""
    readonly property bool hasAuraTriad: item.hasCustomColor
        && item.hasAuraColor2 && item.hasAuraColor3
    readonly property color auraColor2: item.hasAuraColor2
        ? item.rawAuraColor2 : Theme.m3Tertiary
    readonly property color auraColor3: item.hasAuraColor3
        ? item.rawAuraColor3 : Theme.m3Secondary
}
