// Escenarios del recolor de iconos del dock.
//
// Carga modules/dock/DockRecolor.js (la misma lógica pura que usa DockApp.qml
// vía QML) y devuelve por stdout un JSON con los planes de mezcla de paleta,
// ajustes y halo para varios estados y paletas (claras y oscuras), además de
// las operaciones de color básicas.

"use strict";

const path = require("node:path");

const repositoryRoot = path.resolve(__dirname, "..", "..");
const modulePath = path.join(
    repositoryRoot,
    "modules",
    "dock",
    "DockRecolor.js",
);
const DockRecolor = require(modulePath);

const hexToObject = (hex) => {
    const parsed = DockRecolor.parseColor(hex);
    // Componentes 0..1 redondeados como los expone una propiedad color de QML.
    return {
        r: parsed.r,
        g: parsed.g,
        b: parsed.b,
        a: parsed.a,
    };
};

const themes = {
    perla: {
        name: "Perla",
        tokens: {
            surface: "#EDEAE4",
            surfaceContainer: "#EDEAE4",
            surfaceContainerHigh: "#E5E1DA",
            surfaceContainerHighest: "#DBD6CD",
            primary: "#6750A4",
            onSurface: "#1C1B19",
            onSurfaceVariant: "#56534D",
            onPrimary: "#FFFFFF",
            iconTint: "#8F7EB7",
            iconTintMuted: "#8F7EB7",
            iconTintHover: "#AA9DC4",
            glowColor: "#6750A4",
            lightSurface: true,
        },
    },
    ghost: {
        name: "Ghost",
        tokens: {
            surface: "#F1F0EC",
            surfaceContainer: "#F1F0EC",
            surfaceContainerHigh: "#EAE8E3",
            surfaceContainerHighest: "#E2E0DA",
            primary: "#4A635D",
            onSurface: "#1C1B19",
            onSurfaceVariant: "#56534D",
            onPrimary: "#FFFFFF",
            iconTint: "#7B9490",
            iconTintMuted: "#7B9490",
            iconTintHover: "#99ABA8",
            glowColor: "#4A635D",
            lightSurface: true,
        },
    },
    mambaNegra: {
        name: "Mamba Negra",
        tokens: {
            surface: "#000000",
            surfaceContainer: "#000000",
            surfaceContainerHigh: "#161616",
            surfaceContainerHighest: "#1E1E1E",
            primary: "#D0BCFF",
            onSurface: "#F2F2F2",
            onSurfaceVariant: "#B8B8B8",
            onPrimary: "#381E72",
            iconTint: "#F2F2F2",
            iconTintMuted: "#B8B8B8",
            iconTintHover: "#F2F2F2",
            glowColor: "#D0BCFF",
            lightSurface: false,
        },
    },
    oled: {
        name: "OLED",
        tokens: {
            surface: "#0F0F0F",
            surfaceContainer: "#0F0F0F",
            surfaceContainerHigh: "#161616",
            surfaceContainerHighest: "#1E1E1E",
            primary: "#D0BCFF",
            onSurface: "#F2F2F2",
            onSurfaceVariant: "#B8B8B8",
            onPrimary: "#381E72",
            iconTint: "#F2F2F2",
            iconTintMuted: "#B8B8B8",
            iconTintHover: "#F2F2F2",
            glowColor: "#D0BCFF",
            lightSurface: false,
        },
    },
    material: {
        name: "Material oscuro",
        tokens: {
            surface: "#211F26",
            surfaceContainer: "#211F26",
            surfaceContainerHigh: "#2B2930",
            surfaceContainerHighest: "#36343B",
            primary: "#D0BCFF",
            onSurface: "#E6E0E9",
            onSurfaceVariant: "#CAC4D0",
            onPrimary: "#381E72",
            iconTint: "#E6E0E9",
            iconTintMuted: "#CAC4D0",
            iconTintHover: "#E6E0E9",
            glowColor: "#D0BCFF",
            lightSurface: false,
        },
    },
};

const states = ["idle", "running", "focused", "hovered", "pressed"];

const plans = {};
const repeatPlans = {};
const disabledPlans = {};
const contrastFromOutput = {};
const haloContrastFromOutput = {};

for (const [themeId, theme] of Object.entries(themes)) {
    plans[themeId] = {};
    repeatPlans[themeId] = {};
    disabledPlans[themeId] = {};
    contrastFromOutput[themeId] = {};
    haloContrastFromOutput[themeId] = {};
    for (const state of states) {
        const first = DockRecolor.plan(state, theme.tokens);
        const second = DockRecolor.plan(state, theme.tokens);
        plans[themeId][state] = first;
        repeatPlans[themeId][state] = second;
        disabledPlans[themeId][state] = DockRecolor.plan(
            state,
            theme.tokens,
            false,
        );
        // Contraste recalculado desde el tinte devuelto y la superficie real.
        contrastFromOutput[themeId][state] = DockRecolor.contrastRatio(
            first.tint,
            theme.tokens.surface,
        );
        haloContrastFromOutput[themeId][state] = DockRecolor.contrastRatio(
            first.haloColor,
            theme.tokens.surface,
        );
    }
}

const perlaTokens = themes.perla.tokens;
const qmlTheme = {};
for (const [key, value] of Object.entries(perlaTokens)) {
    qmlTheme[key] = typeof value === "string" ? hexToObject(value) : value;
}
const qmlObjectPlan = DockRecolor.plan("focused", qmlTheme);
const hexPlan = DockRecolor.plan("focused", perlaTokens);
const explicitEnabledPlan = DockRecolor.plan("focused", perlaTokens, true);
const undefinedEnabledPlan = DockRecolor.plan("focused", perlaTokens, undefined);
const strengthPlans = {
    low: DockRecolor.plan("idle", perlaTokens, true, 0.2),
    mid: DockRecolor.plan("idle", perlaTokens, true, 0.5),
    full: DockRecolor.plan("idle", perlaTokens, true, 1),
    invalid: DockRecolor.plan("idle", perlaTokens, true, "nope"),
    belowRange: DockRecolor.plan("idle", perlaTokens, true, -4),
    aboveRange: DockRecolor.plan("idle", perlaTokens, true, 9),
    normalized: {
        missing: DockRecolor.normalizeStrength(undefined),
        empty: DockRecolor.normalizeStrength(""),
        low: DockRecolor.normalizeStrength(0.01),
        high: DockRecolor.normalizeStrength(9),
        invalid: DockRecolor.normalizeStrength("x"),
        half: DockRecolor.normalizeStrength(0.5),
    },
};

const ensureTarget = 4.5;
const lowContrastTint = "#C8BEE6"; // acento lavado con poco contraste sobre Perla
const ensured = DockRecolor.ensureContrast(
    lowContrastTint,
    perlaTokens.surface,
    ensureTarget,
    perlaTokens.primary,
    perlaTokens.onSurface,
);

const payload = {
    colorMath: {
        parse: {
            hexShort: DockRecolor.parseColor("#abc"),
            hexLong: DockRecolor.parseColor("#112233"),
            hexAlpha: DockRecolor.parseColor("#11223380"),
            rgb: DockRecolor.parseColor("rgb(255, 0, 128)"),
            rgba: DockRecolor.parseColor("rgba(0, 0, 0, 0.5)"),
            qmlObject: DockRecolor.parseColor({ r: 1, g: 0.5, b: 0, a: 1 }),
            byteObject: DockRecolor.parseColor({ r: 255, g: 128, b: 0 }),
            arrayObject: DockRecolor.parseColor([0, 0.5, 1]),
            invalid: DockRecolor.parseColor("no-es-color"),
            empty: DockRecolor.parseColor(""),
        },
        hex: {
            short: DockRecolor.toHex("#abc"),
            black: DockRecolor.toHex("#000000"),
            white: DockRecolor.toHex("#ffffff"),
            mixHalf: DockRecolor.mixColors("#000000", "#ffffff", 0.5),
            mixQuarter: DockRecolor.mixColors("#000000", "#ffffff", 0.25),
            mixClampedHigh: DockRecolor.mixColors("#000000", "#ffffff", 9),
            mixClampedLow: DockRecolor.mixColors("#000000", "#ffffff", -9),
        },
        luminance: {
            black: DockRecolor.relativeLuminance("#000000"),
            white: DockRecolor.relativeLuminance("#ffffff"),
            gray: DockRecolor.relativeLuminance("#808080"),
        },
        contrast: {
            blackWhite: DockRecolor.contrastRatio("#000000", "#ffffff"),
            whiteBlack: DockRecolor.contrastRatio("#ffffff", "#000000"),
            same: DockRecolor.contrastRatio("#123456", "#123456"),
            inputLow: DockRecolor.contrastRatio(
                lowContrastTint,
                perlaTokens.surface,
            ),
            ensured: DockRecolor.toHex(ensured),
            ensuredRatio: DockRecolor.contrastRatio(
                ensured,
                perlaTokens.surface,
            ),
        },
        clamps: {
            low: DockRecolor.clamp(-3, 0, 1),
            high: DockRecolor.clamp(9, 0, 1),
            middle: DockRecolor.clamp(0.4, 0, 1),
            nan: DockRecolor.clamp("x", 0, 1),
            clamp01: DockRecolor.clamp01(2),
            clampSigned: DockRecolor.clampSigned(-2),
        },
    },
    states: {
        strings: {
            idle: DockRecolor.resolveState("idle"),
            running: DockRecolor.resolveState("RUNNING"),
            focused: DockRecolor.resolveState(" focused "),
            hovered: DockRecolor.resolveState("hovered"),
            pressed: DockRecolor.resolveState("pressed"),
            unknown: DockRecolor.resolveState("desconocido"),
            empty: DockRecolor.resolveState(""),
            nullValue: DockRecolor.resolveState(null),
        },
        flags: {
            pressedWins: DockRecolor.resolveState({
                pressed: true,
                hovered: true,
                focused: true,
                running: true,
            }),
            hoverWins: DockRecolor.resolveState({
                hovered: true,
                focused: true,
                running: true,
            }),
            focusedWins: DockRecolor.resolveState({
                focused: true,
                running: true,
            }),
            runningOnly: DockRecolor.resolveState({ running: true }),
            instanceCount: DockRecolor.resolveState({ instanceCount: 2 }),
            idleFlags: DockRecolor.resolveState({}),
            touchPressed: DockRecolor.resolveState({ touchPressed: true }),
            explicitState: DockRecolor.resolveState({ state: "focused" }),
        },
    },
    themes: Object.fromEntries(
        Object.entries(themes).map(([id, theme]) => [id, {
            name: theme.name,
            surface: theme.tokens.surface,
            lightSurface: theme.tokens.lightSurface,
            primary: theme.tokens.primary,
        }]),
    ),
    statesOrder: states,
    plans,
    repeatPlans,
    disabledPlans,
    contrastFromOutput,
    haloContrastFromOutput,
    qmlObjectPlan,
    hexPlan,
    explicitEnabledPlan,
    undefinedEnabledPlan,
    strengthPlans,
    disabledInvalid: DockRecolor.plan("nope", {
        surface: "bad",
        primary: null,
        onSurface: 42,
    }, false),
    oddInputPlan: DockRecolor.plan(
        { pressed: false, hovered: "yes", instanceCount: "nope" },
        {
            surface: { r: "x", g: 0, b: 0 },
            primary: [1, 2],
            iconTint: "rgb(300, -20, 20)",
        },
    ),
    fallbacks: {
        emptyThemeIdle: DockRecolor.plan("idle", {}),
        undefinedThemeRunning: DockRecolor.plan("running", undefined),
        invalidState: DockRecolor.plan("nope", perlaTokens),
        invalidColors: DockRecolor.plan("hovered", {
            surface: "bad",
            primary: null,
            onSurface: 42,
        }),
        missingTokens: DockRecolor.plan("focused", {
            surface: "#EDEAE4",
            primary: "#6750A4",
        }),
    },
};

process.stdout.write(`${JSON.stringify(payload)}\n`);
