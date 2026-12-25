// Perfiles visuales de Caparazón Shell: forma, tipografía, superficies y
// paleta de cada perfil. Módulo puro, reutilizable desde QML y node.

"use strict";

var DEFAULT_PROFILE = "caparazon";

var PROFILE_IDS = [
    "caparazon",
    "dotsquared",
    "frutiger-aero",
    "frutiger-aqua",
    "gnome",
    "liquid-glass",
    "manga",
    "retro",
    "lithic",
    "material",
    "adwaita",
    "fluent"
];

// Ids antiguos que siguen aceptándose al leer style.json o la CLI. Los
// perfiles ya no llevan el prefijo retirado en su id ni en su nombre visible.
var LEGACY_PROFILE_IDS = {
    "ryoku-lithic": "lithic",
    "ryoku-material": "material",
    "ryoku-adwaita": "adwaita",
    "ryoku-fluent": "fluent"
};

var SURFACE_VARIANTS = [
    "bg", "popup", "bar", "dock", "rail", "card", "chip", "pane", "common",
    // Superficies de controles y botones (equivalentes a srFocus, srPrimary,
    // srPrimaryFocus y srInternalBg de Ambxst, y sus equivalentes M3):
    // dejan que el tema/preset pinte también los botones, no sólo los paneles.
    "focus", "primary", "primaryFocus", "internalbg"
];

var SURFACE_KINDS = ["solid", "linear", "radial", "halftone"];

var PALETTE_STYLES = ["material", "oled", "perla", "ghost", "mamba-negra"];

// Tokens M3 que consume el resto de la shell. Se resuelven todos aunque el
// perfil sólo sobrescriba algunos.
var M3_TOKENS = [
    "surface",
    "surfaceContainerLowest",
    "surfaceContainerLow",
    "surfaceContainer",
    "surfaceContainerHigh",
    "surfaceContainerHighest",
    "fgSurface",
    "fgSurfaceVariant",
    "outline",
    "outlineVariant",
    "primary",
    "fgPrimary",
    "secondary",
    "tertiary",
    "error",
    "errorContainer",
    "fgErrorContainer"
];

var EXTRA_ROLES = [
    "background", "surfaceDim", "surfaceBright", "surfaceVariant",
    "surfaceTint", "onSurface", "onSurfaceVariant", "onPrimary",
    "onErrorContainer", "primaryContainer", "primaryFixed",
    "primaryFixedDim", "secondaryContainer", "secondaryFixed",
    "secondaryFixedDim", "tertiaryContainer", "tertiaryFixed",
    "tertiaryFixedDim", "blueContainer", "greenContainer", "cyan",
    "red", "lightRed", "green", "lightGreen", "blue", "lightBlue",
    "yellow", "lightYellow", "lightCyan", "magenta", "lightMagenta",
    "overBackground", "overSurface", "overSurfaceVariant",
    "overPrimary", "overPrimaryContainer", "overSecondary",
    "overSecondaryContainer", "overTertiary", "overTertiaryContainer",
    "overError", "overErrorContainer", "overWhite", "overWhiteContainer",
    "white", "inverseSurface", "inverseOnSurface", "shadow"
];

var ROLE_ALIASES = {
    onSurface: "fgSurface",
    onSurfaceVariant: "fgSurfaceVariant",
    onPrimary: "fgPrimary",
    onErrorContainer: "fgErrorContainer",
    background: "surface",
    // Roles propios del lenguaje Ambxst. resolvePalette() los deriva de la
    // paleta M3 (surface/overBackground -> surface y surfaceBright, etc.)
    // para que los degradados, halftones y bordes de los perfiles se
    // comporten como en Ambxst sin depender de claves extra en colors.json.
    overBackground: "fgSurface",
    overSurface: "fgSurface",
    overSurfaceVariant: "fgSurfaceVariant",
    overPrimary: "fgPrimary",
    overErrorContainer: "fgErrorContainer",
    inverseSurface: "fgSurface",
    inverseOnSurface: "surface",
    shadow: "#000000",
    scrim: "#000000"
};

// ── Paletas fijas de los estilos que no dependen de matugen ───────────────

var AERO_COLORS = {
    background: "#E8F6FF",
    surface: "#F4FBFF",
    surfaceDim: "#CFE7F7",
    surfaceBright: "#FFFFFF",
    surfaceVariant: "#D0E6F5",
    surfaceTint: "#2F8FD3",
    surfaceContainerLowest: "#FFFFFF",
    surfaceContainerLow: "#EAF5FD",
    surfaceContainer: "#E1F0FB",
    surfaceContainerHigh: "#D5E9F7",
    surfaceContainerHighest: "#C6E0F2",
    fgSurface: "#0E2A3B",
    fgSurfaceVariant: "#3B5A6D",
    fgPrimary: "#FFFFFF",
    outline: "#5D7F94",
    outlineVariant: "#A9C9DC",
    primary: "#1686D1",
    primaryContainer: "#B7E2FF",
    secondary: "#2C9E86",
    secondaryContainer: "#C2F0E4",
    secondaryFixed: "#9FE3D2",
    tertiary: "#5A8AD8",
    tertiaryContainer: "#D7E8FF",
    error: "#B3261E",
    errorContainer: "#F9DEDC",
    fgErrorContainer: "#410E0B",
    blueContainer: "#B9E4FF",
    greenContainer: "#C7F2E2",
    cyan: "#7FD8E8",
    inverseSurface: "#0E2A3B",
    inverseOnSurface: "#EAF7FF",
    shadow: "#0B2A3D"
};

var AQUA_COLORS = {
    background: "#99D0FC",
    surface: "#1686D1",
    surfaceDim: "#0D75BC",
    surfaceBright: "#99D0FC",
    surfaceVariant: "#1A548B",
    surfaceTint: "#99D0FC",
    surfaceContainerLowest: "#99D0FC",
    surfaceContainerLow: "#1686D1",
    surfaceContainer: "#128ADB",
    surfaceContainerHigh: "#0D75BC",
    surfaceContainerHighest: "#1A548B",
    fgSurface: "#FFFFFF",
    fgSurfaceVariant: "#E3F3FF",
    // Tinta oscura de los controles/inversos: suficientemente profunda para
    // leerse incluso sobre las paradas oscuras (#0D75BC, #1A548B) de Aqua.
    fgPrimary: "#021B2F",
    outline: "#4DA1DA",
    outlineVariant: "#4DA1DA",
    primary: "#99D0FC",
    primaryContainer: "#0D75BC",
    secondary: "#769CDB",
    secondaryContainer: "#128ADB",
    secondaryFixed: "#99D0FC",
    tertiary: "#4DD0E1",
    tertiaryContainer: "#0D75BC",
    error: "#7A1C1C",
    errorContainer: "#4D1010",
    fgErrorContainer: "#FFE3E3",
    blueContainer: "#1686D1",
    greenContainer: "#0D75BC",
    cyan: "#7FE7F5",
    inverseSurface: "#1A548B",
    inverseOnSurface: "#E3F3FF",
    shadow: "#0D4B7A",
    // Paradas propias del preset Frutiger Aqua que no coinciden con los
    // roles M3; viven aquí para que las superficies sólo citen roles.
    aquaFocusTop: "#324CC8",
    aquaFocusMid: "#182183",
    aquaFocusDeep: "#050C2D",
    aquaFocusEnd: "#090A3B",
    aquaFocusBorder: "#273192",
    aquaPrimaryTop: "#5A76C3",
    aquaPrimaryMid: "#44519F",
    aquaPrimaryCore: "#222E89",
    aquaPrimaryDeep: "#1B2A55",
    aquaPrimaryEnd: "#2A4083"
};

var GNOME_COLORS = {
    background: "#000000",
    surface: "#181818",
    surfaceDim: "#000000",
    surfaceBright: "#303030",
    surfaceVariant: "#1A1A1A",
    surfaceTint: "#3584E4",
    surfaceContainerLowest: "#000000",
    surfaceContainerLow: "#000000",
    surfaceContainer: "#000000",
    surfaceContainerHigh: "#0F0F0F",
    surfaceContainerHighest: "#1A1A1A",
    fgSurface: "#FFFFFF",
    fgSurfaceVariant: "#B5B5B5",
    fgPrimary: "#FFFFFF",
    outline: "#777777",
    outlineVariant: "#303030",
    primary: "#3584E4",
    primaryContainer: "#1B4B7A",
    secondary: "#62A0EA",
    secondaryContainer: "#1F3A57",
    secondaryFixed: "#9ECBFF",
    tertiary: "#9141AC",
    tertiaryContainer: "#4A2357",
    error: "#E01B24",
    errorContainer: "#5C1114",
    fgErrorContainer: "#FFDAD6",
    blueContainer: "#1B4B7A",
    greenContainer: "#1D4A2E",
    cyan: "#5BC8E8",
    inverseSurface: "#FFFFFF",
    inverseOnSurface: "#000000",
    shadow: "#000000",
    // El preset GNOME de Ambxst usa overPrimaryContainer como relleno de
    // srPrimaryFocus; en su tema oscuro lo dejamos azul profundo para que el
    // texto claro de overPrimary mantenga el contraste.
    overPrimaryContainer: "#1B4B7A"
};

var MANGA_COLORS = {
    background: "#FFFFFF",
    surface: "#EDEDED",
    surfaceDim: "#DADADA",
    surfaceBright: "#DEDEDE",
    surfaceVariant: "#E0E0E0",
    surfaceTint: "#111111",
    surfaceContainerLowest: "#FFFFFF",
    surfaceContainerLow: "#F7F7F7",
    surfaceContainer: "#F1F1F1",
    surfaceContainerHigh: "#E6E6E6",
    surfaceContainerHighest: "#D8D8D8",
    fgSurface: "#0A0A0A",
    fgSurfaceVariant: "#3A3A3A",
    fgPrimary: "#FFFFFF",
    outline: "#111111",
    outlineVariant: "#9A9A9A",
    primary: "#D7263D",
    primaryContainer: "#FFE1E5",
    secondary: "#111111",
    secondaryContainer: "#E5E5E5",
    secondaryFixed: "#FFFFFF",
    tertiary: "#2B59C3",
    tertiaryContainer: "#DDE6FF",
    error: "#B00020",
    errorContainer: "#FFDAD6",
    fgErrorContainer: "#410002",
    blueContainer: "#DDE6FF",
    greenContainer: "#D7F2E4",
    cyan: "#2B59C3",
    inverseSurface: "#111111",
    inverseOnSurface: "#FFFFFF",
    shadow: "#000000"
};

var RETRO_COLORS = {
    background: "#F2ECD9",
    surface: "#EBE3CE",
    surfaceDim: "#D8CFB8",
    surfaceBright: "#FBF7EA",
    surfaceVariant: "#D5CAB0",
    surfaceTint: "#1D5C45",
    surfaceContainerLowest: "#FBF7EA",
    surfaceContainerLow: "#F2ECD9",
    surfaceContainer: "#E8E0CA",
    surfaceContainerHigh: "#DDD3BA",
    surfaceContainerHighest: "#CFC3A8",
    fgSurface: "#161510",
    fgSurfaceVariant: "#3E3A2D",
    fgPrimary: "#F7F2E3",
    outline: "#231F17",
    outlineVariant: "#8C8069",
    primary: "#1F6F54",
    primaryContainer: "#CBE8D9",
    secondary: "#8A3A2A",
    secondaryContainer: "#F2D5CE",
    secondaryFixed: "#D7E8DA",
    tertiary: "#8A6A1F",
    tertiaryContainer: "#F3E4B5",
    error: "#A5231B",
    errorContainer: "#F7D6D1",
    fgErrorContainer: "#3B0A07",
    blueContainer: "#C9DDF0",
    greenContainer: "#CDE8D4",
    cyan: "#2B7C8A",
    inverseSurface: "#161510",
    inverseOnSurface: "#F2ECD9",
    shadow: "#1B1710"
};

// Lithic: papel cálido, tinta oscura y un oro reservado para el acento.
// Los minerales (jade, lapis, ámbar, jasper) son estados fijos, no acentos.
var LITHIC_COLORS = {
    background: "#EFE6D3",
    surface: "#F6F0E1",
    surfaceDim: "#E3D8C2",
    surfaceBright: "#FDF9EF",
    surfaceVariant: "#E7DECB",
    surfaceTint: "#B8892E",
    surfaceContainerLowest: "#FBF6EA",
    surfaceContainerLow: "#F5EEDD",
    surfaceContainer: "#F0E7D4",
    surfaceContainerHigh: "#E8DDC6",
    surfaceContainerHighest: "#DDD0B6",
    fgSurface: "#1B1813",
    fgSurfaceVariant: "#4B4336",
    fgPrimary: "#1B1405",
    outline: "#3A3328",
    outlineVariant: "#A79B84",
    primary: "#B8892E",
    primaryContainer: "#EAD8AC",
    secondary: "#2F7A5C",
    secondaryContainer: "#CDE7D7",
    secondaryFixed: "#B7DCC6",
    tertiary: "#2E5E9E",
    tertiaryContainer: "#D2E0F6",
    error: "#B23A2E",
    errorContainer: "#F4D2CD",
    fgErrorContainer: "#4A0F0A",
    blueContainer: "#D2E0F6",
    greenContainer: "#CDE7D7",
    cyan: "#3C7F8C",
    inverseSurface: "#1B1813",
    inverseOnSurface: "#F6F0E1",
    shadow: "#1B1813",
    onSurface: "#1B1813",
    onSurfaceVariant: "#4B4336",
    onPrimary: "#1B1405",
    onErrorContainer: "#4A0F0A",
    gold: "#B8892E",
    onGold: "#1B1405",
    goldInk: "#8A6418",
    jade: "#2F7A5C",
    lapis: "#2E5E9E",
    amber: "#C77A18",
    jasper: "#B23A2E",
    paper: "#F6F0E1",
    ink: "#1B1813",
    vein: "#A79B84"
};

// Adwaita: gris suave de libadwaita (sidebar < ventana < tarjeta), vistas
// blancas, tinta oscura y un único azul sobrio. Valores de la guía de Ryoku:
// #EBEBED / #FAFAFB / #FFFFFF y acento #3584E4.
var ADWAITA_COLORS = {
    background: "#FAFAFB",
    surface: "#FAFAFB",
    surfaceDim: "#EBEBED",
    surfaceBright: "#FFFFFF",
    surfaceVariant: "#EBEBED",
    surfaceTint: "#3584E4",
    surfaceContainerLowest: "#FFFFFF",
    surfaceContainerLow: "#FFFFFF",
    surfaceContainer: "#F3F3F5",
    surfaceContainerHigh: "#EBEBED",
    surfaceContainerHighest: "#E1E1E4",
    fgSurface: "#1D1D20",
    fgSurfaceVariant: "#5E5E62",
    fgPrimary: "#FFFFFF",
    outline: "#8B8B90",
    outlineVariant: "#C8C8CC",
    primary: "#3584E4",
    primaryContainer: "#D6E6FA",
    secondary: "#2EC27E",
    secondaryContainer: "#D7F2E1",
    secondaryFixed: "#D6E6FA",
    tertiary: "#9141AC",
    tertiaryContainer: "#EBD7F2",
    error: "#E01B24",
    errorContainer: "#FDE7E9",
    fgErrorContainer: "#410E0B",
    blueContainer: "#D6E6FA",
    greenContainer: "#D7F2E1",
    cyan: "#2B8FA8",
    inverseSurface: "#2C2C2C",
    inverseOnSurface: "#FAFAFB",
    shadow: "#000000",
    onSurface: "#1D1D20",
    onSurfaceVariant: "#5E5E62",
    onPrimary: "#FFFFFF",
    onErrorContainer: "#410E0B",
    accent: "#3584E4"
};

// Fluent: Mica oscuro por capas (#202020/#2B2B2B/#333333) con azul
// cielo de acento y tinta clara.
var FLUENT_COLORS = {
    background: "#1B1B1B",
    surface: "#202020",
    surfaceDim: "#181818",
    surfaceBright: "#454545",
    surfaceVariant: "#2B2B2B",
    surfaceTint: "#60CDFF",
    surfaceContainerLowest: "#181818",
    surfaceContainerLow: "#242424",
    surfaceContainer: "#2B2B2B",
    surfaceContainerHigh: "#333333",
    surfaceContainerHighest: "#3D3D3D",
    fgSurface: "#FFFFFF",
    fgSurfaceVariant: "#C8C8C8",
    fgPrimary: "#0A1A24",
    outline: "#8A8A8A",
    outlineVariant: "#4A4A4A",
    primary: "#60CDFF",
    primaryContainer: "#1E3A4A",
    secondary: "#4CC2FF",
    secondaryContainer: "#1B3442",
    secondaryFixed: "#BDE9FF",
    tertiary: "#9A8CFF",
    tertiaryContainer: "#302A55",
    error: "#FF99A4",
    errorContainer: "#5A1A22",
    fgErrorContainer: "#FFDAD6",
    blueContainer: "#1E3A4A",
    greenContainer: "#1E3B2B",
    cyan: "#60CDFF",
    inverseSurface: "#F3F3F3",
    inverseOnSurface: "#1B1B1B",
    shadow: "#000000",
    onSurface: "#FFFFFF",
    onSurfaceVariant: "#C8C8C8",
    onPrimary: "#0A1A24",
    onErrorContainer: "#FFDAD6",
    accent: "#60CDFF",
    mica: "#2B2B2B",
    micaAlt: "#333333"
};

// ── Constructores de superficies ──────────────────────────────────────────

function solid(role, opacity, borderColor, borderWidth, itemColor) {
    return {
        kind: "solid",
        opacity: opacity === undefined ? 1 : opacity,
        angle: 0,
        centerX: 0.5,
        centerY: 0.5,
        stops: [[role, 0]],
        border: { color: borderColor || role, width: borderWidth || 0 },
        itemColor: itemColor || "fgSurface"
    };
}

function linear(stops, opacity, angle, borderColor, borderWidth, itemColor) {
    return {
        kind: "linear",
        opacity: opacity === undefined ? 1 : opacity,
        angle: angle || 0,
        centerX: 0.5,
        centerY: 0.5,
        stops: stops,
        border: { color: borderColor || "outline", width: borderWidth || 0 },
        itemColor: itemColor || "fgSurface"
    };
}

function radial(stops, opacity, centerX, centerY, borderColor, borderWidth, itemColor) {
    return {
        kind: "radial",
        opacity: opacity === undefined ? 1 : opacity,
        angle: 0,
        centerX: centerX === undefined ? 0.5 : centerX,
        centerY: centerY === undefined ? 0 : centerY,
        stops: stops,
        border: { color: borderColor || "outline", width: borderWidth || 0 },
        itemColor: itemColor || "fgSurface"
    };
}

function halftone(stops, opacity, dotMin, dotMax, start, end,
                  dotColor, backgroundColor, borderColor, borderWidth, itemColor) {
    return {
        kind: "halftone",
        opacity: opacity === undefined ? 1 : opacity,
        angle: 0,
        centerX: 0.5,
        centerY: 0.5,
        stops: stops,
        halftone: {
            dotMin: dotMin === undefined ? 0 : dotMin,
            dotMax: dotMax === undefined ? 2 : dotMax,
            start: start === undefined ? 0 : start,
            end: end === undefined ? 1 : end,
            dotColor: dotColor || "primary",
            backgroundColor: backgroundColor || "surface"
        },
        border: { color: borderColor || "outline", width: borderWidth || 0 },
        itemColor: itemColor || "fgSurface"
    };
}

// ── Catálogo de perfiles ──────────────────────────────────────────────────

var PROFILES = [
    {
        id: "caparazon",
        name: "Caparazón",
        kanji: "猫",
        description: "Aspecto clásico de Caparazón Shell: superficies sólidas, esquinas redondeadas y la barra lip de siempre.",
        palette: null,
        colors: null,
        roundness: 16,
        corners: "round",
        chamfer: 0,
        screenCorners: false,
        shadows: { opacity: 0.30, blur: 0.45, offsetX: 0, offsetY: 2, color: "#000000" },
        fonts: {
            kind: "sans",
            family: "Noto Sans Display",
            serif: "Noto Serif",
            jp: "Noto Sans CJK JP",
            mono: "Noto Sans Mono",
            size: 13
        },
        bar: {
            shape: "lip", pillStyle: "default", frame: false,
            frameThickness: 0, showBorder: false, showShadow: true,
            contain: false, squished: false, position: "top",
            transparent: false
        },
        dock: { variant: "default", margin: 4, spacing: 4, position: "bottom" },
        surfaces: {
            bg: solid("surfaceContainer", 1, "outlineVariant", 0),
            popup: solid("surfaceContainer", 1, "outlineVariant", 1),
            bar: solid("surfaceContainer", 1, "outlineVariant", 0),
            dock: solid("surfaceContainer", 1, "outlineVariant", 0),
            rail: solid("surfaceContainerHigh", 1, "outlineVariant", 0),
            card: solid("surfaceContainerHigh", 1, "outlineVariant", 0),
            chip: solid("surfaceContainerHigh", 1, "outlineVariant", 0),
            pane: solid("surfaceContainerHigh", 1, "outlineVariant", 0),
            common: solid("surfaceContainer", 1, "outlineVariant", 0),
            // Focus e interior equivalen a Theme.chipHover (surfaceContainerHighest)
            // como en el Caparazón original: el hover tiene que separarse de chip.
            focus: solid("surfaceContainerHighest", 1, "outlineVariant", 0, "fgSurface"),
            primary: solid("primary", 1, "primary", 0, "fgPrimary"),
            primaryFocus: solid("primary", 1, "primary", 0, "fgPrimary"),
            internalbg: solid("surfaceContainerHighest", 1, "outlineVariant", 0, "fgSurface")
        }
    },
    {
        id: "dotsquared",
        name: "Dotsquared",
        kanji: "点",
        description: "Preset Dotsquared de Ambxst: esquinas rectas, trama halftone en fondo, barra y dock, sombra dura, barra de módulos squished y dock flotante a la izquierda.",
        palette: "material",
        colors: null,
        roundness: 0,
        corners: "round",
        chamfer: 0,
        screenCorners: false,
        shadows: { opacity: 0.5, blur: 0, offsetX: 1, offsetY: 1, color: "#000000" },
        fonts: {
            kind: "mono",
            family: "Terminus",
            serif: "Terminus",
            jp: "Noto Sans CJK JP",
            mono: "Terminus",
            size: 11
        },
        bar: {
            shape: "pill", pillStyle: "squished", frame: false,
            frameThickness: 8, showBorder: false, showShadow: true,
            contain: false, squished: true, position: "top",
            transparent: true
        },
        dock: { variant: "floating", margin: 4, spacing: 4, position: "left" },
        // Recetas reales de assets/presets/Dotsquared/theme.json. La barra
        // usa srBg porque srBarBg tiene opacidad 0 (modo módulos).
        surfaces: {
            bg: halftone([["surfaceBright", 0]], 1, 2.040334302325581, 2, 0, 1,
                "background", "surface", "surfaceVariant", 1, "overBackground"),
            popup: halftone([["background", 0], ["overSurfaceVariant", 1]], 1,
                2.0494186046511627, 2.0100532945736433, 0, 1,
                "surfaceDim", "surfaceBright", "surfaceTint", 1, "overBackground"),
            bar: halftone([["surfaceBright", 0]], 1, 2.040334302325581, 2, 0, 1,
                "background", "surface", "surfaceVariant", 1, "overBackground"),
            dock: halftone([["surfaceBright", 0]], 1, 2.040334302325581, 2, 0, 1,
                "background", "surface", "surfaceVariant", 1, "overBackground"),
            rail: linear([["background", 0]], 1, 0, "surfaceVariant", 1,
                "overBackground"),
            card: halftone([["surface", 0]], 1, 2.003391472868217, 2, 0, 1,
                "background", "surface", "surfaceVariant", 1, "overBackground"),
            chip: halftone([["surfaceBright", 0]], 1, 2.040334302325581, 2, 0, 1,
                "background", "surface", "surfaceVariant", 1, "overBackground"),
            pane: linear([["background", 0]], 1, 0, "surfaceVariant", 1,
                "overBackground"),
            common: halftone([["surface", 0]], 1, 2.003391472868217, 2, 0, 1,
                "background", "surface", "surfaceVariant", 1, "overBackground"),
            focus: halftone([["surfaceBright", 0]], 1, 2, 2, 0, 1,
                "surface", "surfaceBright", "surfaceTint", 1, "overBackground"),
            primary: linear([["primary", 0]], 1, 0, "overPrimaryContainer", 1,
                "overPrimary"),
            primaryFocus: linear([["overPrimaryContainer", 0]], 1, 0,
                "overBackground", 1, "overPrimary"),
            internalbg: halftone([["outlineVariant", 0]], 1,
                1.9670542635658914, 2, 0, 1,
                "surface", "background", "surfaceVariant", 1, "overBackground")
        }
    },
    {
        id: "frutiger-aero",
        name: "Frutiger Aero",
        kanji: "硝",
        description: "Preset Frutiger Aero de Ambxst: cristal radial azul-verde al 80 %, píldoras de módulos con 4 px de aire, dock flotante, sombra muy suave y cuñas de 20 px.",
        palette: null,
        colors: AERO_COLORS,
        roundness: 16,
        corners: "round",
        chamfer: 0,
        screenCorners: true,
        shadows: { opacity: 0.25, blur: 1, offsetX: 0, offsetY: 0, color: "#0B2A3D" },
        fonts: {
            kind: "condensed",
            family: "Roboto Condensed",
            serif: "Roboto Condensed",
            jp: "Noto Sans CJK JP",
            mono: "Iosevka Nerd Font Mono",
            size: 14
        },
        bar: {
            shape: "pill", pillStyle: "default", frame: false,
            frameThickness: 6, showBorder: false, showShadow: true,
            contain: false, squished: false, position: "top",
            transparent: true
        },
        dock: { variant: "floating", margin: 4, spacing: 4, position: "bottom" },
        // Recetas reales de assets/presets/Frutiger Aero/theme.json; srBarBg
        // es transparente, así que la barra pinta srBg como los widgets.
        surfaces: {
            bg: radial([["blueContainer", 0], ["surfaceContainerLowest", 0.5],
                ["blueContainer", 0.501], ["greenContainer", 1]], 0.8, 0.5, 0,
                "surfaceBright", 0, "overBackground"),
            popup: radial([["blueContainer", 0], ["surfaceContainerLowest", 0.5],
                ["surface", 0.501], ["greenContainer", 1]], 0.8, 0.5, 0,
                "surfaceBright", 2, "overBackground"),
            bar: radial([["blueContainer", 0], ["surfaceContainerLowest", 0.5],
                ["blueContainer", 0.501], ["greenContainer", 1]], 0.8, 0.5, 0,
                "surfaceBright", 0, "overBackground"),
            dock: radial([["blueContainer", 0], ["surfaceContainerLowest", 0.5],
                ["blueContainer", 0.501], ["greenContainer", 1]], 0.8, 0.5, 0,
                "surfaceBright", 0, "overBackground"),
            rail: radial([["surface", 0], ["surfaceContainerLowest", 0.5],
                ["surface", 0.501], ["background", 1]], 0.7, 0.5, 0,
                "surfaceBright", 2, "overBackground"),
            card: linear([["surface", 0], ["surfaceContainerLowest", 1]], 0.7, 0,
                "secondaryFixed", 2, "overBackground"),
            chip: radial([["blueContainer", 0], ["surfaceContainerLowest", 0.5],
                ["blueContainer", 0.501], ["greenContainer", 1]], 0.8, 0.5, 0,
                "surfaceBright", 0, "overBackground"),
            pane: radial([["surface", 0], ["surfaceContainerLowest", 0.5],
                ["surface", 0.501], ["background", 1]], 0.7, 0.5, 0,
                "surfaceBright", 2, "overBackground"),
            common: linear([["surface", 0], ["surfaceContainerLowest", 1]], 0.7, 0,
                "secondaryFixed", 2, "overBackground"),
            focus: radial([["surfaceBright", 0], ["surfaceBright", 0.501],
                ["surfaceContainerLowest", 0.5], ["surfaceContainerLowest", 1]],
                0.5, 0.5, 0, "surfaceContainerLowest", 2, "overBackground"),
            primary: radial([["primaryFixedDim", 0], ["surfaceContainerLowest", 0.5],
                ["primaryContainer", 0.501], ["primaryFixedDim", 1]], 0.8, 0.5,
                0.02842531922043011, "primaryFixed", 2, "primary"),
            primaryFocus: radial([["overPrimaryContainer", 0],
                ["surfaceTint", 0.501], ["primaryFixed", 0.5],
                ["primaryContainer", 1]], 0.5, 0.5, 0, "primaryFixed", 2,
                "overPrimary"),
            internalbg: radial([["blueContainer", 0], ["surfaceContainerLowest", 0.5],
                ["blueContainer", 0.501], ["greenContainer", 1]], 0.8, 0.5, 0,
                "surfaceBright", 2, "overBackground")
        }
    },
    {
        id: "frutiger-aqua",
        name: "Frutiger Aqua",
        kanji: "水",
        description: "Preset Frutiger Aqua de Ambxst: franja inferior radial azul al 81 %, píldoras con borde de 2 px, dock integrado y sin sombra de tema.",
        palette: null,
        colors: AQUA_COLORS,
        roundness: 16,
        corners: "round",
        chamfer: 0,
        screenCorners: true,
        shadows: { opacity: 0, blur: 1, offsetX: 0, offsetY: 0, color: "#0D4B7A" },
        fonts: {
            kind: "condensed",
            family: "Roboto Condensed",
            serif: "Roboto Condensed",
            jp: "Noto Sans CJK JP",
            mono: "Iosevka Nerd Font Mono",
            size: 14
        },
        bar: {
            shape: "pill", pillStyle: "default", frame: false,
            frameThickness: 8, showBorder: false, showShadow: false,
            contain: false, squished: false, position: "bottom",
            transparent: false
        },
        dock: { variant: "integrated", margin: 4, spacing: 4, position: "bottom" },
        // Recetas de assets/presets/Frutiger Aqua/theme.json. Las paradas
        // literales del preset se guardan como roles de AQUA_COLORS.
        surfaces: {
            bg: linear([["background", 0.003], ["surfaceDim", 0.249],
                ["surface", 0.183], ["background", 0.994], ["surface", 0.79]],
                0.81, 0, "outline", 2, "overWhiteContainer"),
            popup: linear([["background", 0.145], ["surface", 0.306],
                ["surface", 0.37], ["surfaceDim", 0.484], ["surface", 0.642],
                ["surfaceContainer", 0.776], ["background", 0.986]], 0.9, 0,
                "outline", 2, "white"),
            bar: radial([["secondary", 0], ["surfaceVariant", 1],
                ["surfaceVariant", 0.387], ["secondary", 0.124]], 0.81,
                0.5240780409946236, 0, "surfaceBright", 0, "overBackground"),
            dock: linear([["background", 0.003], ["surfaceDim", 0.249],
                ["surface", 0.183], ["background", 0.994], ["surface", 0.79]],
                0.81, 0, "outline", 2, "overWhiteContainer"),
            rail: radial([["background", 0], ["surface", 0.306],
                ["surface", 0.37], ["surfaceDim", 0.484], ["surface", 0.642],
                ["surfaceContainer", 0.776], ["background", 1]], 0.88, 0.5, 0,
                "cyan", 2, "white"),
            card: linear([["background", 0], ["surface", 0.306],
                ["surface", 0.37], ["surfaceDim", 0.484], ["surface", 0.642],
                ["surfaceContainer", 0.776], ["background", 1]], 0.9, 0,
                "cyan", 1, "overBackground"),
            chip: linear([["background", 0.003], ["surfaceDim", 0.249],
                ["surface", 0.183], ["background", 0.994], ["surface", 0.79]],
                0.81, 0, "outline", 2, "overWhiteContainer"),
            pane: radial([["background", 0], ["surface", 0.306],
                ["surface", 0.37], ["surfaceDim", 0.484], ["surface", 0.642],
                ["surfaceContainer", 0.776], ["background", 1]], 0.88, 0.5, 0,
                "cyan", 2, "white"),
            common: linear([["background", 0], ["surface", 0.306],
                ["surface", 0.37], ["surfaceDim", 0.484], ["surface", 0.642],
                ["surfaceContainer", 0.776], ["background", 1]], 0.9, 0,
                "cyan", 1, "overBackground"),
            focus: linear([["aquaFocusTop", 0], ["aquaFocusEnd", 0.987],
                ["aquaFocusMid", 0.517], ["aquaFocusDeep", 0.592]], 0.8, 0,
                "aquaFocusBorder", 2, "white"),
            primary: radial([["aquaPrimaryTop", 0], ["aquaPrimaryEnd", 0.993],
                ["aquaPrimaryMid", 0.417], ["aquaPrimaryCore", 0.557],
                ["aquaPrimaryDeep", 0.668]], 0.8, 0.5, 0.02842531922043011,
                "primaryFixed", 2, "white"),
            primaryFocus: radial([["overPrimaryContainer", 0], ["surfaceTint", 0.501],
                ["primaryFixed", 0.5], ["primaryContainer", 1]], 0.5, 0.5, 0,
                "primaryFixed", 2, "overWhite"),
            internalbg: radial([["surface", 0], ["surface", 0.402],
                ["surfaceDim", 0.631], ["surface", 0.827], ["background", 1]],
                0.8, 0.5, 0, "outline", 2, "white")
        }
    },
    {
        id: "gnome",
        name: "GNOME",
        kanji: "影",
        description: "Preset GNOME de Ambxst: OLED negro puro, barra superior contenida a ancho completo con marco de grosor 0, radio 20, dock flotante y cuñas de 20 px.",
        palette: null,
        colors: GNOME_COLORS,
        roundness: 16,
        corners: "round",
        chamfer: 0,
        screenCorners: true,
        shadows: { opacity: 0.5, blur: 1, offsetX: 0, offsetY: 0, color: "#000000" },
        fonts: {
            kind: "condensed",
            family: "Roboto Condensed",
            serif: "Roboto Condensed",
            jp: "Noto Sans CJK JP",
            mono: "Iosevka Nerd Font Mono",
            size: 14
        },
        bar: {
            shape: "contained", pillStyle: "default", frame: true,
            frameThickness: 0, showBorder: false, showShadow: true,
            contain: true, squished: false, position: "top",
            transparent: false
        },
        dock: { variant: "floating", margin: 4, spacing: 4, position: "bottom" },
        // Recetas de assets/presets/GNOME/theme.json: gradientes de una sola
        // parada equivalentes a sólidos; sólo srPopup conserva borde de 2 px.
        surfaces: {
            bg: solid("background", 1, "surfaceBright", 0, "overBackground"),
            popup: solid("background", 1, "surfaceBright", 2, "overBackground"),
            bar: solid("background", 1, "surfaceBright", 0, "overBackground"),
            dock: solid("background", 1, "surfaceBright", 0, "overBackground"),
            rail: solid("surface", 1, "surfaceBright", 0, "overBackground"),
            card: solid("surface", 1, "surfaceBright", 0, "overBackground"),
            chip: solid("background", 1, "surfaceBright", 0, "overBackground"),
            pane: solid("surface", 1, "surfaceBright", 0, "overBackground"),
            common: solid("surface", 1, "surfaceBright", 0, "overBackground"),
            focus: solid("surfaceBright", 1, "surfaceBright", 0, "overBackground"),
            primary: solid("primary", 1, "primary", 0, "overPrimary"),
            primaryFocus: solid("overPrimaryContainer", 1, "overBackground", 0,
                "overPrimary"),
            internalbg: solid("background", 1, "surfaceBright", 0, "overBackground")
        }
    },
    {
        id: "liquid-glass",
        name: "Liquid Glass",
        kanji: "鏡",
        description: "Preset Liquid Glass de Ambxst: cristal radial al 20-70 % con centros desplazados, píldoras de módulos de radio 14, dock flotante a 4 px, borde fino y cuñas de 18 px.",
        palette: "oled",
        colors: null,
        roundness: 14,
        corners: "round",
        chamfer: 0,
        screenCorners: true,
        shadows: { opacity: 0.5, blur: 1, offsetX: 0, offsetY: 0, color: "#000000" },
        fonts: {
            kind: "condensed",
            family: "Roboto Condensed",
            serif: "Roboto Condensed",
            jp: "Noto Sans CJK JP",
            mono: "Roboto Mono",
            size: 14
        },
        bar: {
            shape: "pill", pillStyle: "default", frame: false,
            frameThickness: 8, showBorder: false, showShadow: true,
            contain: true, squished: false, position: "top",
            transparent: true
        },
        dock: { variant: "floating", margin: 4, spacing: 4, position: "bottom" },
        // Recetas de assets/presets/Liquid Glass/theme.json. containBar es
        // true en el preset pero frameEnabled=false, así que la barra flota
        // como píldoras; srBarBg (opacidad 0) se sustituye por srBg.
        surfaces: {
            bg: radial([["background", 0.25], ["overBackground", 0.75]],
                0.3, 0.401377688172043, 0.3990255376344086,
                "surfaceVariant", 0, "overBackground"),
            popup: linear([["background", 0], ["overSurfaceVariant", 1]],
                0.3, 0, "surfaceVariant", 1, "overBackground"),
            bar: radial([["background", 0.25], ["overBackground", 0.75]],
                0.3, 0.401377688172043, 0.3990255376344086,
                "surfaceVariant", 0, "overBackground"),
            dock: radial([["background", 0.25], ["overBackground", 0.75]],
                0.3, 0.401377688172043, 0.3990255376344086,
                "surfaceVariant", 0, "overBackground"),
            rail: radial([["surface", 0], ["overSurfaceVariant", 1]],
                0.3, 0.5, 0.5, "surfaceBright", 0, "overBackground"),
            card: radial([["surface", 0], ["overSurfaceVariant", 1]],
                0.3, 0.5, 0.5, "surfaceBright", 0, "overBackground"),
            chip: radial([["background", 0.25], ["overBackground", 0.75]],
                0.3, 0.401377688172043, 0.3990255376344086,
                "surfaceVariant", 0, "overBackground"),
            pane: radial([["surface", 0], ["overSurfaceVariant", 1]],
                0.3, 0.5, 0.5, "surfaceBright", 0, "overBackground"),
            common: radial([["surface", 0], ["overSurfaceVariant", 1]],
                0.3, 0.5, 0.5, "surfaceBright", 0, "overBackground"),
            focus: radial([["surfaceBright", 0], ["overSurfaceVariant", 1]],
                0.5, 0.5, 0.5, "surfaceBright", 0, "overBackground"),
            primary: radial([["primary", 0.25], ["overBackground", 0.75]],
                0.5, 0.6005124327956989, 0.6032006048387096,
                "primary", 0, "primaryFixed"),
            primaryFocus: radial([["overPrimaryContainer", 0.25],
                ["overBackground", 0.75]], 0.7, 0.40072664650537637,
                0.4031628024193548, "overBackground", 0, "primaryFixed"),
            internalbg: radial([["background", 0], ["overSurfaceVariant", 1]],
                0.2, 0.5, 0.5, "surfaceBright", 0, "overBackground")
        }
    },
    {
        id: "manga",
        name: "Manga",
        kanji: "漫",
        description: "Preset Manga de Ambxst: superficies y controles en trama halftone, marco perimetral de 8 px, barra flotante de módulos, dock default con faldones y paleta de cómic en blanco, negro y rojo.",
        palette: null,
        colors: MANGA_COLORS,
        roundness: 16,
        corners: "round",
        chamfer: 0,
        screenCorners: true,
        shadows: { opacity: 0.5, blur: 1, offsetX: 0, offsetY: 0, color: "#000000" },
        fonts: {
            kind: "condensed",
            family: "Roboto Condensed",
            serif: "Roboto Condensed",
            jp: "Noto Sans CJK JP",
            mono: "Roboto Mono",
            size: 14
        },
        bar: {
            shape: "contained", pillStyle: "default", frame: true,
            frameThickness: 8, showBorder: false, showShadow: true,
            contain: false, squished: false, position: "top",
            transparent: true
        },
        dock: { variant: "default", margin: 4, spacing: 4, position: "bottom" },
        // Recetas de assets/presets/Manga/theme.json: todo halftone; el
        // marco (frame=true, grosor 8) no contiene la barra (containBar=false)
        // y srBarBg transparente hace que la barra use srBg.
        surfaces: {
            bg: halftone([["background", 0]], 1, 0, 2, 0, 1,
                "background", "surface", "surfaceBright", 0, "overBackground"),
            popup: halftone([["background", 0]], 1, 0, 2, 0, 1,
                "surface", "background", "surfaceBright", 0, "overBackground"),
            bar: halftone([["background", 0]], 1, 0, 2, 0, 1,
                "background", "surface", "surfaceBright", 0, "overBackground"),
            dock: halftone([["background", 0]], 1, 0, 2, 0, 1,
                "background", "surface", "surfaceBright", 0, "overBackground"),
            rail: halftone([["surface", 0]], 1, 0, 2.0048076923076925, 0, 1,
                "surfaceBright", "surface", "surfaceBright", 0, "overBackground"),
            card: halftone([["surface", 0]], 1, 0, 2.0444711538461537, 0, 1,
                "background", "surfaceBright", "surfaceBright", 0, "overBackground"),
            chip: halftone([["background", 0]], 1, 0, 2, 0, 1,
                "background", "surface", "surfaceBright", 0, "overBackground"),
            pane: halftone([["surface", 0]], 1, 0, 2.0048076923076925, 0, 1,
                "surfaceBright", "surface", "surfaceBright", 0, "overBackground"),
            common: halftone([["surface", 0]], 1, 0, 2.0444711538461537, 0, 1,
                "background", "surfaceBright", "surfaceBright", 0, "overBackground"),
            focus: halftone([["surfaceBright", 0]], 1, 0, 2.048076923076923, 0, 1,
                "surfaceVariant", "surfaceContainerLowest", "surfaceBright", 0,
                "overBackground"),
            primary: halftone([["primary", 0]], 1, 0, 2, 0, 1,
                "primaryFixed", "primary", "primary", 0, "overPrimary"),
            primaryFocus: halftone([["overBackground", 0]], 1, 0,
                1.9963942307692308, 0, 1,
                "primary", "primaryFixed", "overBackground", 0, "overPrimary"),
            internalbg: halftone([["background", 0]], 1, 0, 2, 0, 1,
                "background", "surface", "surfaceBright", 0, "overBackground")
        }
    },
    {
        id: "retro",
        name: "Retro",
        kanji: "昔",
        description: "Preset Retro de Ambxst: papel cálido con trama halftone, marco cuadrado de 4 px, barra inferior contenida, dock integrado al inicio, sombra dura y tipografía monoespaciada.",
        palette: null,
        colors: RETRO_COLORS,
        roundness: 0,
        corners: "round",
        chamfer: 0,
        screenCorners: false,
        shadows: { opacity: 0.5, blur: 0, offsetX: 1, offsetY: 1, color: "#1B1710" },
        fonts: {
            kind: "mono",
            family: "Terminus",
            serif: "Terminus",
            jp: "Noto Sans CJK JP",
            mono: "Terminus",
            size: 12
        },
        bar: {
            shape: "contained", pillStyle: "default", frame: true,
            frameThickness: 4, showBorder: true, showShadow: true,
            contain: true, squished: false, position: "bottom",
            transparent: false
        },
        dock: { variant: "integrated", margin: 4, spacing: 4, position: "left" },
        // Recetas de assets/presets/Retro/theme.json. R=0 apaga radios y
        // cuñas; el marco de 4 px sólo reserva y enmarca la banda inferior.
        surfaces: {
            bg: halftone([["surfaceBright", 0]], 1, 2.040334302325581, 2, 0, 1,
                "surfaceBright", "surface", "outline", 1, "overBackground"),
            popup: halftone([["background", 0], ["overSurfaceVariant", 1]], 1,
                2.0494186046511627, 2.0100532945736433, 0, 1,
                "surfaceBright", "surfaceDim", "surfaceTint", 1, "overBackground"),
            bar: halftone([["surfaceBright", 0]], 1, 2, 2, 0, 1,
                "surfaceBright", "surfaceDim", "surfaceTint", 1, "overBackground"),
            dock: halftone([["surfaceBright", 0]], 1, 2.040334302325581, 2, 0, 1,
                "surfaceBright", "surface", "outline", 1, "overBackground"),
            rail: linear([["outlineVariant", 0]], 1, 0, "surfaceTint", 1,
                "overBackground"),
            card: halftone([["surface", 0]], 1, 2.003391472868217, 2, 0, 1,
                "background", "surface", "surfaceTint", 1, "overBackground"),
            chip: halftone([["surfaceBright", 0]], 1, 2.040334302325581, 2, 0, 1,
                "surfaceBright", "surface", "outline", 1, "overBackground"),
            pane: linear([["outlineVariant", 0]], 1, 0, "surfaceTint", 1,
                "overBackground"),
            common: halftone([["surface", 0]], 1, 2.003391472868217, 2, 0, 1,
                "background", "surface", "surfaceTint", 1, "overBackground"),
            focus: halftone([["surfaceBright", 0]], 1, 2, 2, 0, 1,
                "surface", "surfaceBright", "surfaceTint", 1, "overBackground"),
            primary: linear([["primary", 0]], 1, 0, "overPrimaryContainer", 1,
                "overPrimary"),
            primaryFocus: linear([["overPrimaryContainer", 0]], 1, 0,
                "overBackground", 1, "overPrimary"),
            internalbg: linear([["outlineVariant", 0]], 1, 0,
                "overSurfaceVariant", 1, "overBackground")
        }
    },
    {
        id: "lithic",
        name: "Lithic",
        kanji: "石",
        description: "Lenguaje Lithic de Ryoku: papel cálido, tinta, un solo acento oro y minerales de estado; cortes a 45° por parte (3/4/8/14), dither fino, hairline vein de 1 px y cromo plano sin sombra.",
        palette: null,
        colors: LITHIC_COLORS,
        roundness: 0,
        corners: "cut",
        chamfer: 8,
        screenCorners: false,
        // Tabla de partes de docs/lithic/style.json: en Lithic el valor es el
        // corte en px (pulsado entre paréntesis en la documentación de Ryoku).
        corner: {
            badge: 3, button: 4, iconButton: 3, chip: 3, chipOn: 3,
            field: 4, search: 8, segmentTrack: 4, segment: 4, segmentOn: 4,
            switchTrack: 4, switchKnob: 3, slider: 4, row: 8, rowHover: 8,
            rowInner: 3, card: 8, tile: 8, pane: 14, menu: 14, menuItem: 4,
            menuItemEdge: 8, dialog: 14, drawer: 14, snackbar: 8, tooltip: 4,
            toolbar: 10, fab: 8, tab: 4, progress: 3, splitInner: 3,
            bar: 8, dock: 8, panel: 14, popover: 8
        },
        // Tabla de sombras de Ryoku: [0, 0, 0] para el cromo. Caparazón hereda
        // así el papel plano sin blur (las sombras manuales de sidebar y
        // notificación quedan fuera del perfil).
        shadows: { opacity: 0, blur: 0, offsetX: 0, offsetY: 0, color: "#1B1813" },
        fonts: {
            kind: "sans",
            family: "Noto Sans Display",
            serif: "Noto Serif",
            jp: "Noto Sans CJK JP",
            mono: "Noto Sans Mono",
            size: 14
        },
        bar: {
            shape: "contained", pillStyle: "default", frame: false,
            frameThickness: 0, showBorder: true, showShadow: false,
            contain: true, squished: false, position: "top",
            transparent: false
        },
        dock: { variant: "floating", margin: 8, spacing: 4, position: "bottom" },
        surfaces: {
            bg: halftone([["surface", 0]], 1, 0.8, 1.3, 0, 1,
                "outlineVariant", "background", "outlineVariant", 0, "fgSurface"),
            popup: solid("surfaceContainerLowest", 1, "outlineVariant", 1),
            bar: solid("surfaceContainerLow", 1, "outlineVariant", 1),
            dock: solid("surfaceContainerLow", 1, "outlineVariant", 1),
            rail: halftone([["surfaceContainerLow", 0]], 1, 0.7, 1.1, 0, 1,
                "outlineVariant", "surfaceContainerLow", "outlineVariant", 1,
                "fgSurface"),
            card: halftone([["surfaceContainerLowest", 0]], 1, 0.7, 1.2, 0, 1,
                "outlineVariant", "surfaceContainerLowest", "outlineVariant", 1,
                "fgSurface"),
            chip: solid("surfaceContainerHigh", 1, "outlineVariant", 1,
                "fgSurface"),
            pane: linear([["surfaceContainerLowest", 0], ["surfaceContainerLow", 1]], 1, 0,
                "outlineVariant", 1, "fgSurface"),
            common: solid("surfaceContainerLow", 1, "outlineVariant", 1,
                "fgSurface"),
            focus: solid("surfaceContainerHigh", 1, "outline", 1, "fgSurface"),
            primary: solid("primary", 1, "goldInk", 1, "onGold"),
            primaryFocus: solid("primary", 1, "outline", 1, "onGold"),
            internalbg: halftone([["surfaceContainerLow", 0]], 1, 0.6, 1.0, 0, 1,
                "outlineVariant", "surfaceContainerLow", "outlineVariant", 1,
                "fgSurface")
        }
    },
    {
        id: "material",
        name: "Material",
        kanji: "材",
        description: "Lenguaje Material de Ryoku: M3 Expressive tonal y dinámico, planos por tono sin contornos, píldora en barra/botones, esquinas por parte (4/8/12/16/28) y muelles visuales.",
        palette: null,
        colors: null,
        roundness: 24,
        corners: "round",
        chamfer: 0,
        screenCorners: false,
        // Tabla de partes de docs/material/style.json (999 = píldora).
        corner: {
            badge: 999, button: 999, iconButton: 999, chip: 12, chipOn: 999,
            field: 4, search: 999, segmentTrack: 999, segment: 8, segmentOn: 999,
            switchTrack: 999, switchKnob: 999, slider: 8, row: 16, rowHover: 12,
            rowInner: 4, card: 12, tile: 12, pane: 16, menu: 16, menuItem: 4,
            menuItemEdge: 12, dialog: 28, drawer: 16, snackbar: 4, tooltip: 4,
            toolbar: 999, fab: 16, tab: 0, progress: 999, splitInner: 4,
            bar: 999, dock: 999, panel: 28, popover: 16
        },
        // Conversión de corte libre a radio: [corte máximo, radio].
        steps: [[3, 4], [5, 8], [8, 12], [12, 16], [999, 28]],
        shadows: { opacity: 0.30, blur: 0.55, offsetX: 0, offsetY: 2, color: "#000000" },
        fonts: {
            kind: "sans",
            family: "Noto Sans Display",
            serif: "Noto Serif",
            jp: "Noto Sans CJK JP",
            mono: "Roboto Mono",
            size: 14
        },
        bar: {
            shape: "pill", pillStyle: "default", frame: false,
            frameThickness: 0, showBorder: false, showShadow: false,
            contain: true, squished: false, position: "top",
            transparent: false
        },
        dock: { variant: "floating", margin: 6, spacing: 4, position: "bottom" },
        // Material de Ryoku separa por tono: planos sólidos, sin líneas ni
        // halftone; la elevación se reserva a lo flotante (shadows).
        surfaces: {
            bg: solid("surface", 1, "outlineVariant", 0, "fgSurface"),
            popup: solid("surfaceContainerHigh", 1, "outlineVariant", 0, "fgSurface"),
            bar: solid("surfaceContainer", 1, "outlineVariant", 0, "fgSurface"),
            dock: solid("surfaceContainerHigh", 1, "outlineVariant", 0, "fgSurface"),
            rail: solid("surfaceContainerLow", 1, "outlineVariant", 0, "fgSurface"),
            card: solid("surfaceContainer", 1, "outlineVariant", 0, "fgSurface"),
            chip: solid("surfaceContainerHigh", 1, "outlineVariant", 0, "fgSurface"),
            pane: solid("surfaceContainerLow", 1, "outlineVariant", 0, "fgSurface"),
            common: solid("surfaceContainer", 1, "outlineVariant", 0, "fgSurface"),
            focus: solid("surfaceContainerHighest", 1, "outlineVariant", 0,
                "fgSurface"),
            primary: solid("primary", 1, "primary", 0, "fgPrimary"),
            primaryFocus: solid("primary", 1, "primary", 0, "fgPrimary"),
            internalbg: solid("surfaceContainerLow", 1, "outlineVariant", 0,
                "fgSurface")
        }
    },
    {
        id: "adwaita",
        name: "Adwaita",
        kanji: "藍",
        description: "Lenguaje Adwaita de Ryoku/libadwaita: ventana #FAFAFB, barra lateral #EBEBED, tarjetas blancas, bordes tenues de 1 px, azul sobrio, filas internas rectas y sombra muy suave.",
        palette: null,
        colors: ADWAITA_COLORS,
        roundness: 12,
        corners: "round",
        chamfer: 0,
        screenCorners: false,
        // Tabla de partes de docs/adwaita/style.json (999 = píldora).
        corner: {
            badge: 999, button: 9, iconButton: 9, chip: 999, chipOn: 999,
            field: 9, search: 9, segmentTrack: 9, segment: 6, segmentOn: 6,
            switchTrack: 999, switchKnob: 999, slider: 999, row: 12,
            rowHover: 12, rowInner: 0, card: 12, tile: 12, pane: 0,
            menu: 15, menuItem: 9, menuItemEdge: 9, dialog: 15, drawer: 15,
            snackbar: 999, tooltip: 9, toolbar: 15, fab: 9, tab: 9,
            progress: 999, splitInner: 0, bar: 15, dock: 12, panel: 15,
            popover: 15
        },
        steps: [[3, 6], [5, 9], [8, 12], [999, 18]],
        shadows: { opacity: 0.20, blur: 0.55, offsetX: 0, offsetY: 2, color: "#000000" },
        fonts: {
            kind: "sans",
            family: "Noto Sans Display",
            serif: "Noto Serif",
            jp: "Noto Sans CJK JP",
            mono: "Noto Sans Mono",
            size: 15
        },
        bar: {
            shape: "contained", pillStyle: "default", frame: false,
            frameThickness: 0, showBorder: true, showShadow: true,
            contain: true, squished: false, position: "top",
            transparent: false
        },
        dock: { variant: "floating", margin: 6, spacing: 4, position: "bottom" },
        // Adwaita separa por tonos grises/washes y un borde de sombra muy
        // tenue; sin contornos fuertes, todo sólido.
        surfaces: {
            bg: solid("background", 1, "outlineVariant", 0, "fgSurface"),
            popup: solid("surfaceContainerLowest", 1, "outlineVariant", 1,
                "fgSurface"),
            bar: solid("surfaceContainerLowest", 1, "outlineVariant", 1,
                "fgSurface"),
            dock: solid("surfaceContainerLowest", 1, "outlineVariant", 1,
                "fgSurface"),
            rail: solid("surfaceContainer", 1, "outlineVariant", 1, "fgSurface"),
            card: solid("surfaceContainerLowest", 1, "outlineVariant", 1,
                "fgSurface"),
            chip: solid("surfaceContainerHigh", 1, "outlineVariant", 1,
                "fgSurface"),
            pane: solid("surfaceContainerLow", 1, "outlineVariant", 1,
                "fgSurface"),
            common: solid("surfaceContainerLowest", 1, "outlineVariant", 1,
                "fgSurface"),
            focus: solid("surfaceContainer", 1, "outlineVariant", 1, "fgSurface"),
            primary: solid("primary", 1, "primary", 0, "fgPrimary"),
            primaryFocus: solid("primary", 1, "outlineVariant", 1, "fgPrimary"),
            internalbg: solid("surfaceContainerLow", 1, "outlineVariant", 1,
                "fgSurface")
        }
    },
    {
        id: "fluent",
        name: "Fluent",
        kanji: "流",
        description: "Lenguaje Fluent de Ryoku/WinUI: Mica oscuro por capas planas (#1B1B1B/#202020/#2B2B2B/#333333), contorno de 1 px, radios 4/8, acento azul cielo y sombra sólo en flotantes.",
        palette: null,
        colors: FLUENT_COLORS,
        roundness: 8,
        corners: "round",
        chamfer: 0,
        screenCorners: false,
        // Tabla de partes de docs/fluent/style.json (999 = píldora sólo en
        // switch, asa, radio y badge; el resto 4 u 8).
        corner: {
            badge: 999, button: 4, iconButton: 4, chip: 4, chipOn: 4,
            field: 4, search: 4, segmentTrack: 4, segment: 4, segmentOn: 4,
            switchTrack: 999, switchKnob: 999, slider: 2, row: 4, rowHover: 4,
            rowInner: 4, card: 4, tile: 4, pane: 8, menu: 8, menuItem: 4,
            menuItemEdge: 4, dialog: 8, drawer: 8, snackbar: 8, tooltip: 4,
            toolbar: 8, fab: 4, tab: 4, progress: 2, splitInner: 0,
            bar: 8, dock: 8, panel: 8, popover: 8
        },
        steps: [[5, 4], [999, 8]],
        shadows: { opacity: 0.28, blur: 0.75, offsetX: 0, offsetY: 4, color: "#000000" },
        fonts: {
            kind: "sans",
            family: "Noto Sans Display",
            serif: "Noto Serif",
            jp: "Noto Sans CJK JP",
            mono: "Noto Sans Mono",
            size: 14
        },
        bar: {
            shape: "contained", pillStyle: "default", frame: false,
            frameThickness: 0, showBorder: true, showShadow: false,
            contain: true, squished: false, position: "top",
            transparent: false
        },
        dock: { variant: "floating", margin: 8, spacing: 4, position: "bottom" },
        // Fluent de Ryoku usa capas Mica sólidas y contorno de 1 px, sin
        // degradados ni blur obligatorio; la elevación queda en flotantes.
        surfaces: {
            bg: solid("background", 1, "outlineVariant", 0, "fgSurface"),
            popup: solid("surfaceContainer", 1, "outlineVariant", 1, "fgSurface"),
            bar: solid("surface", 1, "outlineVariant", 1, "fgSurface"),
            dock: solid("surface", 1, "outlineVariant", 1, "fgSurface"),
            rail: solid("surfaceContainer", 1, "outlineVariant", 1, "fgSurface"),
            card: solid("surfaceContainer", 1, "outlineVariant", 1, "fgSurface"),
            chip: solid("surfaceContainer", 1, "outlineVariant", 1, "fgSurface"),
            pane: solid("surfaceContainerHigh", 1, "outlineVariant", 1,
                "fgSurface"),
            common: solid("surface", 1, "outlineVariant", 1, "fgSurface"),
            focus: solid("surfaceContainerHigh", 1, "outlineVariant", 1,
                "fgSurface"),
            primary: solid("primary", 1, "primary", 0, "fgPrimary"),
            primaryFocus: solid("primary", 1, "outlineVariant", 1, "fgPrimary"),
            internalbg: solid("surfaceContainer", 1, "outlineVariant", 1,
                "fgSurface")
        }
    }
];

// ── Utilidades puras ───────────────────────────────────────────────────────

function cloneValue(value) {
    if (value === null || typeof value !== "object")
        return value;
    if (Array.isArray(value)) {
        var list = [];
        for (var i = 0; i < value.length; ++i)
            list.push(cloneValue(value[i]));
        return list;
    }
    var out = {};
    var keys = Object.keys(value);
    for (var k = 0; k < keys.length; ++k)
        out[keys[k]] = cloneValue(value[keys[k]]);
    return out;
}

function byteHex(number) {
    var n = Math.round(Number(number));
    if (!isFinite(n))
        n = 0;
    n = Math.max(0, Math.min(255, n));
    var text = n.toString(16);
    return text.length < 2 ? "0" + text : text;
}

function hexFromChannels(r, g, b) {
    function channel(value) {
        var n = Number(value);
        if (!isFinite(n))
            return 0;
        return n <= 1 ? n * 255 : n;
    }
    return "#" + byteHex(channel(r)) + byteHex(channel(g)) + byteHex(channel(b));
}

// Normaliza a #rrggbb. Acepta hex de 3/4/6/8/9 cifras y colores QML con
// componentes {r, g, b}. Si no se reconoce, devuelve el valor de respaldo.
function normalizeColor(value, fallback) {
    if (value === null || value === undefined)
        return fallback || "#000000";

    if (typeof value === "string") {
        var text = value.trim();
        if (text.length === 0)
            return fallback || "#000000";
        var lower = text.toLowerCase();
        if (lower === "white")
            return "#ffffff";
        if (lower === "black")
            return "#000000";
        if (lower === "transparent")
            return "transparent";
        if (text.charAt(0) === "#") {
            var hex = lower.slice(1);
            if (!/^[0-9a-f]+$/.test(hex))
                return fallback || "#000000";
            if (hex.length === 3) {
                return "#" + hex.charAt(0) + hex.charAt(0)
                    + hex.charAt(1) + hex.charAt(1)
                    + hex.charAt(2) + hex.charAt(2);
            }
            if (hex.length === 4) {
                return "#" + hex.charAt(0) + hex.charAt(0)
                    + hex.charAt(1) + hex.charAt(1)
                    + hex.charAt(2) + hex.charAt(2);
            }
            if (hex.length === 6)
                return "#" + hex;
            if (hex.length === 8)
                return "#" + hex.slice(0, 6);
            if (hex.length === 9) {
                // QML puede exportar color como #AARRGGBB.
                return "#" + hex.slice(3);
            }
        }
        return fallback || "#000000";
    }

    if (typeof value === "object") {
        if (value.r !== undefined && value.g !== undefined && value.b !== undefined)
            return hexFromChannels(value.r, value.g, value.b);
    }
    return fallback || "#000000";
}

function isHexColor(value) {
    return typeof value === "string"
        && /^#([0-9a-fA-F]{3,4}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8,9})$/.test(value.trim());
}

function clamp01(value) {
    var n = Number(value);
    if (!isFinite(n))
        return 0;
    if (n < 0)
        return 0;
    if (n > 1)
        return 1;
    return n;
}

function canonicalId(id) {
    if (typeof id !== "string")
        return null;
    var key = id.trim().toLowerCase();
    if (PROFILE_IDS.indexOf(key) >= 0)
        return key;
    if (LEGACY_PROFILE_IDS[key])
        return LEGACY_PROFILE_IDS[key];
    return null;
}

function isValidId(id) {
    return canonicalId(id) !== null;
}

function normalizeId(id) {
    var key = canonicalId(id);
    return key === null ? DEFAULT_PROFILE : key;
}

function rawProfile(id) {
    var key = normalizeId(id);
    for (var i = 0; i < PROFILES.length; ++i) {
        if (PROFILES[i].id === key)
            return PROFILES[i];
    }
    return PROFILES[0];
}

function profileSource(profileOrId) {
    if (typeof profileOrId === "string")
        return rawProfile(profileOrId);
    if (profileOrId && typeof profileOrId === "object" && profileOrId.id)
        return profileOrId;
    return PROFILES[0];
}

function findProfile(id) {
    if (!isValidId(id))
        return null;
    return cloneValue(rawProfile(id));
}

function profile(id) {
    return cloneValue(rawProfile(id));
}

function defaultProfile() {
    return cloneValue(PROFILES[0]);
}

function profiles() {
    var out = [];
    for (var i = 0; i < PROFILES.length; ++i)
        out.push(cloneValue(PROFILES[i]));
    return out;
}

function ids() {
    return PROFILE_IDS.slice();
}

function paletteStyle(profileOrId) {
    var p = profileSource(profileOrId);
    return p.palette ? String(p.palette) : null;
}

function roundnessOf(profileOrId) {
    var p = profileSource(profileOrId);
    var value = Number(p.roundness);
    if (!isFinite(value) || value < 0)
        return 0;
    return Math.round(value);
}

function radiusOf(profileOrId) {
    return roundnessOf(profileOrId);
}

function radiusTopOf(profileOrId) {
    var r = roundnessOf(profileOrId);
    return r === 0 ? 0 : r + 2;
}

// Geometría de esquina: "round" usa el radio del perfil; "cut" dibuja un
// chaflán a 45° (CutRect) de `chamfer` píxeles. Los perfiles anteriores
// conservan "round" con chaflán 0.
function cornersOf(profileOrId) {
    var p = profileSource(profileOrId);
    return p && p.corners === "cut" ? "cut" : "round";
}

function chamferOf(profileOrId) {
    var p = profileSource(profileOrId);
    if (cornersOf(p) !== "cut")
        return 0;
    var value = Number(p.chamfer);
    if (!isFinite(value) || value <= 0)
        return 8;
    return Math.min(64, Math.round(value));
}

// Resuelve un nombre de rol (o un hex) contra la paleta y los overrides del
// perfil. Los overrides del perfil tienen prioridad.
function resolveColor(ref, palette, profileOrId) {
    return resolveColorSeen(ref, palette || {}, profileOrId, []);
}

function resolveColorSeen(ref, palette, profileOrId, seen) {
    if (ref && typeof ref === "object") {
        if (ref.id && typeof ref.id === "string")
            return resolveColorSeen("surface", palette, ref, seen);
        return normalizeColor(ref);
    }
    if (typeof ref === "string" && isHexColor(ref))
        return normalizeColor(ref);

    var key = String(ref === null || ref === undefined ? "" : ref);
    if (key.length === 0)
        return normalizeColor(palette.surface || palette.background, "#141218");

    if (seen.indexOf(key) >= 0)
        return normalizeColor(palette.surface || palette.background, "#141218");

    var overrides = null;
    if (profileOrId && typeof profileOrId === "object" && profileOrId.colors)
        overrides = profileOrId.colors;
    else if (typeof profileOrId === "string" && isValidId(profileOrId)) {
        var p = rawProfile(profileOrId);
        overrides = p.colors;
    }

    if (overrides && overrides[key] !== undefined)
        return normalizeColor(overrides[key], "#000000");
    if (palette && palette[key] !== undefined)
        return normalizeColor(palette[key], "#000000");

    var alias = ROLE_ALIASES[key];
    if (alias && alias !== key) {
        if (isHexColor(alias))
            return normalizeColor(alias);
        seen.push(key);
        return resolveColorSeen(alias, palette, profileOrId, seen);
    }

    if (palette && palette.surface !== undefined)
        return normalizeColor(palette.surface, "#141218");
    return "#141218";
}

// Mezcla dos colores hex (o nombres) en sRGB. `amount` 0 = first, 1 = second.
function mixHexColors(first, second, amount) {
    var a = normalizeColor(first, "#000000");
    var b = normalizeColor(second, "#000000");
    var t = clamp01(amount);
    function channel(hex, index) {
        return parseInt(hex.slice(1 + index * 2, 3 + index * 2), 16) || 0;
    }
    var r = Math.round(channel(a, 0) * (1 - t) + channel(b, 0) * t);
    var g = Math.round(channel(a, 1) * (1 - t) + channel(b, 1) * t);
    var bl = Math.round(channel(a, 2) * (1 - t) + channel(b, 2) * t);
    return "#" + byteHex(r) + byteHex(g) + byteHex(bl);
}

function hexChannels(value) {
    var hex = normalizeColor(value, "#000000").slice(1);
    return [
        parseInt(hex.slice(0, 2), 16) / 255,
        parseInt(hex.slice(2, 4), 16) / 255,
        parseInt(hex.slice(4, 6), 16) / 255
    ];
}

function hslToHex(hue, saturation, lightness) {
    var h = ((hue % 1) + 1) % 1;
    var s = clamp01(saturation);
    var l = clamp01(lightness);
    var r = l;
    var g = l;
    var b = l;
    if (s > 0.0001) {
        var q = l < 0.5 ? l * (1 + s) : l + s - l * s;
        var p = 2 * l - q;
        function channel(t) {
            var v = ((t % 1) + 1) % 1;
            if (v * 6 < 1)
                return p + (q - p) * v * 6;
            if (v * 2 < 1)
                return q;
            if (v * 3 < 2)
                return p + (q - p) * (2 / 3 - v) * 6;
            return p;
        }
        r = channel(h + 1 / 3);
        g = channel(h);
        b = channel(h - 1 / 3);
    }
    return "#" + byteHex(Math.round(r * 255))
        + byteHex(Math.round(g * 255))
        + byteHex(Math.round(b * 255));
}

function hexToHsl(value) {
    var channels = hexChannels(value);
    var r = channels[0];
    var g = channels[1];
    var b = channels[2];
    var max = Math.max(r, g, b);
    var min = Math.min(r, g, b);
    var l = (max + min) / 2;
    var h = 0;
    var s = 0;
    if (max !== min) {
        var d = max - min;
        s = l > 0.5 ? d / (2 - max - min) : d / (max + min);
        if (max === r)
            h = (g - b) / d + (g < b ? 6 : 0);
        else if (max === g)
            h = (b - r) / d + 2;
        else
            h = (r - g) / d + 4;
        h /= 6;
    }
    return { h: h, s: s, l: l };
}

function lightenHex(value, amount) {
    var hsl = hexToHsl(value);
    return hslToHex(hsl.h, hsl.s, clamp01(hsl.l + amount));
}

// Contraste WCAG entre dos colores hex: se usa para que itemColor siempre sea
// legible sobre las superficies de control, también cuando una receta real de
// Ambxst mezcla paradas claras y oscuras o aplica opacidad.
function hexLuminance(hex) {
    var value = normalizeColor(hex, "#000000").slice(1);
    var channels = [
        parseInt(value.slice(0, 2), 16) / 255,
        parseInt(value.slice(2, 4), 16) / 255,
        parseInt(value.slice(4, 6), 16) / 255
    ];
    function linear(channel) {
        return channel <= 0.03928
            ? channel / 12.92
            : Math.pow((channel + 0.055) / 1.055, 2.4);
    }
    return 0.2126 * linear(channels[0])
        + 0.7152 * linear(channels[1])
        + 0.0722 * linear(channels[2]);
}

function contrastRatio(first, second) {
    var a = hexLuminance(first);
    var b = hexLuminance(second);
    var lighter = Math.max(a, b);
    var darker = Math.min(a, b);
    return (lighter + 0.05) / (darker + 0.05);
}

function minimumContrast(color, samples) {
    if (samples.length === 0)
        return 21;
    var worst = 21;
    for (var i = 0; i < samples.length; ++i) {
        var ratio = contrastRatio(color, samples[i]);
        if (ratio < worst)
            worst = ratio;
    }
    return worst;
}

// Elige la tinta de la superficie: respeta el itemColor de la receta si ya
// tiene contraste suficiente (>= 3:1, umbral AA para controles/UI) contra las
// paradas efectivas; si no, prueba roles de tinta de la propia paleta y se
// queda con el de mayor contraste mínimo. No inventa colores: todo sale de la
// paleta resuelta.
function legibleItemColor(preferred, resolvedPalette, kind, stops, halftone, opacity) {
    var samples = [];
    if (kind === "halftone" && halftone) {
        samples.push(halftone.backgroundColor);
        samples.push(halftone.dotColor);
    } else {
        for (var s = 0; s < stops.length; ++s)
            samples.push(stops[s].color);
    }
    if (samples.length === 0)
        samples.push(resolveColor("surface", resolvedPalette, null));
    if (opacity < 0.999) {
        var backdrop = normalizeColor(
            resolvedPalette.background || resolvedPalette.surface, "#000000");
        for (var b = 0; b < samples.length; ++b)
            samples[b] = mixHexColors(backdrop, samples[b], opacity);
    }

    var base = normalizeColor(preferred, "#000000");
    var best = base;
    var bestScore = minimumContrast(base, samples);
    if (bestScore >= 3.0)
        return base;

    var roles = [
        "fgSurface", "overBackground", "fgPrimary", "overPrimary",
        "overWhite", "white", "surface", "surfaceContainerLowest",
        "surfaceContainerHighest", "shadow"
    ];
    var seen = [base];
    for (var r = 0; r < roles.length; ++r) {
        var candidate = resolvedPalette[roles[r]];
        if (!isHexColor(candidate))
            continue;
        var normalized = normalizeColor(candidate, "#000000");
        if (seen.indexOf(normalized) >= 0)
            continue;
        seen.push(normalized);
        var score = minimumContrast(normalized, samples);
        if (score > bestScore + 0.001) {
            best = normalized;
            bestScore = score;
        }
    }
    return best;
}

// Completa la paleta con los roles que usan los presets de Ambxst. Ambxst
// no pinta los roles M3 en crudo: en Colors.qml deriva surface/surfaceBright
// mezclando background con onBackground (10 % / 20 %), y expone además
// over*, surfaceVariant, surfaceTint, *Container y *Fixed. Sin esta capa,
// los halftones de Dotsquared/Manga quedaban del mismo color que el fondo y
// los cristales de Liquid Glass perdían el contraste del cristal.
function resolvePalette(profileOrId, palette) {
    var p = profileSource(profileOrId);
    var base = palette && typeof palette === "object" ? palette : {};
    var overrides = p.colors && typeof p.colors === "object" ? p.colors : {};
    var merged = {};
    var baseKeys = Object.keys(base);
    for (var i = 0; i < baseKeys.length; ++i)
        merged[baseKeys[i]] = base[baseKeys[i]];
    var overrideKeys = Object.keys(overrides);
    for (var j = 0; j < overrideKeys.length; ++j)
        merged[overrideKeys[j]] = overrides[overrideKeys[j]];
    var fixed = overrideKeys.length > 0;

    var out = {};
    var keys = Object.keys(merged);
    for (var k = 0; k < keys.length; ++k)
        out[keys[k]] = resolveColorSeen(keys[k], merged, null, []);

    // Tokens M3 base (aunque la paleta de entrada no los traiga todos).
    for (var t = 0; t < M3_TOKENS.length; ++t) {
        if (out[M3_TOKENS[t]] === undefined)
            out[M3_TOKENS[t]] = resolveColorSeen(M3_TOKENS[t], merged, null, []);
    }

    var background = merged.background !== undefined
        ? normalizeColor(merged.background, out.surface)
        : normalizeColor(out.surface, "#141218");
    var overBackground = merged.overBackground !== undefined
        ? normalizeColor(merged.overBackground, out.fgSurface)
        : normalizeColor(out.fgSurface, "#e6e0e9");

    if (!fixed) {
        // Igual que Ambxst Colors.qml: el fondo de los containers es la base
        // y surface/surfaceBright son ese fondo teñido con la tinta.
        out.background = background;
        out.overBackground = overBackground;
        out.surface = mixHexColors(background, overBackground, 0.10);
        out.surfaceBright = mixHexColors(background, overBackground, 0.20);
        out.surfaceDim = background;
        out.surfaceVariant = mixHexColors(
            out.surfaceContainerHighest || out.surface,
            out.outline || out.outlineVariant || "#49454f", 0.45);
        out.surfaceTint = out.primary;
    } else {
        if (merged.background === undefined)
            out.background = background;
        if (merged.surface === undefined)
            out.surface = mixHexColors(background, overBackground, 0.10);
        if (merged.surfaceBright === undefined)
            out.surfaceBright = mixHexColors(background, overBackground, 0.20);
        if (merged.surfaceDim === undefined)
            out.surfaceDim = background;
        if (merged.surfaceVariant === undefined)
            out.surfaceVariant = mixHexColors(
                out.surfaceContainerHighest || out.surface,
                out.outline || out.outlineVariant || "#49454f", 0.45);
        if (merged.surfaceTint === undefined)
            out.surfaceTint = out.primary;
        if (merged.overBackground === undefined)
            out.overBackground = overBackground;
        if (merged.overSurface === undefined)
            out.overSurface = normalizeColor(out.fgSurface, overBackground);
        if (merged.overSurfaceVariant === undefined)
            out.overSurfaceVariant = normalizeColor(out.fgSurfaceVariant, overBackground);
    }

    function has(role) {
        return merged[role] !== undefined && merged[role] !== null;
    }
    function fill(role, value) {
        if (!has(role))
            out[role] = normalizeColor(value, "#000000");
    }

    var surfaceLowest = out.surfaceContainerLowest || out.surface;
    var primary = out.primary || "#d0bcff";
    var secondary = out.secondary || primary;
    var tertiary = out.tertiary || primary;
    var error = out.error || "#f2b8b5";

    fill("overPrimary", out.fgPrimary || out.overBackground);
    fill("overPrimaryContainer", out.fgSurface || out.overBackground);
    fill("overSecondary", out.fgPrimary || out.overBackground);
    fill("overSecondaryContainer", out.fgSurface || out.overBackground);
    fill("overTertiary", out.fgPrimary || out.overBackground);
    fill("overTertiaryContainer", out.fgSurface || out.overBackground);
    fill("overError", out.fgPrimary || out.overBackground);
    fill("overErrorContainer", out.fgErrorContainer || out.fgSurface || out.overBackground);

    fill("primaryContainer", mixHexColors(background, primary, 0.35));
    fill("secondaryContainer", mixHexColors(background, secondary, 0.30));
    fill("tertiaryContainer", mixHexColors(background, tertiary, 0.30));
    fill("primaryFixed", mixHexColors("#ffffff", primary, 0.30));
    fill("primaryFixedDim", mixHexColors("#ffffff", primary, 0.50));
    fill("secondaryFixed", mixHexColors("#ffffff", secondary, 0.35));
    fill("secondaryFixedDim", mixHexColors("#ffffff", secondary, 0.55));
    fill("tertiaryFixed", mixHexColors("#ffffff", tertiary, 0.35));
    fill("tertiaryFixedDim", mixHexColors("#ffffff", tertiary, 0.55));
    fill("blueContainer", mixHexColors(surfaceLowest, secondary, 0.32));
    fill("greenContainer", mixHexColors(surfaceLowest, secondary, 0.22));
    fill("white", "#ffffff");
    fill("overWhite", out.fgPrimary || "#ffffff");
    fill("overWhiteContainer", out.fgPrimary || out.fgSurface || "#ffffff");

    // Paleta extendida de Ambxst: sus plantillas de matugen mezclan estos
    // tonos con el color fuente y los usan para teñir fondos e iconos.
    var surfaceLight = hexLuminance(out.surfaceContainer || out.surface
        || out.background || "#000000") > 0.5;
    var extended = [
        ["red", 0.985, 1.0, 0.849, 0.979, 0.324, 0.424],
        ["green", 0.380, 0.432, 0.710, 0.399, 0.404, 0.296],
        ["blue", 0.664, 1.0, 0.876, 0.661, 0.253, 0.457],
        ["yellow", 0.218, 0.439, 0.665, 0.217, 0.453, 0.273],
        ["cyan", 0.526, 0.623, 0.698, 0.520, 1.0, 0.231],
        ["magenta", 0.792, 0.714, 0.835, 0.786, 0.249, 0.418]
    ];
    for (var e = 0; e < extended.length; ++e) {
        var entry = extended[e];
        var accent = surfaceLight
            ? hslToHex(entry[4], entry[5], entry[6])
            : hslToHex(entry[1], entry[2], entry[3]);
        var key = entry[0];
        var lightKey = "light" + key.charAt(0).toUpperCase() + key.slice(1);
        fill(key, accent);
        fill(lightKey, lightenHex(out[key] || accent, 0.05));
    }

    // Asegura que el resto de roles extra tengan un valor hex normalizado.
    for (var r = 0; r < EXTRA_ROLES.length; ++r) {
        var role = EXTRA_ROLES[r];
        if (out[role] === undefined)
            out[role] = resolveColorSeen(role, merged, null, []);
    }
    return out;
}

function resolveStops(rawStops, resolvedPalette) {
    var stops = [];
    if (Array.isArray(rawStops)) {
        for (var i = 0; i < rawStops.length; ++i) {
            var entry = rawStops[i];
            if (Array.isArray(entry)) {
                stops.push({
                    color: resolveColor(entry[0], resolvedPalette, null),
                    position: clamp01(entry[1])
                });
            } else if (entry && typeof entry === "object") {
                stops.push({
                    color: resolveColor(entry.color, resolvedPalette, null),
                    position: clamp01(entry.position)
                });
            }
        }
    }
    if (stops.length === 0)
        stops.push({ color: resolveColor("surface", resolvedPalette, null), position: 0 });
    stops.sort(function(a, b) { return a.position - b.position; });
    return stops;
}

function resolveSurfaceWithPalette(p, variant, resolvedPalette) {
    var key = String(variant || "card");
    var raw = p.surfaces && p.surfaces[key]
        ? p.surfaces[key]
        : (p.surfaces && p.surfaces.common
            ? p.surfaces.common
            : solid("surface", 1, "outline", 0));

    var stops = resolveStops(raw.stops, resolvedPalette);
    var kind = SURFACE_KINDS.indexOf(raw.kind) >= 0 ? raw.kind : "solid";
    var opacity = raw.opacity === undefined ? 1 : clamp01(raw.opacity);
    var ht = null;
    if (raw.halftone) {
        ht = {
            dotMin: Number(raw.halftone.dotMin) || 0,
            dotMax: Number(raw.halftone.dotMax) || 0,
            start: Number(raw.halftone.start) || 0,
            end: raw.halftone.end === undefined ? 1 : Number(raw.halftone.end),
            dotColor: resolveColor(raw.halftone.dotColor || "primary", resolvedPalette, null),
            backgroundColor: resolveColor(raw.halftone.backgroundColor || "surface",
                resolvedPalette, null)
        };
    }
    var border = raw.border && typeof raw.border === "object"
        ? raw.border
        : { color: "outline", width: 0 };
    var borderWidth = Number(border.width);
    if (!isFinite(borderWidth) || borderWidth < 0)
        borderWidth = 0;

    return {
        variant: key,
        kind: kind,
        opacity: opacity,
        angle: isFinite(Number(raw.angle)) ? Number(raw.angle) : 0,
        centerX: raw.centerX === undefined ? 0.5 : Number(raw.centerX),
        centerY: raw.centerY === undefined ? 0.5 : Number(raw.centerY),
        stops: stops,
        halftone: ht,
        border: {
            color: resolveColor(border.color || "outline", resolvedPalette, null),
            width: borderWidth
        },
        itemColor: legibleItemColor(
            resolveColor(raw.itemColor || "fgSurface", resolvedPalette, null),
            resolvedPalette, kind, stops, ht, opacity),
        color: stops[0].color
    };
}

function resolveSurface(profileOrId, variant, palette) {
    var p = profileSource(profileOrId);
    var resolved = resolvePalette(p, palette);
    return resolveSurfaceWithPalette(p, variant, resolved);
}

function resolveSurfaces(profileOrId, palette) {
    var p = profileSource(profileOrId);
    var resolved = resolvePalette(p, palette);
    var out = {};
    for (var i = 0; i < SURFACE_VARIANTS.length; ++i) {
        var variant = SURFACE_VARIANTS[i];
        out[variant] = resolveSurfaceWithPalette(p, variant, resolved);
    }
    return out;
}

// Aplica la forma del shell (barra, dock y esquinas) de forma independiente
// al perfil visual y a la paleta. Cada eje admite "auto" para respetar la
// forma propia del perfil; los demás valores la sobrescriben sin tocar el
// resto de la receta (superficies, sombras, tipografía).
function applyShape(profileOrId, shape) {
    var p = cloneValue(profileSource(profileOrId));
    var s = shape && typeof shape === "object" ? shape : {};

    var bar = String(s.bar || "auto");
    if (["lip", "contained", "pill"].indexOf(bar) >= 0)
        p.bar.shape = bar;

    var dock = String(s.dock || "auto");
    if (dock === "island")
        dock = "floating";
    if (["default", "floating", "integrated"].indexOf(dock) >= 0)
        p.dock.variant = dock;

    var corners = String(s.corners || "auto");
    if (corners === "square") {
        p.corners = "round";
        p.roundness = 0;
        p.chamfer = 0;
    } else if (corners === "cut") {
        p.corners = "cut";
        p.roundness = 0;
        p.chamfer = p.chamfer > 0 ? p.chamfer : 8;
    } else if (corners === "round") {
        if (p.corners === "cut") {
            p.corners = "round";
            p.chamfer = 0;
        }
        if (!(p.roundness > 0))
            p.roundness = 16;
    }
    return p;
}

function copyProfile(profileValue) {
    return cloneValue(profileValue);
}

var StyleProfiles = {
    DEFAULT_PROFILE: DEFAULT_PROFILE,
    PROFILE_IDS: PROFILE_IDS,
    SURFACE_VARIANTS: SURFACE_VARIANTS,
    SURFACE_KINDS: SURFACE_KINDS,
    PALETTE_STYLES: PALETTE_STYLES,
    M3_TOKENS: M3_TOKENS,
    PROFILES: PROFILES,
    isValidId: isValidId,
    normalizeId: normalizeId,
    findProfile: findProfile,
    profile: profile,
    defaultProfile: defaultProfile,
    profiles: profiles,
    ids: ids,
    paletteStyle: paletteStyle,
    roundness: roundnessOf,
    radiusOf: radiusOf,
    radiusTopOf: radiusTopOf,
    cornersOf: cornersOf,
    chamferOf: chamferOf,
    normalizeColor: normalizeColor,
    isHexColor: isHexColor,
    resolveColor: resolveColor,
    resolvePalette: resolvePalette,
    resolveSurface: resolveSurface,
    resolveSurfaces: resolveSurfaces,
    applyShape: applyShape,
    copyProfile: copyProfile
};

if (typeof module !== "undefined" && module && module.exports)
    module.exports = StyleProfiles;
