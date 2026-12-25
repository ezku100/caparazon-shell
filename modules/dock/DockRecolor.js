// Plan puro de recoloreado de iconos del dock (perfil por estado, halo y
// contraste). Lo consume DockTint.qml/DockApp.qml; sin dependencias de QML.

"use strict";

// Límites del plan. La mezcla de paleta nunca llega a 1.0: eso borraría la
// identidad del icono. Su mínimo coincide con el slider (20 %) para que
// apagarlo sea cuestión del interruptor y no de un tinte casi invisible.
// Los demás valores siguen los rangos que entiende MultiEffect
// (brightness/contrast -1..1, saturation -1.., halo 0..1).
var LIMITS = {
    paletteMixMin: 0.2,
    paletteMixMax: 0.85,
    brightnessMin: -0.12,
    brightnessMax: 0.15,
    lightBrightnessMin: -0.06,
    contrastMin: 0.0,
    contrastMax: 0.25,
    saturationMin: -0.20,
    saturationMax: 0.25,
    haloOpacityMin: 0.0,
    haloOpacityMax: 0.80,
    haloBlurMin: 0.0,
    haloBlurMax: 1.0
};

// Contraste mínimo del halo contra la superficie para que se lea en ambos
// extremos sin convertirse en una mancha. El tinte usa el minContrast de
// cada perfil (3.0..3.5).
var HALO_MIN_CONTRAST = 2.5;

// Color neutro de relleno cuando el recolor está apagado: la capa de paleta
// no se instancia y MultiEffect queda neutro, pero el plan debe seguir
// trayendo hex válidos.
var NEUTRAL_COLOR = "#808080";

// Perfiles por estado. Los valores se eligen según la superficie (clara u
// oscura) porque el mismo ajuste no funciona en ambos extremos:
//
// - idle: integra el icono en la paleta sin apagarlo. Mezcla moderada de la
//   proyección, desaturación leve y un brillo casi neutro. En oscuro se sube
//   un poco el brillo para no dejar iconos muertos; en claro se baja muy poco
//   para ganar contraste sin oscurecer de más.
// - running: realce con la paleta activa (más mezcla que idle) y halo suave.
// - focused: más proyección que running, halo más marcado y algo más de
//   contraste.
// - hovered: recupera el color y el brillo del icono (mezcla mínima) y
//   enciende el halo para que el feedback sea inequívoco.
// - pressed: respuesta táctil inmediata con la paleta y halo medio.
//
// tint: qué token temático usar como base ("muted", "accent", "hover").
// tintMix: cuánto se mezcla esa base con la superficie para integrarla.
// minContrast: contraste mínimo del tinte contra la superficie (WCAG no
// textual ~3:1; se sube en estados activos).
var PROFILES = {
    idle: {
        paletteMix: { light: 0.56, dark: 0.52 },
        brightness: { light: -0.02, dark: 0.03 },
        contrast: { light: 0.04, dark: 0.03 },
        saturation: { light: -0.10, dark: -0.08 },
        haloOpacity: { light: 0.0, dark: 0.0 },
        haloBlur: 0.40,
        tint: "accent",
        tintMix: 0.18,
        minContrast: 3.0
    },
    running: {
        paletteMix: { light: 0.68, dark: 0.64 },
        brightness: { light: 0.0, dark: 0.05 },
        contrast: { light: 0.06, dark: 0.05 },
        saturation: { light: -0.04, dark: 0.0 },
        haloOpacity: { light: 0.24, dark: 0.28 },
        haloBlur: 0.50,
        tint: "accent",
        tintMix: 0.08,
        minContrast: 3.2
    },
    focused: {
        paletteMix: { light: 0.80, dark: 0.76 },
        brightness: { light: 0.02, dark: 0.08 },
        contrast: { light: 0.08, dark: 0.07 },
        saturation: { light: 0.02, dark: 0.04 },
        haloOpacity: { light: 0.42, dark: 0.46 },
        haloBlur: 0.62,
        tint: "accent",
        tintMix: 0.04,
        minContrast: 3.5
    },
    hovered: {
        paletteMix: { light: 0.20, dark: 0.20 },
        brightness: { light: 0.05, dark: 0.10 },
        contrast: { light: 0.03, dark: 0.02 },
        saturation: { light: 0.10, dark: 0.12 },
        haloOpacity: { light: 0.58, dark: 0.62 },
        haloBlur: 0.54,
        tint: "hover",
        tintMix: 0.0,
        minContrast: 3.0
    },
    pressed: {
        paletteMix: { light: 0.60, dark: 0.56 },
        brightness: { light: 0.0, dark: 0.05 },
        contrast: { light: 0.06, dark: 0.05 },
        saturation: { light: -0.02, dark: 0.02 },
        haloOpacity: { light: 0.34, dark: 0.38 },
        haloBlur: 0.48,
        tint: "accent",
        tintMix: 0.08,
        minContrast: 3.2
    }
};

var FALLBACK_THEME = {
    surface: "#211f26",
    surfaceContainerHigh: "#2b2930",
    primary: "#d0bcff",
    onSurface: "#e6e0e9",
    onSurfaceVariant: "#cac4d0",
    onPrimary: "#381e72"
};

var NAMED_COLORS = {
    transparent: { r: 0, g: 0, b: 0, a: 0 },
    black: { r: 0, g: 0, b: 0, a: 1 },
    white: { r: 1, g: 1, b: 1, a: 1 }
};

function clamp(value, min, max) {
    var n = Number(value);
    if (!isFinite(n))
        return min;
    if (n < min)
        return min;
    if (n > max)
        return max;
    return n;
}

function clamp01(value) {
    return clamp(value, 0, 1);
}

function clampSigned(value) {
    return clamp(value, -1, 1);
}

function roundNumber(value, digits) {
    var factor = Math.pow(10, digits === undefined ? 3 : digits);
    var result = Math.round(Number(value) * factor) / factor;
    return result === 0 ? 0 : result;
}

function hexByte(value) {
    var byte = Math.round(clamp01(value) * 255);
    var text = byte.toString(16);
    return text.length < 2 ? "0" + text : text;
}

// Color interno normalizado: componentes 0..1 y alfa 0..1. Devuelve null si
// el valor no representa un color reconocible.
function parseColor(value) {
    if (value === null || value === undefined)
        return null;

    if (typeof value === "string") {
        var text = value.trim();
        if (text.length === 0)
            return null;

        var named = NAMED_COLORS[text.toLowerCase()];
        if (named)
            return { r: named.r, g: named.g, b: named.b, a: named.a };

        if (text.charAt(0) === "#") {
            var hex = text.slice(1);
            if (!/^[0-9a-fA-F]+$/.test(hex))
                return null;
            if (hex.length === 3 || hex.length === 4) {
                var r3 = parseInt(hex.charAt(0) + hex.charAt(0), 16) / 255;
                var g3 = parseInt(hex.charAt(1) + hex.charAt(1), 16) / 255;
                var b3 = parseInt(hex.charAt(2) + hex.charAt(2), 16) / 255;
                var a3 = hex.length === 4
                    ? parseInt(hex.charAt(3) + hex.charAt(3), 16) / 255
                    : 1;
                return { r: r3, g: g3, b: b3, a: a3 };
            }
            if (hex.length === 6 || hex.length === 8) {
                var r6 = parseInt(hex.slice(0, 2), 16) / 255;
                var g6 = parseInt(hex.slice(2, 4), 16) / 255;
                var b6 = parseInt(hex.slice(4, 6), 16) / 255;
                var a6 = hex.length === 8
                    ? parseInt(hex.slice(6, 8), 16) / 255
                    : 1;
                return { r: r6, g: g6, b: b6, a: a6 };
            }
            return null;
        }

        var rgb = /^rgba?\(([^)]+)\)$/i.exec(text);
        if (rgb) {
            var parts = rgb[1].split(",");
            if (parts.length < 3)
                return null;
            var channels = [];
            for (var i = 0; i < 3; ++i) {
                var raw = String(parts[i]).trim();
                var number = parseFloat(raw);
                if (!isFinite(number))
                    return null;
                channels.push(raw.indexOf("%") >= 0 ? number / 100 : number / 255);
            }
            var alpha = 1;
            if (parts.length >= 4) {
                var rawAlpha = String(parts[3]).trim();
                alpha = parseFloat(rawAlpha);
                if (!isFinite(alpha))
                    return null;
                if (rawAlpha.indexOf("%") >= 0)
                    alpha /= 100;
            }
            return {
                r: clamp01(channels[0]),
                g: clamp01(channels[1]),
                b: clamp01(channels[2]),
                a: clamp01(alpha)
            };
        }
        return null;
    }

    if (typeof value === "object") {
        var red;
        var green;
        var blue;
        var opacity = 1;
        if (Array.isArray(value)) {
            if (value.length < 3)
                return null;
            red = Number(value[0]);
            green = Number(value[1]);
            blue = Number(value[2]);
            if (value.length >= 4)
                opacity = Number(value[3]);
        } else {
            if (value.r === undefined || value.g === undefined
                    || value.b === undefined)
                return null;
            red = Number(value.r);
            green = Number(value.g);
            blue = Number(value.b);
            if (value.a !== undefined)
                opacity = Number(value.a);
        }
        if (!isFinite(red) || !isFinite(green) || !isFinite(blue)
                || !isFinite(opacity))
            return null;

        // Los QColor de QML exponen canales 0..1; otros orígenes usan 0..255.
        if (red > 1 || green > 1 || blue > 1) {
            red /= 255;
            green /= 255;
            blue /= 255;
        }
        if (opacity > 1)
            opacity /= 255;
        return {
            r: clamp01(red),
            g: clamp01(green),
            b: clamp01(blue),
            a: clamp01(opacity)
        };
    }

    return null;
}

function mixRgb(first, second, amount) {
    var a = parseColor(first);
    var b = parseColor(second);
    if (!a)
        return b ? { r: b.r, g: b.g, b: b.b, a: b.a } : null;
    if (!b)
        return { r: a.r, g: a.g, b: a.b, a: a.a };
    var t = clamp01(amount);
    return {
        r: a.r * (1 - t) + b.r * t,
        g: a.g * (1 - t) + b.g * t,
        b: a.b * (1 - t) + b.b * t,
        a: 1
    };
}

function toHex(color) {
    var parsed = parseColor(color);
    if (!parsed)
        return "#000000";
    return "#" + hexByte(parsed.r) + hexByte(parsed.g) + hexByte(parsed.b);
}

function mixColors(first, second, amount) {
    return toHex(mixRgb(first, second, amount));
}

function linearChannel(channel) {
    var c = clamp01(channel);
    return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
}

function relativeLuminance(color) {
    var parsed = parseColor(color);
    if (!parsed)
        return 0;
    return linearChannel(parsed.r) * 0.2126
        + linearChannel(parsed.g) * 0.7152
        + linearChannel(parsed.b) * 0.0722;
}

function contrastRatio(first, second) {
    var a = parseColor(first);
    var b = parseColor(second);
    if (!a || !b)
        return 1;
    var la = relativeLuminance(a);
    var lb = relativeLuminance(b);
    var lighter = Math.max(la, lb);
    var darker = Math.min(la, lb);
    return (lighter + 0.05) / (darker + 0.05);
}

function isLightColor(color) {
    var parsed = parseColor(color);
    if (!parsed)
        return false;
    // Misma ponderación que Theme.lightSurface en QML.
    return parsed.r * 0.299 + parsed.g * 0.587 + parsed.b * 0.114 > 0.5;
}

function pickColor(candidates, fallback) {
    for (var i = 0; i < candidates.length; ++i) {
        var parsed = parseColor(candidates[i]);
        if (parsed)
            return parsed;
    }
    return parseColor(fallback) || { r: 0, g: 0, b: 0, a: 1 };
}

// Mezcla el color hacia un ancla hasta alcanzar el contraste pedido contra el
// fondo. Se prefiere el acento (preferredFallback) para no perder el tono; si
// ni siquiera el acento llega, se usa la tinta de la superficie y, por último,
// blanco/negro. Se elige la mezcla mínima para no oscurecer ni aclarar de más.
function ensureContrast(color, background, minRatio, preferredFallback,
        inkFallback) {
    var foreground = parseColor(color);
    var back = parseColor(background);
    if (!foreground || !back)
        return foreground || parseColor(FALLBACK_THEME.onSurface);

    var target = Number(minRatio);
    if (!isFinite(target))
        target = 3.0;
    target = clamp(target, 1.0, 21.0);

    var current = contrastRatio(foreground, back);
    if (current >= target)
        return { r: foreground.r, g: foreground.g, b: foreground.b, a: 1 };

    var candidates = [
        parseColor(preferredFallback),
        parseColor(inkFallback),
        parseColor("#000000"),
        parseColor("#ffffff")
    ];
    var anchor = null;
    for (var i = 0; i < candidates.length; ++i) {
        var candidate = candidates[i];
        if (!candidate)
            continue;
        if (contrastRatio(candidate, back) >= target) {
            anchor = candidate;
            break;
        }
    }
    if (!anchor) {
        // Ni los extremos llegan (fondo de luminancia media y objetivo muy
        // alto): devuelve el candidato con más contraste disponible.
        var best = foreground;
        var bestRatio = current;
        for (var j = 0; j < candidates.length; ++j) {
            if (!candidates[j])
                continue;
            var ratio = contrastRatio(candidates[j], back);
            if (ratio > bestRatio) {
                best = candidates[j];
                bestRatio = ratio;
            }
        }
        return { r: best.r, g: best.g, b: best.b, a: 1 };
    }

    // Búsqueda binaria de la mezcla mínima que alcanza el objetivo.
    var low = 0.0;
    var high = 1.0;
    for (var step = 0; step < 24; ++step) {
        var mid = (low + high) / 2;
        var mixed = mixRgb(foreground, anchor, mid);
        if (contrastRatio(mixed, back) >= target)
            high = mid;
        else
            low = mid;
    }
    var result = mixRgb(foreground, anchor, high);
    return { r: result.r, g: result.g, b: result.b, a: 1 };
}

// Fuerza del tinte (0.2..1.0). Sin valor o inválido usa 1.0, el recolor
// completo que tiñe claramente con la paleta activa.
function normalizeStrength(value) {
    if (value === null || value === undefined || value === "")
        return 1.0;
    var number = Number(value);
    if (!isFinite(number))
        return 1.0;
    return clamp(number, 0.2, 1.0);
}

function resolveState(value) {
    if (typeof value === "string") {
        var normalized = value.trim().toLowerCase();
        if (PROFILES[normalized])
            return normalized;
        return "idle";
    }
    if (value && typeof value === "object") {
        if (typeof value.state === "string") {
            var explicit = value.state.trim().toLowerCase();
            if (PROFILES[explicit])
                return explicit;
        }
        if (value.pressed === true || value.touchPressed === true)
            return "pressed";
        if (value.hovered === true)
            return "hovered";
        if (value.focused === true)
            return "focused";
        if (value.running === true || Number(value.instanceCount) > 0)
            return "running";
    }
    return "idle";
}

function normalizeTheme(input) {
    var source = input && typeof input === "object" ? input : {};
    var surface = pickColor([
        source.surfaceContainer,
        source.surface,
        source.m3SurfaceContainer,
        source.m3Surface,
        source.surfaceContainerHigh,
        source.background
    ], FALLBACK_THEME.surface);
    var primary = pickColor([
        source.primary,
        source.accent,
        source.m3Primary
    ], FALLBACK_THEME.primary);
    var onSurface = pickColor([
        source.onSurface,
        source.m3OnSurface,
        source.ink
    ], FALLBACK_THEME.onSurface);
    var onSurfaceVariant = pickColor([
        source.onSurfaceVariant,
        source.m3OnSurfaceVariant,
        source.iconTintMuted
    ], FALLBACK_THEME.onSurfaceVariant);
    var onPrimary = pickColor([
        source.onPrimary,
        source.m3OnPrimary
    ], FALLBACK_THEME.onPrimary);
    var glowColor = pickColor([
        source.glowColor,
        source.glow
    ], primary);
    var lightSurface = typeof source.lightSurface === "boolean"
        ? source.lightSurface
        : isLightColor(surface);

    // Mismos valores por defecto que Theme.qml cuando falta algún token.
    var iconTint = pickColor([source.iconTint],
        lightSurface ? mixRgb(primary, surface, 0.30) : onSurface);
    var iconTintMuted = pickColor([source.iconTintMuted],
        lightSurface ? iconTint : onSurfaceVariant);
    var iconTintHover = pickColor([source.iconTintHover],
        lightSurface ? mixRgb(primary, surface, 0.50) : onSurface);

    return {
        surface: surface,
        primary: primary,
        onSurface: onSurface,
        onSurfaceVariant: onSurfaceVariant,
        onPrimary: onPrimary,
        glowColor: glowColor,
        iconTint: iconTint,
        iconTintMuted: iconTintMuted,
        iconTintHover: iconTintHover,
        lightSurface: lightSurface
    };
}

function baseTintFor(profile, theme) {
    if (profile.tint === "accent")
        return theme.lightSurface ? theme.iconTint : theme.primary;
    if (profile.tint === "hover")
        return theme.iconTintHover;
    return theme.iconTintMuted;
}

// Plan neutro para cuando el usuario apaga el recoloreado: DockTint no
// instancia el shader y MultiEffect no toca el icono original (sin mezcla de
// paleta, sin ajustes y sin halo). Sólo cambia lightSurface según el tema; el
// resto es constante para que el apagado se comporte igual en superficies
// claras y oscuras.
function disabledPlan(state, theme) {
    return {
        state: state,
        enabled: false,
        lightSurface: theme.lightSurface,
        paletteMix: roundNumber(0, 3),
        tint: NEUTRAL_COLOR,
        tintContrast: roundNumber(1, 3),
        minContrast: roundNumber(0, 3),
        brightness: roundNumber(0, 3),
        contrast: roundNumber(0, 3),
        saturation: roundNumber(0, 3),
        haloColor: NEUTRAL_COLOR,
        haloOpacity: roundNumber(0, 3),
        haloBlur: roundNumber(0, 3),
        surfaceMix: roundNumber(0, 3)
    };
}

// Calcula el plan de recolor para un estado y un tema.
//
// `stateInput` puede ser un nombre ("idle", "running", "focused", "hovered",
// "pressed") o un objeto de flags { pressed, hovered, focused, running }.
// `themeInput` acepta los tokens de Theme (surface/surfaceContainer, primary,
// onSurface, iconTint, iconTintMuted, iconTintHover, glowColor, lightSurface,
// ...) como hex, rgb() o componentes { r, g, b, a }.
// `enabledInput` permite apagar el recolor: sólo `false` lo desactiva; las
// llamadas de dos argumentos siguen activas por compatibilidad.
// `strengthInput` (0.2..1.0, por defecto 1.0) escala la mezcla de paleta para
// que el usuario pueda suavizarla sin volver al tinte casi invisible.
//
// Devuelve valores para DockTint y el MultiEffect que lo acompaña:
// - paletteMix 0.2..0.85 (0 si está apagado): mezcla de la proyección de
//   paleta con el icono original; conserva la identidad sin volverlo plano
// - tint/tintContrast: tinte de acento representativo con contraste mínimo
// - brightness/contrast/saturation como desplazamientos de MultiEffect
// - haloColor/haloOpacity/haloBlur para el shadow (glow sin desplazamiento)
function plan(stateInput, themeInput, enabledInput, strengthInput) {
    var state = resolveState(stateInput);
    var theme = normalizeTheme(themeInput);
    if (enabledInput === false)
        return disabledPlan(state, theme);

    var profile = PROFILES[state];
    var mode = theme.lightSurface ? "light" : "dark";
    var strength = normalizeStrength(strengthInput);

    var tintBase = baseTintFor(profile, theme);
    var tintMixed = mixRgb(tintBase, theme.surface, profile.tintMix);
    // Margen extra para que el redondeo a hex no deje el contraste justo por
    // debajo del mínimo.
    var tintAdjusted = ensureContrast(tintMixed, theme.surface,
        profile.minContrast + 0.05, theme.primary, theme.onSurface);
    var tintHex = toHex(tintAdjusted);
    var tintFinal = parseColor(tintHex);

    var haloAdjusted = ensureContrast(theme.glowColor, theme.surface,
        HALO_MIN_CONTRAST, theme.primary, theme.onSurface);
    var haloHex = toHex(haloAdjusted);

    var paletteMix = clamp(profile.paletteMix[mode] * strength,
        LIMITS.paletteMixMin, LIMITS.paletteMixMax);
    var brightness = clamp(profile.brightness[mode],
        LIMITS.brightnessMin, LIMITS.brightnessMax);
    if (theme.lightSurface)
        brightness = Math.max(brightness, LIMITS.lightBrightnessMin);
    var contrast = clamp(profile.contrast[mode],
        LIMITS.contrastMin, LIMITS.contrastMax);
    var saturation = clamp(profile.saturation[mode],
        LIMITS.saturationMin, LIMITS.saturationMax);
    var haloOpacity = clamp(profile.haloOpacity[mode],
        LIMITS.haloOpacityMin, LIMITS.haloOpacityMax);
    var haloBlur = clamp(profile.haloBlur,
        LIMITS.haloBlurMin, LIMITS.haloBlurMax);

    var tintContrast = contrastRatio(tintFinal, theme.surface);

    return {
        state: state,
        enabled: true,
        lightSurface: theme.lightSurface,
        paletteMix: roundNumber(paletteMix, 3),
        tint: tintHex,
        tintContrast: roundNumber(tintContrast, 3),
        minContrast: roundNumber(profile.minContrast, 3),
        brightness: roundNumber(brightness, 3),
        contrast: roundNumber(contrast, 3),
        saturation: roundNumber(saturation, 3),
        haloColor: haloHex,
        haloOpacity: roundNumber(haloOpacity, 3),
        haloBlur: roundNumber(haloBlur, 3),
        surfaceMix: roundNumber(profile.tintMix, 3)
    };
}

if (typeof module !== "undefined" && module && module.exports) {
    module.exports = {
        LIMITS: LIMITS,
        PROFILES: PROFILES,
        clamp: clamp,
        clamp01: clamp01,
        clampSigned: clampSigned,
        parseColor: parseColor,
        toHex: toHex,
        mixColors: mixColors,
        relativeLuminance: relativeLuminance,
        contrastRatio: contrastRatio,
        ensureContrast: ensureContrast,
        normalizeStrength: normalizeStrength,
        resolveState: resolveState,
        plan: plan
    };
}
