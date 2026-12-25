"""Contrato de los perfiles visuales de Caparazón Shell.

Ejecuta theme/StyleProfiles.js con node y comprueba el contrato estático de
ThemeStyle/Theme/StyledSurface. Los siete perfiles Ambxst reproducen las
recetas reales de sus presets (theme/bar/dock) sin copiar código AGPL; los
cuatro perfiles Ryoku separan lenguaje de diseño y paleta. Cada uno debe
conservar una identidad propia de color, textura, forma, tipografía, sombra y
disposición de barra/dock.
"""

from __future__ import annotations

import json
import re
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
STYLE_PROFILES = REPOSITORY_ROOT / "theme" / "StyleProfiles.js"
THEME_STYLE = REPOSITORY_ROOT / "theme" / "ThemeStyle.qml"
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"
QMLDIR = REPOSITORY_ROOT / "theme" / "qmldir"
STYLED_SURFACE = REPOSITORY_ROOT / "components" / "StyledSurface.qml"

EXPECTED_IDS = [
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
    "fluent",
]

AMBYST_IDS = [
    "dotsquared", "frutiger-aero", "frutiger-aqua", "gnome",
    "liquid-glass", "manga", "retro",
]

SURFACE_VARIANTS = [
    "bg", "popup", "bar", "dock", "rail", "card", "chip", "pane", "common",
    "focus", "primary", "primaryFocus", "internalbg",
]

CONTROL_VARIANTS = ["focus", "primary", "primaryFocus", "internalbg"]

HEX_COLOR = re.compile(r"^#[0-9a-fA-F]{6}$")

NODE_SCRIPT = r"""
"use strict";
const S = require(__MODULE__);
const palette = {
    surface: "#141218",
    surfaceContainerLowest: "#0f0d13",
    surfaceContainerLow: "#1d1b20",
    surfaceContainer: "#211f26",
    surfaceContainerHigh: "#2b2930",
    surfaceContainerHighest: "#36343b",
    fgSurface: "#e6e0e9",
    fgSurfaceVariant: "#cac4d0",
    outline: "#938f99",
    outlineVariant: "#49454f",
    primary: "#d0bcff",
    fgPrimary: "#381e72",
    secondary: "#ccc2dc",
    tertiary: "#efb8c8",
    error: "#f2b8b5",
    errorContainer: "#8c1d18",
    fgErrorContainer: "#f9dedc"
};
const lightPalette = {
    surface: "#fdf8f3",
    surfaceContainerLowest: "#ffffff",
    surfaceContainerLow: "#faf3eb",
    surfaceContainer: "#f4ede4",
    surfaceContainerHigh: "#ede5db",
    surfaceContainerHighest: "#e5dcd1",
    fgSurface: "#1e1a16",
    fgSurfaceVariant: "#4d453d",
    outline: "#7f766d",
    outlineVariant: "#d0c5b9",
    primary: "#7a5900",
    fgPrimary: "#ffffff",
    secondary: "#6b5f2d",
    tertiary: "#4a6549",
    error: "#ba1a1a",
    errorContainer: "#ffdad6",
    fgErrorContainer: "#410002"
};

function surfacesWith(id, base) {
    const p = S.profile(S.normalizeId(id));
    return S.resolveSurfaces(p, S.resolvePalette(p, base));
}

const pBefore = JSON.stringify(S.profile("caparazon"));
const sBefore = JSON.stringify(S.resolveSurfaces("caparazon", palette));
const lithicBefore = JSON.stringify(S.profile("lithic"));
const pCopy = S.profile("caparazon");
pCopy.bar.shape = "roto";
pCopy.surfaces.bg.stops[0][0] = "#123456";
const lCopy = S.profile("lithic");
lCopy.corner.button = 99;
lCopy.colors.primary = "#000000";
const sCopy = S.resolveSurfaces("caparazon", palette);
sCopy.bg.stops[0].color = "#123456";
sCopy.bg.border.width = 99;
const listCopy = S.profiles();
listCopy[0].name = "Otro";
listCopy[10].corner.card = 77;
listCopy.push({ id: "falso" });

const profilesBeforeShape = JSON.stringify(S.profiles());
const autoAll = Object.fromEntries(S.ids().map((id) => [
    id, S.applyShape(id, { bar: "auto", dock: "auto", corners: "auto" })
]));
const shapeLiquidCustom = S.applyShape("liquid-glass", {
    bar: "lip", dock: "default", corners: "square"
});
const shapeLiquidCut = S.applyShape("liquid-glass", {
    bar: "contained", dock: "integrated", corners: "cut"
});
const shapeLiquidPill = S.applyShape("liquid-glass", {
    bar: "pill", dock: "floating", corners: "round"
});
const shapeLithicRound = S.applyShape("lithic", { corners: "round" });
const shapeLithicCut = S.applyShape("lithic", { corners: "cut" });
const shapeRetroRound = S.applyShape("retro", { corners: "round" });
const shapeCaparazónAuto = S.applyShape("caparazon", {
    bar: "auto", dock: "auto", corners: "auto"
});
const shapeInvalid = S.applyShape("liquid-glass", {
    bar: "nope", dock: "nope", corners: "nope"
});
const shapeUnknown = S.applyShape("no-existe", { bar: "pill" });
const shapeDots = S.applyShape("dotsquared", {
    bar: "pill", dock: "floating", corners: "auto"
});
const shapeAdwaitaCut = S.applyShape("adwaita", {
    bar: "contained", dock: "floating", corners: "cut"
});

const out = {
    ids: S.ids(),
    defaultId: S.DEFAULT_PROFILE,
    variants: S.SURFACE_VARIANTS,
    profiles: S.profiles().map((p) => ({
        id: p.id,
        name: p.name,
        kanji: p.kanji,
        description: p.description,
        palette: p.palette,
        colors: p.colors,
        roundness: p.roundness,
        corners: p.corners,
        chamfer: p.chamfer,
        screenCorners: p.screenCorners,
        corner: p.corner ? p.corner : null,
        steps: p.steps ? p.steps : null,
        shadows: p.shadows,
        fonts: p.fonts,
        bar: p.bar,
        dock: p.dock,
        rawSurfaces: p.surfaces,
        surfaces: surfacesWith(p.id, palette),
        surfacesLight: surfacesWith(p.id, lightPalette),
        resolvedPalette: S.resolvePalette(p, palette),
        resolvedPaletteLight: S.resolvePalette(p, lightPalette)
    })),
    immutability: {
        profileUnchanged: JSON.stringify(S.profile("caparazon")) === pBefore,
        surfacesUnchanged: JSON.stringify(S.resolveSurfaces("caparazon", palette)) === sBefore,
        lithicUnchanged: JSON.stringify(S.profile("lithic")) === lithicBefore,
        listUnchanged: S.profile("caparazon").name === "Caparazón"
            && S.profiles().length === 12
            && S.profile("lithic").corner.button === 4
    },
    validation: {
        invalidProfileFallback: S.profile("no-existe").id,
        invalidNormalize: S.normalizeId("no-existe"),
        invalidFind: S.findProfile("no-existe"),
        invalidIsValid: S.isValidId("no-existe"),
        emptyIsValid: S.isValidId(""),
        caparazonIsValid: S.isValidId("caparazon"),
        upperNormalize: S.normalizeId("  Caparazón "),
        legacyAmbxstDefault: S.normalizeId("ambxst-default"),
        legacyCaelestiax: S.normalizeId("caelestiax"),
        legacyIsValid: S.isValidId("ambxst-default"),
        radiusCaparazón: S.radiusOf("caparazon"),
        radiusTopCaparazón: S.radiusTopOf("caparazon"),
        radiusRetro: S.radiusOf("retro"),
        radiusTopRetro: S.radiusTopOf("retro"),
        radiusGlass: S.radiusOf("liquid-glass"),
        radiusTopGlass: S.radiusTopOf("liquid-glass"),
        radiusLithic: S.radiusOf("lithic"),
        radiusTopLithic: S.radiusTopOf("lithic"),
        radiusMaterial: S.radiusOf("material"),
        radiusAdwaita: S.radiusOf("adwaita"),
        radiusFluent: S.radiusOf("fluent"),
        legacyLithicNormalize: S.normalizeId("ryoku-lithic"),
        legacyMaterialNormalize: S.normalizeId("ryoku-material"),
        legacyAdwaitaNormalize: S.normalizeId("ryoku-adwaita"),
        legacyFluentNormalize: S.normalizeId("ryoku-fluent"),
        legacyLithicValid: S.isValidId("ryoku-lithic"),
        radiusInvalid: S.radiusOf("texto-invalido"),
        cornersOf: Object.fromEntries(
            S.ids().map((id) => [id, S.cornersOf(id)])),
        chamferOf: Object.fromEntries(
            S.ids().map((id) => [id, S.chamferOf(id)])),
        fallbackSurfaces: (() => {
            const invalid = S.normalizeId("no-existe");
            const profile = S.profile(invalid);
            return S.resolveSurfaces(
                profile,
                S.resolvePalette(profile, palette));
        })(),
        profileRadii: Object.fromEntries(
            S.ids().map((id) => [id, S.radiusOf(id)]))
    },
    colorResolution: {
        override: S.resolveColor("primary", palette, "frutiger-aqua"),
        base: S.resolveColor("primary", palette, "caparazon"),
        cyan: S.resolveColor("cyan", palette, "frutiger-aqua"),
        hex: S.resolveColor("#ABC", palette, "caparazon")
    },
    shape: {
        before: profilesBeforeShape,
        after: JSON.stringify(S.profiles()),
        autoAll,
        custom: shapeLiquidCustom,
        cut: shapeLiquidCut,
        pill: shapeLiquidPill,
        lithicRound: shapeLithicRound,
        lithicCut: shapeLithicCut,
        retroRound: shapeRetroRound,
        caparazonAuto: shapeCaparazónAuto,
        invalid: shapeInvalid,
        unknown: shapeUnknown,
        dots: shapeDots,
        adwaitaCut: shapeAdwaitaCut
    }
};
process.stdout.write(JSON.stringify(out));
"""


def _node_available() -> str:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    return node


def load_profiles_data() -> dict:
    node = _node_available()
    script = NODE_SCRIPT.replace("__MODULE__", json.dumps(str(STYLE_PROFILES)))
    result = subprocess.run(  # noqa: S603
        [node, "-e", script],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


@pytest.fixture(scope="module")
def data() -> dict:
    return load_profiles_data()


def by_id(data: dict) -> dict[str, dict]:
    return {profile["id"]: profile for profile in data["profiles"]}


def all_surface_colors(surface: dict) -> list[str]:
    colors = [stop["color"] for stop in surface["stops"]]
    if surface.get("halftone"):
        colors.append(surface["halftone"]["dotColor"])
        colors.append(surface["halftone"]["backgroundColor"])
    colors.append(surface["border"]["color"])
    colors.append(surface["itemColor"])
    return colors


def raw_surface(profile: dict, variant: str) -> dict:
    return profile["rawSurfaces"][variant]


def luminance(hex_color: str) -> float:
    value = hex_color.lstrip("#")
    channels = [int(value[index:index + 2], 16) / 255.0 for index in (0, 2, 4)]

    def linear(channel: float) -> float:
        if channel <= 0.03928:
            return channel / 12.92
        return ((channel + 0.055) / 1.055) ** 2.4

    r, g, b = (linear(channel) for channel in channels)
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(foreground: str, background: str) -> float:
    first = luminance(foreground)
    second = luminance(background)
    lighter, darker = max(first, second), min(first, second)
    return (lighter + 0.05) / (darker + 0.05)


def mix_hex(first: str, second: str, amount: float) -> str:
    a = [int(first[index:index + 2], 16) for index in (1, 3, 5)]
    b = [int(second[index:index + 2], 16) for index in (1, 3, 5)]
    return "#" + "".join(
        f"{round(a[i] * (1 - amount) + b[i] * amount):02x}" for i in range(3)
    )


def effective_samples(surface: dict, resolved_palette: dict) -> list[str]:
    if surface["kind"] == "halftone":
        colors = [
            surface["halftone"]["backgroundColor"],
            surface["halftone"]["dotColor"],
        ]
    else:
        colors = sorted({stop["color"] for stop in surface["stops"]})
    opacity = surface["opacity"]
    if opacity < 0.999:
        backdrop = resolved_palette.get(
            "background", resolved_palette["surface"]
        )
        colors = [mix_hex(backdrop, color, opacity) for color in colors]
    return colors


def test_the_twelve_profiles_exist_with_unique_ids(data: dict) -> None:
    assert data["ids"] == EXPECTED_IDS
    assert [profile["id"] for profile in data["profiles"]] == EXPECTED_IDS
    assert data["defaultId"] == "caparazon"
    assert len(set(profile["id"] for profile in data["profiles"])) == 12


def test_every_profile_has_metadata_and_shape_tokens(data: dict) -> None:
    allowed_palettes = {None, "material", "oled", "perla", "ghost", "mamba-negra"}
    allowed_bar_shapes = {"lip", "contained", "pill"}
    allowed_pill_styles = {"default", "squished"}
    allowed_positions = {"top", "bottom", "left", "right"}
    allowed_docks = {"default", "floating", "integrated"}
    allowed_roundness = {0, 8, 12, 14, 16, 20, 24}
    allowed_corners = {"round", "cut"}

    for profile in data["profiles"]:
        pid = profile["id"]
        assert profile["name"].strip()
        assert profile["kanji"].strip()
        assert profile["description"].strip()
        assert len(profile["description"]) >= 30, pid
        assert profile["palette"] in allowed_palettes
        assert profile["roundness"] in allowed_roundness
        assert profile["corners"] in allowed_corners
        assert isinstance(profile["chamfer"], int)
        assert profile["chamfer"] >= 0
        if profile["corners"] == "cut":
            assert profile["chamfer"] > 0
            assert profile["roundness"] == 0
        else:
            assert profile["chamfer"] == 0
        assert isinstance(profile["screenCorners"], bool)
        if profile["roundness"] == 0 or profile["corners"] == "cut":
            assert profile["screenCorners"] is False, pid
        assert profile["fonts"]["kind"] in {"sans", "condensed", "mono"}
        assert profile["fonts"]["family"].strip()
        assert profile["fonts"]["serif"].strip()
        assert profile["fonts"]["jp"].strip()
        assert profile["fonts"]["mono"].strip()
        assert isinstance(profile["fonts"]["size"], int)
        assert profile["fonts"]["size"] >= 10
        assert profile["bar"]["shape"] in allowed_bar_shapes
        assert profile["bar"]["pillStyle"] in allowed_pill_styles
        assert profile["bar"]["squished"] == (
            profile["bar"]["pillStyle"] == "squished"
        )
        assert profile["bar"]["position"] in allowed_positions
        assert profile["dock"]["variant"] in allowed_docks
        assert profile["dock"]["position"] in allowed_positions
        assert isinstance(profile["bar"]["contain"], bool)
        assert isinstance(profile["bar"]["frame"], bool)
        assert isinstance(profile["bar"]["showBorder"], bool)
        assert isinstance(profile["bar"]["showShadow"], bool)
        assert isinstance(profile["bar"]["transparent"], bool)
        assert isinstance(profile["bar"]["frameThickness"], (int, float))
        assert profile["bar"]["frameThickness"] >= 0
        assert isinstance(profile["dock"]["margin"], (int, float))
        assert profile["dock"]["margin"] >= 0
        assert isinstance(profile["dock"]["spacing"], (int, float))
        assert profile["dock"]["spacing"] >= 0
        assert 0 <= profile["shadows"]["opacity"] <= 1
        assert 0 <= profile["shadows"]["blur"] <= 1
        assert isinstance(profile["shadows"]["offsetX"], (int, float))
        assert isinstance(profile["shadows"]["offsetY"], (int, float))
        assert HEX_COLOR.match(profile["shadows"]["color"])
        if profile.get("colors"):
            for role, value in profile["colors"].items():
                assert HEX_COLOR.match(value), f"{pid}: {role}={value}"
        if profile["corner"] is not None:
            assert isinstance(profile["corner"], dict)
            assert profile["corner"], pid
            for part, value in profile["corner"].items():
                assert isinstance(part, str) and part
                assert isinstance(value, (int, float))
                assert value >= 0
        if profile["steps"] is not None:
            assert isinstance(profile["steps"], list)
            assert len(profile["steps"]) >= 2
            maxima = [entry[0] for entry in profile["steps"]]
            assert maxima == sorted(maxima)
            assert maxima[-1] >= 99
            assert all(len(entry) == 2 and entry[1] >= 0
                       for entry in profile["steps"])

    assert by_id(data)["caparazon"]["kanji"] == "猫"


@pytest.mark.parametrize("variant", SURFACE_VARIANTS)
def test_every_profile_resolves_every_surface(data: dict, variant: str) -> None:
    allowed_kinds = {"solid", "linear", "radial", "halftone"}
    for profile in data["profiles"]:
        for palette_key in ("surfaces", "surfacesLight"):
            surface = profile[palette_key][variant]
            assert surface["variant"] == variant
            assert surface["kind"] in allowed_kinds
            assert 0 <= surface["opacity"] <= 1
            assert surface["stops"], f"{profile['id']}.{variant} sin paradas"
            for color in all_surface_colors(surface):
                assert HEX_COLOR.match(color), (
                    f"{profile['id']}.{variant}: color inválido {color}"
                )
            if surface["kind"] == "halftone":
                halftone = surface["halftone"]
                assert halftone is not None
                assert HEX_COLOR.match(halftone["dotColor"])
                assert HEX_COLOR.match(halftone["backgroundColor"])
                assert halftone["dotMax"] >= 0
            assert surface["border"]["width"] >= 0
            # El radial de Ambxst trabaja en coordenadas normalizadas; el
            # centro debe seguir dentro del lienzo.
            if surface["kind"] == "radial":
                assert 0 <= surface["centerX"] <= 1
                assert 0 <= surface["centerY"] <= 1


def test_surface_recipes_use_only_palette_roles(data: dict) -> None:
    """Las recetas no inventan hex: citan roles resueltos por la paleta."""
    for profile in data["profiles"]:
        resolved_palette = profile["resolvedPalette"]
        for variant in SURFACE_VARIANTS:
            raw = raw_surface(profile, variant)
            refs: list[str] = []
            for entry in raw["stops"]:
                color = entry[0] if isinstance(entry, list) else entry["color"]
                refs.append(color)
            refs.append(raw["border"]["color"])
            refs.append(raw["itemColor"])
            if raw.get("halftone"):
                refs.append(raw["halftone"]["dotColor"])
                refs.append(raw["halftone"]["backgroundColor"])
            for ref in refs:
                assert isinstance(ref, str) and ref, (
                    f"{profile['id']}.{variant}: rol vacío"
                )
                assert not ref.startswith("#"), (
                    f"{profile['id']}.{variant}: hex literal {ref} fuera de paleta"
                )
                assert ref in resolved_palette, (
                    f"{profile['id']}.{variant}: rol desconocido {ref}"
                )


def test_item_colors_have_readable_contrast_on_every_surface(data: dict) -> None:
    """itemColor mantiene al menos 3:1 (AA de controles) en todos los fondos.

    Se evalúan las paradas efectivas de cada degradado/sólido o el fondo y
    puntos del halftone, componiendo la opacidad sobre el fondo de la paleta
    resuelta. Los controles (focus/primary/primaryFocus/internalbg) quedan
    cubiertos por esta misma regla, sin excepciones.
    """
    for profile in data["profiles"]:
        for palette_key, surface_key in (
            ("resolvedPalette", "surfaces"),
            ("resolvedPaletteLight", "surfacesLight"),
        ):
            resolved_palette = profile[palette_key]
            for variant in SURFACE_VARIANTS:
                surface = profile[surface_key][variant]
                assert HEX_COLOR.match(surface["itemColor"])
                samples = effective_samples(surface, resolved_palette)
                assert samples
                minimum = min(
                    contrast(surface["itemColor"], sample)
                    for sample in samples
                )
                assert minimum >= 3.0, (
                    f"{profile['id']}.{variant}: itemColor "
                    f"{surface['itemColor']} sobre {samples} = {minimum:.2f}"
                )


def test_caparazon_keeps_the_classic_theme(data: dict) -> None:
    caparazon = by_id(data)["caparazon"]
    assert caparazon["palette"] is None
    assert caparazon["colors"] is None
    assert caparazon["roundness"] == 16
    assert caparazon["corners"] == "round"
    assert caparazon["chamfer"] == 0
    assert caparazon["screenCorners"] is False
    assert caparazon["corner"] is None
    assert caparazon["steps"] is None
    assert caparazon["shadows"] == {
        "opacity": 0.30, "blur": 0.45, "offsetX": 0, "offsetY": 2,
        "color": "#000000"
    }
    assert caparazon["fonts"]["family"] == "Noto Sans Display"
    assert caparazon["fonts"]["serif"] == "Noto Serif"
    assert caparazon["fonts"]["jp"] == "Noto Sans CJK JP"
    assert caparazon["fonts"]["mono"] == "Noto Sans Mono"
    assert caparazon["bar"]["shape"] == "lip"
    assert caparazon["bar"]["pillStyle"] == "default"
    assert caparazon["bar"]["contain"] is False
    assert caparazon["bar"]["frame"] is False
    assert caparazon["bar"]["transparent"] is False
    assert caparazon["bar"]["showShadow"] is True
    assert caparazon["dock"]["variant"] == "default"
    assert all(s["kind"] == "solid" for s in caparazon["rawSurfaces"].values())
    # Base canónica del Caparazón original: hover/interior = chipHover
    # (surfaceContainerHighest) y las tarjetas popup llevan borde de 1 px.
    assert caparazon["surfaces"]["focus"]["stops"][0]["color"].lower() == "#36343b"
    assert caparazon["surfaces"]["internalbg"]["stops"][0]["color"].lower() == "#36343b"
    assert caparazon["surfaces"]["popup"]["border"]["width"] == 1
    assert caparazon["surfaces"]["bar"]["border"]["width"] == 0
    assert data["validation"]["radiusCaparazón"] == 16
    assert data["validation"]["radiusTopCaparazón"] == 18


def test_dotsquared_follows_ambxst_preset_recipes(data: dict) -> None:
    profile = by_id(data)["dotsquared"]
    assert profile["palette"] == "material"
    assert profile["colors"] is None
    assert profile["roundness"] == 0
    assert profile["screenCorners"] is False
    assert profile["shadows"] == {
        "opacity": 0.5, "blur": 0, "offsetX": 1, "offsetY": 1,
        "color": "#000000"
    }
    assert profile["fonts"]["kind"] == "mono"
    assert profile["fonts"]["family"] == "Terminus"
    assert profile["bar"]["shape"] == "pill"
    assert profile["bar"]["pillStyle"] == "squished"
    assert profile["bar"]["squished"] is True
    assert profile["bar"]["frame"] is False
    assert profile["bar"]["showShadow"] is True
    assert profile["bar"]["transparent"] is True
    assert profile["bar"]["position"] == "top"
    assert profile["dock"] == {
        "variant": "floating", "margin": 4, "spacing": 4, "position": "left"
    }
    assert raw_surface(profile, "bar") == raw_surface(profile, "bg")
    assert raw_surface(profile, "dock") == raw_surface(profile, "bg")
    assert raw_surface(profile, "chip") == raw_surface(profile, "bg")
    # srBg / srPopup / srInternalBg / srFocus / srCommon: halftone exacto.
    bg = raw_surface(profile, "bg")
    assert bg["kind"] == "halftone"
    assert bg["halftone"]["dotMin"] == pytest.approx(2.040334302325581)
    assert bg["halftone"]["dotMax"] == 2
    assert bg["halftone"]["dotColor"] == "background"
    assert bg["halftone"]["backgroundColor"] == "surface"
    assert bg["border"] == {"color": "surfaceVariant", "width": 1}
    popup = raw_surface(profile, "popup")
    assert popup["halftone"]["dotMin"] == pytest.approx(2.0494186046511627)
    assert popup["halftone"]["dotMax"] == pytest.approx(2.0100532945736433)
    assert popup["halftone"]["dotColor"] == "surfaceDim"
    assert popup["halftone"]["backgroundColor"] == "surfaceBright"
    assert raw_surface(profile, "rail")["kind"] == "linear"
    assert raw_surface(profile, "pane")["kind"] == "linear"
    assert raw_surface(profile, "card")["kind"] == "halftone"
    assert raw_surface(profile, "card")["halftone"]["dotMin"] == pytest.approx(
        2.003391472868217
    )
    focus = raw_surface(profile, "focus")
    assert focus["kind"] == "halftone"
    assert focus["halftone"]["dotColor"] == "surface"
    assert focus["halftone"]["backgroundColor"] == "surfaceBright"
    assert focus["border"] == {"color": "surfaceTint", "width": 1}
    primary = raw_surface(profile, "primary")
    assert primary["kind"] == "linear"
    assert primary["stops"] == [["primary", 0]]
    assert primary["border"] == {"color": "overPrimaryContainer", "width": 1}
    assert raw_surface(profile, "primaryFocus")["stops"] == [
        ["overPrimaryContainer", 0]
    ]
    internal = raw_surface(profile, "internalbg")
    assert internal["kind"] == "halftone"
    assert internal["halftone"]["dotMin"] == pytest.approx(1.9670542635658914)
    assert internal["halftone"]["dotColor"] == "surface"
    assert internal["halftone"]["backgroundColor"] == "background"
    # La trama es visible con paletas oscuras y claras.
    for palette_key in ("surfaces", "surfacesLight"):
        ht = profile[palette_key]["bg"]["halftone"]
        assert ht["dotColor"].lower() != ht["backgroundColor"].lower()
    assert data["validation"]["radiusRetro"] == 0
    assert data["validation"]["radiusTopRetro"] == 0


def test_frutiger_aero_follows_ambxst_preset_recipes(data: dict) -> None:
    profile = by_id(data)["frutiger-aero"]
    assert profile["palette"] is None
    assert profile["colors"] is not None
    assert profile["colors"]["background"].lower() == "#e8f6ff"
    assert profile["colors"]["blueContainer"].lower() == "#b9e4ff"
    assert profile["colors"]["greenContainer"].lower() == "#c7f2e2"
    assert profile["roundness"] == 16
    assert profile["screenCorners"] is True
    assert profile["shadows"]["opacity"] == pytest.approx(0.25)
    assert profile["shadows"]["blur"] == 1
    assert profile["bar"]["shape"] == "pill"
    assert profile["bar"]["frame"] is False
    assert profile["bar"]["frameThickness"] == 6
    assert profile["bar"]["showBorder"] is False
    assert profile["bar"]["showShadow"] is True
    assert profile["bar"]["transparent"] is True
    assert profile["dock"] == {
        "variant": "floating", "margin": 4, "spacing": 4, "position": "bottom"
    }
    # srBg / srPopup / srInternalBg: radial azul-verde desde (0.5, 0).
    bg = raw_surface(profile, "bg")
    assert bg["kind"] == "radial"
    assert bg["opacity"] == pytest.approx(0.8)
    assert bg["centerX"] == pytest.approx(0.5)
    assert bg["centerY"] == 0
    assert bg["stops"] == [
        ["blueContainer", 0], ["surfaceContainerLowest", 0.5],
        ["blueContainer", 0.501], ["greenContainer", 1],
    ]
    assert bg["border"] == {"color": "surfaceBright", "width": 0}
    popup = raw_surface(profile, "popup")
    assert popup["kind"] == "radial"
    assert popup["stops"] == [
        ["blueContainer", 0], ["surfaceContainerLowest", 0.5],
        ["surface", 0.501], ["greenContainer", 1],
    ]
    assert popup["border"] == {"color": "surfaceBright", "width": 2}
    assert raw_surface(profile, "bar") == bg
    assert raw_surface(profile, "dock") == bg
    assert raw_surface(profile, "chip") == bg
    internal = raw_surface(profile, "internalbg")
    assert internal["kind"] == "radial"
    assert internal["border"] == {"color": "surfaceBright", "width": 2}
    rail = raw_surface(profile, "rail")
    assert rail["kind"] == "radial"
    assert rail["opacity"] == pytest.approx(0.7)
    assert rail["stops"] == [
        ["surface", 0], ["surfaceContainerLowest", 0.5],
        ["surface", 0.501], ["background", 1],
    ]
    assert rail["border"] == {"color": "surfaceBright", "width": 2}
    assert raw_surface(profile, "pane") == rail
    card = raw_surface(profile, "card")
    assert card["kind"] == "linear"
    assert card["opacity"] == pytest.approx(0.7)
    assert card["stops"] == [["surface", 0], ["surfaceContainerLowest", 1]]
    assert card["border"] == {"color": "secondaryFixed", "width": 2}
    assert raw_surface(profile, "common") == card
    focus = raw_surface(profile, "focus")
    assert focus["kind"] == "radial"
    assert focus["opacity"] == pytest.approx(0.5)
    assert focus["stops"] == [
        ["surfaceBright", 0], ["surfaceBright", 0.501],
        ["surfaceContainerLowest", 0.5], ["surfaceContainerLowest", 1],
    ]
    assert focus["border"] == {"color": "surfaceContainerLowest", "width": 2}
    primary = raw_surface(profile, "primary")
    assert primary["kind"] == "radial"
    assert primary["opacity"] == pytest.approx(0.8)
    assert primary["centerY"] == pytest.approx(0.02842531922043011)
    assert primary["stops"][0] == ["primaryFixedDim", 0]
    assert primary["stops"][-1] == ["primaryFixedDim", 1]
    assert primary["border"] == {"color": "primaryFixed", "width": 2}
    primary_focus = raw_surface(profile, "primaryFocus")
    assert primary_focus["kind"] == "radial"
    assert primary_focus["opacity"] == pytest.approx(0.5)
    assert primary_focus["border"] == {"color": "primaryFixed", "width": 2}
    # Colores fijos: no depende de la paleta activa.
    assert profile["surfaces"] == profile["surfacesLight"]


def test_frutiger_aqua_follows_ambxst_preset_recipes(data: dict) -> None:
    profile = by_id(data)["frutiger-aqua"]
    assert profile["palette"] is None
    assert profile["colors"] is not None
    values = {value.lower() for value in profile["colors"].values()}
    for expected in ("#99d0fc", "#1686d1", "#0d75bc", "#128adb",
                     "#1a548b", "#769cdb"):
        assert expected in values
    assert profile["roundness"] == 16
    assert profile["screenCorners"] is True
    assert profile["shadows"]["opacity"] == 0
    assert profile["bar"]["shape"] == "pill"
    assert profile["bar"]["frame"] is False
    assert profile["bar"]["showBorder"] is False
    assert profile["bar"]["showShadow"] is False
    assert profile["bar"]["position"] == "bottom"
    assert profile["bar"]["transparent"] is False
    assert profile["dock"] == {
        "variant": "integrated", "margin": 4, "spacing": 4, "position": "bottom"
    }
    bar = profile["surfaces"]["bar"]
    assert bar["kind"] == "radial"
    assert bar["opacity"] == pytest.approx(0.81)
    assert bar["centerX"] == pytest.approx(0.5240780409946236)
    assert bar["centerY"] == 0
    assert [stop["color"].lower() for stop in bar["stops"]] == [
        "#769cdb", "#769cdb", "#1a548b", "#1a548b"
    ]
    assert bar["border"] == {"color": "#99d0fc", "width": 0}
    bg = raw_surface(profile, "bg")
    assert bg["kind"] == "linear"
    assert bg["opacity"] == pytest.approx(0.81)
    assert bg["border"] == {"color": "outline", "width": 2}
    assert profile["surfaces"]["bg"]["border"]["color"].lower() == "#4da1da"
    popup = raw_surface(profile, "popup")
    assert popup["opacity"] == pytest.approx(0.9)
    assert popup["border"] == {"color": "outline", "width": 2}
    assert profile["surfaces"]["popup"]["border"]["color"].lower() == "#4da1da"
    assert raw_surface(profile, "dock") == bg
    assert raw_surface(profile, "chip") == bg
    assert raw_surface(profile, "rail")["kind"] == "radial"
    assert raw_surface(profile, "pane")["kind"] == "radial"
    assert raw_surface(profile, "card")["kind"] == "linear"
    assert raw_surface(profile, "common")["kind"] == "linear"
    focus = raw_surface(profile, "focus")
    assert focus["kind"] == "linear"
    assert focus["opacity"] == pytest.approx(0.8)
    assert focus["border"] == {"color": "aquaFocusBorder", "width": 2}
    assert profile["surfaces"]["focus"]["border"]["color"].lower() == "#273192"
    resolved_focus = profile["surfaces"]["focus"]
    assert [stop["color"].lower() for stop in resolved_focus["stops"]] == [
        "#324cc8", "#182183", "#050c2d", "#090a3b"
    ]
    primary = raw_surface(profile, "primary")
    assert primary["kind"] == "radial"
    assert primary["centerY"] == pytest.approx(0.02842531922043011)
    assert primary["border"] == {"color": "primaryFixed", "width": 2}
    primary_focus = raw_surface(profile, "primaryFocus")
    assert primary_focus["kind"] == "radial"
    assert primary_focus["opacity"] == pytest.approx(0.5)
    assert primary_focus["border"] == {"color": "primaryFixed", "width": 2}
    internal = raw_surface(profile, "internalbg")
    assert internal["kind"] == "radial"
    assert internal["opacity"] == pytest.approx(0.8)
    assert internal["border"] == {"color": "outline", "width": 2}
    assert profile["surfaces"]["internalbg"]["border"]["color"].lower() == (
        "#4da1da"
    )
    pane_border = profile["surfaces"]["pane"]["border"]["color"]
    assert pane_border.lower() == profile["colors"]["cyan"].lower()
    assert data["colorResolution"]["override"].lower() == "#99d0fc"
    assert data["colorResolution"]["cyan"].lower() == "#7fe7f5"


def test_gnome_follows_ambxst_preset_recipes(data: dict) -> None:
    profile = by_id(data)["gnome"]
    assert profile["palette"] is None
    assert profile["colors"] is not None
    assert profile["colors"]["background"].lower() == "#000000"
    assert profile["colors"]["primary"].lower() == "#3584e4"
    assert profile["roundness"] == 16
    assert profile["screenCorners"] is True
    assert profile["shadows"] == {
        "opacity": 0.5, "blur": 1, "offsetX": 0, "offsetY": 0,
        "color": "#000000"
    }
    assert all(
        surface["kind"] == "solid"
        for surface in profile["surfaces"].values()
    )
    assert profile["bar"]["shape"] == "contained"
    assert profile["bar"]["frame"] is True
    assert profile["bar"]["frameThickness"] == 0
    assert profile["bar"]["contain"] is True
    assert profile["bar"]["showBorder"] is False
    assert profile["bar"]["showShadow"] is True
    assert profile["bar"]["position"] == "top"
    assert profile["bar"]["transparent"] is False
    assert profile["dock"] == {
        "variant": "floating", "margin": 4, "spacing": 4, "position": "bottom"
    }
    # Sólo srPopup lleva borde (surfaceBright, 2 px).
    assert raw_surface(profile, "popup")["border"] == {
        "color": "surfaceBright", "width": 2
    }
    for variant in SURFACE_VARIANTS:
        if variant == "popup":
            continue
        assert raw_surface(profile, variant)["border"]["width"] == 0, variant
    assert profile["surfaces"]["bar"]["border"]["width"] == 0
    assert profile["surfaces"]["popup"]["border"]["width"] == 2
    assert profile["surfaces"]["primary"]["stops"][0]["color"].lower() == "#3584e4"
    assert profile["surfaces"]["primaryFocus"]["stops"][0]["color"].lower() == (
        "#1b4b7a"
    )
    assert profile["surfaces"] == profile["surfacesLight"]


def test_liquid_glass_follows_ambxst_preset_recipes(data: dict) -> None:
    profile = by_id(data)["liquid-glass"]
    assert profile["palette"] == "oled"
    assert profile["colors"] is None
    assert profile["roundness"] == 14
    assert profile["screenCorners"] is True
    assert data["validation"]["radiusGlass"] == 14
    assert data["validation"]["radiusTopGlass"] == 16
    assert profile["shadows"]["opacity"] == pytest.approx(0.5)
    assert profile["shadows"]["blur"] == 1
    assert profile["bar"]["shape"] == "pill"
    assert profile["bar"]["frame"] is False
    assert profile["bar"]["showBorder"] is False
    assert profile["bar"]["showShadow"] is True
    assert profile["bar"]["transparent"] is True
    assert profile["bar"]["contain"] is True  # containBar del preset; sin frame no contiene
    assert profile["dock"] == {
        "variant": "floating", "margin": 4, "spacing": 4, "position": "bottom"
    }
    kinds = {surface["kind"] for surface in profile["surfaces"].values()}
    assert kinds == {"linear", "radial"}
    bg = raw_surface(profile, "bg")
    assert bg["kind"] == "radial"
    assert bg["opacity"] == pytest.approx(0.3)
    assert bg["centerX"] == pytest.approx(0.401377688172043)
    assert bg["centerY"] == pytest.approx(0.3990255376344086)
    assert bg["stops"] == [["background", 0.25], ["overBackground", 0.75]]
    assert bg["border"] == {"color": "surfaceVariant", "width": 0}
    assert raw_surface(profile, "bar") == bg
    assert raw_surface(profile, "dock") == bg
    assert raw_surface(profile, "chip") == bg
    popup = raw_surface(profile, "popup")
    assert popup["kind"] == "linear"
    assert popup["opacity"] == pytest.approx(0.3)
    assert popup["stops"] == [["background", 0], ["overSurfaceVariant", 1]]
    assert popup["border"] == {"color": "surfaceVariant", "width": 1}
    focus = raw_surface(profile, "focus")
    assert focus["kind"] == "radial"
    assert focus["opacity"] == pytest.approx(0.5)
    assert focus["stops"] == [["surfaceBright", 0], ["overSurfaceVariant", 1]]
    primary = raw_surface(profile, "primary")
    assert primary["kind"] == "radial"
    assert primary["opacity"] == pytest.approx(0.5)
    assert primary["centerX"] == pytest.approx(0.6005124327956989)
    assert primary["centerY"] == pytest.approx(0.6032006048387096)
    assert primary["stops"] == [["primary", 0.25], ["overBackground", 0.75]]
    assert primary["border"] == {"color": "primary", "width": 0}
    primary_focus = raw_surface(profile, "primaryFocus")
    assert primary_focus["kind"] == "radial"
    assert primary_focus["opacity"] == pytest.approx(0.7)
    assert primary_focus["centerX"] == pytest.approx(0.40072664650537637)
    assert primary_focus["centerY"] == pytest.approx(0.4031628024193548)
    assert primary_focus["stops"] == [
        ["overPrimaryContainer", 0.25], ["overBackground", 0.75]
    ]
    internal = raw_surface(profile, "internalbg")
    assert internal["kind"] == "radial"
    assert internal["opacity"] == pytest.approx(0.2)
    assert internal["stops"] == [["background", 0], ["overSurfaceVariant", 1]]
    # Sigue una paleta dinámica: oscura y clara producen cristales distintos.
    assert profile["surfaces"] != profile["surfacesLight"]


def test_manga_follows_ambxst_preset_recipes(data: dict) -> None:
    profile = by_id(data)["manga"]
    assert profile["palette"] is None
    assert profile["colors"] is not None
    assert profile["colors"]["background"].lower() == "#ffffff"
    assert profile["colors"]["primary"].lower() == "#d7263d"
    assert profile["roundness"] == 16
    assert profile["screenCorners"] is True
    assert profile["shadows"] == {
        "opacity": 0.5, "blur": 1, "offsetX": 0, "offsetY": 0,
        "color": "#000000"
    }
    assert profile["bar"]["shape"] == "contained"
    assert profile["bar"]["frame"] is True
    assert profile["bar"]["frameThickness"] == 8
    assert profile["bar"]["contain"] is False
    assert profile["bar"]["showBorder"] is False
    assert profile["bar"]["showShadow"] is True
    assert profile["bar"]["transparent"] is True
    assert profile["bar"]["position"] == "top"
    assert profile["dock"] == {
        "variant": "default", "margin": 4, "spacing": 4, "position": "bottom"
    }
    # El preset Manga es halftone en todas las superficies.
    assert all(
        surface["kind"] == "halftone"
        for surface in profile["surfaces"].values()
    )
    bg = raw_surface(profile, "bg")
    assert bg["halftone"] == {
        "dotMin": 0, "dotMax": 2, "start": 0, "end": 1,
        "dotColor": "background", "backgroundColor": "surface"
    }
    assert bg["border"] == {"color": "surfaceBright", "width": 0}
    assert raw_surface(profile, "bar") == bg
    assert raw_surface(profile, "dock") == bg
    popup = raw_surface(profile, "popup")
    assert popup["halftone"]["dotColor"] == "surface"
    assert popup["halftone"]["backgroundColor"] == "background"
    focus = raw_surface(profile, "focus")
    assert focus["halftone"]["dotColor"] == "surfaceVariant"
    assert focus["halftone"]["backgroundColor"] == "surfaceContainerLowest"
    primary = raw_surface(profile, "primary")
    assert primary["halftone"]["dotColor"] == "primaryFixed"
    assert primary["halftone"]["backgroundColor"] == "primary"
    primary_focus = raw_surface(profile, "primaryFocus")
    assert primary_focus["halftone"]["dotColor"] == "primary"
    assert primary_focus["halftone"]["backgroundColor"] == "primaryFixed"
    assert primary_focus["halftone"]["dotMax"] == pytest.approx(
        1.9963942307692308
    )
    internal = raw_surface(profile, "internalbg")
    assert internal["halftone"]["dotColor"] == "background"
    assert internal["halftone"]["backgroundColor"] == "surface"
    # Color fijo: no depende de la paleta activa.
    assert profile["surfaces"] == profile["surfacesLight"]
    assert profile["surfaces"]["primary"]["itemColor"].lower() == "#000000"


def test_retro_follows_ambxst_preset_recipes(data: dict) -> None:
    profile = by_id(data)["retro"]
    assert profile["palette"] is None
    assert profile["colors"] is not None
    assert profile["colors"]["background"].lower() == "#f2ecd9"
    assert profile["colors"]["primary"].lower() == "#1f6f54"
    assert profile["roundness"] == 0
    assert profile["screenCorners"] is False
    assert profile["shadows"] == {
        "opacity": 0.5, "blur": 0, "offsetX": 1, "offsetY": 1,
        "color": "#1B1710"
    }
    assert profile["fonts"]["kind"] == "mono"
    assert profile["fonts"]["family"] == "Terminus"
    assert profile["fonts"]["size"] == 12
    assert profile["bar"]["shape"] == "contained"
    assert profile["bar"]["frame"] is True
    assert profile["bar"]["frameThickness"] == 4
    assert profile["bar"]["contain"] is True
    assert profile["bar"]["showBorder"] is True
    assert profile["bar"]["showShadow"] is True
    assert profile["bar"]["position"] == "bottom"
    assert profile["bar"]["transparent"] is False
    assert profile["dock"] == {
        "variant": "integrated", "margin": 4, "spacing": 4, "position": "left"
    }
    bar = raw_surface(profile, "bar")
    assert bar["kind"] == "halftone"
    assert bar["halftone"]["dotMin"] == 2
    assert bar["halftone"]["dotMax"] == 2
    assert bar["halftone"]["dotColor"] == "surfaceBright"
    assert bar["halftone"]["backgroundColor"] == "surfaceDim"
    assert bar["border"] == {"color": "surfaceTint", "width": 1}
    assert raw_surface(profile, "bg")["kind"] == "halftone"
    assert raw_surface(profile, "dock")["kind"] == "halftone"
    assert raw_surface(profile, "card")["kind"] == "halftone"
    assert raw_surface(profile, "chip")["kind"] == "halftone"
    assert raw_surface(profile, "focus")["kind"] == "halftone"
    assert raw_surface(profile, "popup")["halftone"]["dotMax"] == pytest.approx(
        2.0100532945736433
    )
    assert raw_surface(profile, "rail")["kind"] == "linear"
    assert raw_surface(profile, "pane")["kind"] == "linear"
    assert raw_surface(profile, "internalbg")["kind"] == "linear"
    assert raw_surface(profile, "internalbg")["stops"] == [["outlineVariant", 0]]
    assert raw_surface(profile, "internalbg")["border"] == {
        "color": "overSurfaceVariant", "width": 1
    }
    primary = raw_surface(profile, "primary")
    assert primary["stops"] == [["primary", 0]]
    assert primary["border"] == {"color": "overPrimaryContainer", "width": 1}
    assert raw_surface(profile, "primaryFocus")["stops"] == [
        ["overPrimaryContainer", 0]
    ]
    for surface in profile["rawSurfaces"].values():
        assert surface["border"]["width"] <= 1
    assert profile["surfaces"] == profile["surfacesLight"]


def test_every_profile_has_a_distinct_visual_identity(data: dict) -> None:
    profiles = data["profiles"]

    assert len({p["name"] for p in profiles}) == len(profiles)
    assert len({p["kanji"] for p in profiles}) == len(profiles)
    assert len({p["description"] for p in profiles}) == len(profiles)
    signatures = set()
    recipe_signatures = set()
    fixed_palettes = []
    for profile in profiles:
        surface_kinds = tuple(sorted({
            s["kind"] for s in profile["surfaces"].values()
        }))
        signature = (
            profile["palette"],
            profile["colors"] is not None,
            profile["roundness"],
            profile["corners"],
            profile["chamfer"],
            profile["screenCorners"],
            profile["corner"] is not None,
            profile["steps"] is not None,
            profile["fonts"]["kind"],
            profile["fonts"]["family"],
            profile["fonts"]["size"],
            profile["bar"]["shape"],
            profile["bar"]["pillStyle"],
            profile["bar"]["frame"],
            profile["bar"]["frameThickness"],
            profile["bar"]["contain"],
            profile["bar"]["showBorder"],
            profile["bar"]["showShadow"],
            profile["bar"]["transparent"],
            profile["bar"]["position"],
            profile["dock"]["variant"],
            profile["dock"]["margin"],
            profile["dock"]["spacing"],
            profile["dock"]["position"],
            profile["shadows"]["opacity"],
            profile["shadows"]["blur"],
            profile["shadows"]["offsetX"],
            profile["shadows"]["offsetY"],
            surface_kinds,
        )
        assert signature not in signatures, f"{profile['id']} repite otra identidad"
        signatures.add(signature)

        recipe = json.dumps(
            {
                "surfaces": profile["rawSurfaces"],
                "bar": profile["bar"],
                "dock": profile["dock"],
                "shadows": profile["shadows"],
                "roundness": profile["roundness"],
                "corners": profile["corners"],
                "fonts": profile["fonts"],
            },
            sort_keys=True,
        )
        assert recipe not in recipe_signatures, (
            f"{profile['id']} repite la receta visual de otro perfil"
        )
        recipe_signatures.add(recipe)

        if profile["colors"] is not None:
            normalized = json.dumps(profile["colors"], sort_keys=True)
            assert normalized not in fixed_palettes, (
                f"{profile['id']} repite la paleta fija de otro perfil"
            )
            fixed_palettes.append(normalized)

    assert len(signatures) == len(profiles)
    assert len(recipe_signatures) == len(profiles)
    assert len(fixed_palettes) == 8
    # Los cuatro estilos Ryoku llevan tabla de partes; Lithic no usa steps.
    ryoku = by_id(data)
    for pid in ("lithic", "material", "adwaita", "fluent"):
        assert ryoku[pid]["corner"] is not None, pid
    assert ryoku["lithic"]["steps"] is None
    for pid in ("material", "adwaita", "fluent"):
        assert ryoku[pid]["steps"] is not None, pid


def test_profiles_return_copies_and_validate_ids(data: dict) -> None:
    assert data["immutability"] == {
        "profileUnchanged": True,
        "surfacesUnchanged": True,
        "lithicUnchanged": True,
        "listUnchanged": True,
    }
    validation = data["validation"]
    assert validation["invalidProfileFallback"] == "caparazon"
    assert validation["invalidNormalize"] == "caparazon"
    assert validation["invalidFind"] is None
    assert validation["invalidIsValid"] is False
    assert validation["emptyIsValid"] is False
    assert validation["caparazonIsValid"] is True
    assert validation["upperNormalize"] == "caparazon"
    assert validation["legacyLithicNormalize"] == "lithic"
    assert validation["legacyMaterialNormalize"] == "material"
    assert validation["legacyAdwaitaNormalize"] == "adwaita"
    assert validation["legacyFluentNormalize"] == "fluent"
    assert validation["legacyLithicValid"] is True
    assert validation["legacyAmbxstDefault"] == "caparazon"
    assert validation["legacyCaelestiax"] == "caparazon"
    assert validation["legacyIsValid"] is False
    assert data["colorResolution"]["base"].lower() == "#d0bcff"
    assert data["colorResolution"]["hex"].lower() == "#aabbcc"
    assert data["validation"]["cornersOf"]["lithic"] == "cut"
    assert data["validation"]["chamferOf"]["lithic"] == 8
    assert data["validation"]["cornersOf"]["caparazon"] == "round"
    assert data["validation"]["chamferOf"]["caparazon"] == 0


def test_apply_shape_overrides_without_mutating_catalog(data: dict) -> None:
    shape = data["shape"]
    assert shape["before"] == shape["after"]
    profiles = by_id(data)

    # auto reproduce exactamente la forma del perfil, sin tocar metadatos.
    for profile_id in data["ids"]:
        auto = shape["autoAll"][profile_id]
        original = profiles[profile_id]
        for key in (
            "id", "roundness", "corners", "chamfer", "screenCorners",
            "corner", "steps", "shadows", "fonts", "bar", "dock",
        ):
            assert auto.get(key) == original.get(key), f"{profile_id}.{key}"

    # Barra, dock y esquinas se pueden cambiar por separado.
    custom = shape["custom"]
    assert custom["bar"]["shape"] == "lip"
    assert custom["dock"]["variant"] == "default"
    assert custom["corners"] == "round"
    assert custom["roundness"] == 0
    assert custom["chamfer"] == 0
    assert custom["id"] == "liquid-glass"

    # El chaflán a 45° activa corners "cut" y anula el redondeo.
    cut = shape["cut"]
    assert cut["bar"]["shape"] == "contained"
    assert cut["dock"]["variant"] == "integrated"
    assert cut["corners"] == "cut"
    assert cut["roundness"] == 0
    assert cut["chamfer"] == 8

    pill = shape["pill"]
    assert pill["bar"]["shape"] == "pill"
    assert pill["dock"]["variant"] == "floating"
    assert pill["corners"] == "round"
    assert pill["roundness"] == 14

    # Un perfil cortado puede volver a esquinas redondeadas y conserva su
    # tabla de partes; el corte explícito no la muta.
    lithic_round = shape["lithicRound"]
    assert lithic_round["corners"] == "round"
    assert lithic_round["chamfer"] == 0
    assert lithic_round["roundness"] == 16
    assert lithic_round["corner"] == profiles["lithic"]["corner"]
    assert shape["lithicCut"]["corners"] == "cut"
    assert shape["lithicCut"]["chamfer"] == 8
    assert shape["lithicCut"]["corner"] == profiles["lithic"]["corner"]
    assert shape["retroRound"]["corners"] == "round"
    assert shape["retroRound"]["roundness"] == 16
    assert shape["retroRound"]["chamfer"] == 0
    assert shape["adwaitaCut"]["corners"] == "cut"
    assert shape["adwaitaCut"]["roundness"] == 0
    assert shape["adwaitaCut"]["chamfer"] == 8
    assert shape["adwaitaCut"]["corner"] == profiles["adwaita"]["corner"]
    assert shape["adwaitaCut"]["steps"] == profiles["adwaita"]["steps"]
    assert shape["caparazonAuto"]["bar"]["shape"] == "lip"
    assert shape["dots"]["bar"]["shape"] == "pill"
    assert shape["dots"]["dock"]["variant"] == "floating"
    assert shape["dots"]["bar"]["squished"] is True
    assert shape["dots"]["screenCorners"] is False

    # Entradas inválidas se ignoran sin romper la forma del perfil.
    assert shape["invalid"]["bar"]["shape"] == "pill"
    assert shape["invalid"]["dock"]["variant"] == "floating"
    assert shape["invalid"]["corners"] == "round"
    assert shape["unknown"]["id"] == "caparazon"
    assert shape["unknown"]["bar"]["shape"] == "pill"


def test_theme_style_persists_the_visual_profile() -> None:
    contents = THEME_STYLE.read_text(encoding="utf-8")

    assert 'import "StyleProfiles.js" as StyleProfiles' in contents
    assert 'property string profile: "caparazon"' in contents
    assert contents.count('property string profile: "caparazon"') >= 2
    assert "function setProfile(value)" in contents
    assert "function applyProfile(value)" in contents
    assert "StyleProfiles.isValidId(value)" in contents
    assert "StyleProfiles.normalizeId(value)" in contents
    assert "StyleProfiles.profile(normalized)" in contents
    assert "root.setStyle(nextStyle)" in contents
    assert 'normalized !== "caparazon"' in contents
    assert "onProfileChanged" in contents
    assert '\\"profile\\":' in contents
    assert "StyleProfiles.isValidId(adapter.profile)" in contents
    assert "StyleProfiles.normalizeId(adapter.profile)" in contents
    # Los cambios externos (CLI style, edición de style.json) se aplican en
    # caliente en cada recarga, no sólo la primera vez.
    assert "Se aplica en cada recarga" in contents
    assert "root.syncing = true;" in contents
    assert "if (root.loaded)\n                return;" not in contents
    assert "root.syncing = false;" in contents
    # Los contratos previos de style/auto siguen presentes.
    assert 'property string style: "material"' in contents
    assert "property bool auto: false" in contents
    assert '\\"style\\":' in contents
    assert '\\"auto\\":' in contents


def test_theme_exposes_profile_surfaces_and_tokens() -> None:
    contents = THEME.read_text(encoding="utf-8")

    assert 'import "StyleProfiles.js" as StyleProfiles' in contents
    assert "readonly property string profileId:" in contents
    assert "readonly property var styleProfile:" in contents
    assert "StyleProfiles.profile(theme.profileId)" in contents
    assert "readonly property int roundness:" in contents
    assert "readonly property string corners:" in contents
    assert "readonly property int chamfer:" in contents
    assert "StyleProfiles.cornersOf(" in contents
    assert "StyleProfiles.chamferOf(" in contents
    assert "readonly property int radius:" in contents
    assert "readonly property int radiusTop:" in contents
    assert "readonly property var surfaces:" in contents
    assert "StyleProfiles.resolveSurfaces(" in contents
    assert "function surfaceFor(" in contents
    assert "readonly property var m3Colors:" in contents
    assert "StyleProfiles.resolvePalette(" in contents
    assert "readonly property var barStyle:" in contents
    assert "readonly property var dockStyle:" in contents
    assert "readonly property real shadowOpacity:" in contents
    assert "readonly property real shadowBlur:" in contents
    assert "readonly property int shadowOffsetY:" in contents
    assert "readonly property int shadowOffsetX:" in contents
    assert "readonly property string fontUI:" in contents
    assert "readonly property string fontSerif:" in contents
    assert "readonly property string fontJP:" in contents
    assert "theme.styleProfile.fonts.family" in contents
    assert "theme.styleProfile.fonts.serif" in contents
    assert "theme.styleProfile.fonts.jp" in contents
    assert "theme.styleProfile.shadows.opacity" in contents
    assert "theme.styleProfile.shadows.blur" in contents
    assert "theme.styleProfile.shadows.offsetY" in contents
    assert "theme.styleProfile.bar" in contents
    assert "theme.styleProfile.dock" in contents
    assert "theme.roundness === 0 ? 0 : theme.roundness + 2" in contents


def test_styled_surface_draws_profile_surfaces_with_canvas() -> None:
    assert STYLED_SURFACE.is_file()
    contents = STYLED_SURFACE.read_text(encoding="utf-8")

    assert "QtQuick.Controls" not in contents
    assert 'import "../theme"' in contents
    assert 'property string variant: "card"' in contents
    assert 'property string profileId: ""' in contents
    assert "property int radius: -1" in contents
    assert "default property alias content:" in contents
    assert "Canvas {" in contents
    assert "Theme.surfaces" in contents
    assert "Theme.radius" in contents
    assert "requestPaint()" in contents
    assert "createLinearGradient" in contents
    assert "createRadialGradient" in contents
    assert "halftone" in contents
    assert "dotMin" in contents
    assert "dotMax" in contents
    assert "roundedPath" in contents
    assert "chamferPath" in contents
    assert "chamferSize" in contents
    assert "cutCorners" in contents
    assert "globalAlpha" in contents
    # La superficie no inventa colores hex: todo sale del tema/perfil.
    assert not re.search(r"#[0-9a-fA-F]{3,8}\b", contents)


def test_styled_surface_previews_any_profile(data: dict) -> None:
    contents = STYLED_SURFACE.read_text(encoding="utf-8")

    assert 'import "../theme/StyleProfiles.js" as StyleProfiles' in contents
    assert "StyleProfiles.isValidId(root.profileId)" in contents
    assert "StyleProfiles.profile(root.profileId)" in contents
    assert "StyleProfiles.resolveSurfaces(" in contents
    assert "StyleProfiles.resolvePalette(" in contents
    assert "Theme.basePalette" in contents
    assert "StyleProfiles.radiusOf(root.profileId)" in contents
    assert "StyleProfiles.cornersOf(root.previewData)" in contents
    assert "StyleProfiles.chamferOf(root.previewData)" in contents
    assert "onProfileIdChanged" in contents
    assert "QtQuick.Controls" not in contents
    # Los radios de vista previa salen del catálogo puro.
    radii = data["validation"]["profileRadii"]
    assert radii["retro"] == 0
    assert radii["liquid-glass"] == 14
    assert radii["caparazon"] == 16
    assert radii["dotsquared"] == 0
    assert radii["gnome"] == 16
    assert radii["lithic"] == 0
    assert radii["material"] == 24
    assert radii["adwaita"] == 12
    assert radii["fluent"] == 8
    assert data["validation"]["radiusLithic"] == 0
    assert data["validation"]["radiusTopLithic"] == 0
    assert data["validation"]["radiusMaterial"] == 24
    assert data["validation"]["radiusAdwaita"] == 12
    assert data["validation"]["radiusFluent"] == 8
    assert data["validation"]["radiusInvalid"] == 16
    assert data["validation"]["cornersOf"]["lithic"] == "cut"
    assert data["validation"]["chamferOf"]["lithic"] == 8
    assert data["validation"]["cornersOf"]["caparazon"] == "round"
    assert data["validation"]["chamferOf"]["caparazon"] == 0


def test_theme_surfaces_for_previews_and_falls_back_to_caparazon(data: dict) -> None:
    contents = THEME.read_text(encoding="utf-8")

    assert "function surfacesFor(id)" in contents
    assert "StyleProfiles.normalizeId(id)" in contents
    assert "StyleProfiles.profile(" in contents
    assert "StyleProfiles.resolvePalette(profile, theme.basePalette)" in contents
    assert "StyleProfiles.resolveSurfaces(" in contents

    for profile in data["profiles"]:
        for variant in SURFACE_VARIANTS:
            surface = profile["surfaces"][variant]
            assert surface["kind"] in {"solid", "linear", "radial", "halftone"}
            for color in all_surface_colors(surface):
                assert HEX_COLOR.match(color)

    fallback = data["validation"]["fallbackSurfaces"]
    assert fallback == by_id(data)["caparazon"]["surfaces"]
    for variant in SURFACE_VARIANTS:
        assert fallback[variant]["variant"] == variant
        assert fallback[variant]["kind"] == "solid"
        assert HEX_COLOR.match(fallback[variant]["color"])
    assert fallback["common"]["border"]["width"] == 0


def test_qmldir_keeps_theme_singletons() -> None:
    contents = QMLDIR.read_text(encoding="utf-8")

    assert "singleton Theme " in contents
    assert "singleton ThemeStyle " in contents
    assert "singleton MatugenPalette " in contents


def test_ambxst_palette_roles_are_derived_like_ambxst_colors() -> None:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    script = r"""
"use strict";
const S = require(__MODULE__);
const palette = {
    surface: "#131319",
    surfaceContainerLowest: "#0e0e14",
    surfaceContainerLow: "#1b1b22",
    surfaceContainer: "#1f1f26",
    surfaceContainerHigh: "#2a2930",
    surfaceContainerHighest: "#35343b",
    fgSurface: "#e4e1eb",
    fgSurfaceVariant: "#c7c5d5",
    outline: "#918f9e",
    outlineVariant: "#464552",
    primary: "#c1c1ff",
    fgPrimary: "#1e1c8b",
    secondary: "#c3c2f2",
    tertiary: "#ffb869",
    error: "#ffb4ab",
    errorContainer: "#93000a",
    fgErrorContainer: "#ffdad6"
};
const r = S.resolvePalette("liquid-glass", palette);
const aero = S.resolvePalette("frutiger-aero", palette);
const manga = S.resolvePalette("manga", palette);
const retro = S.resolvePalette("retro", palette);
const dynamic = S.resolvePalette("material", palette);
const dots = S.resolvePalette("dotsquared", palette);
process.stdout.write(JSON.stringify({ r, aero, manga, retro, dynamic, dots }));
""".replace("__MODULE__", json.dumps(str(STYLE_PROFILES)))
    result = subprocess.run(  # noqa: S603
        [node, "-e", script], capture_output=True, text=True, timeout=60, check=False
    )
    assert result.returncode == 0, result.stderr
    out = json.loads(result.stdout)
    r = out["r"]

    # Ambxst Colors.qml: surface = background teñido con overBackground al
    # 10 %; surfaceBright al 20 %. background conserva el tono base.
    assert r["background"].lower() == "#131319"
    assert r["overBackground"].lower() == "#e4e1eb"
    assert r["overSurfaceVariant"].lower() == "#c7c5d5"
    assert r["surface"].lower() == "#28282e"
    assert r["surfaceBright"].lower() == "#3d3c43"
    assert r["surface"] != r["background"]
    assert r["surfaceBright"] != r["surface"]
    for role in (
        "surfaceDim", "surfaceVariant", "surfaceTint", "primaryContainer",
        "overPrimaryContainer", "primaryFixed", "primaryFixedDim",
        "secondaryContainer", "secondaryFixed", "secondaryFixedDim",
        "tertiaryContainer", "tertiaryFixed", "tertiaryFixedDim",
        "overPrimary", "overSecondary", "overTertiary", "overError",
        "overErrorContainer", "overWhiteContainer", "white",
    ):
        assert re.match(r"^#[0-9a-f]{6}$", r[role]), f"{role}={r[role]}"

    # Los perfiles con paleta característica conservan sus colores aunque
    # cambie la paleta activa; los dinámicos derivan los roles de ella.
    assert out["manga"]["background"].lower() == "#ffffff"
    assert out["manga"]["surface"].lower() == "#ededed"
    assert out["retro"]["background"].lower() == "#f2ecd9"
    assert out["retro"]["primary"].lower() == "#1f6f54"
    assert out["aero"]["background"].lower() == "#e8f6ff"
    assert out["aero"]["blueContainer"].lower() == "#b9e4ff"
    assert out["dynamic"]["background"].lower() == "#131319"
    assert out["dynamic"]["surface"].lower() == "#28282e"
    assert out["dynamic"]["surfaceBright"].lower() == "#3d3c43"
    assert out["dots"]["background"].lower() == "#131319"
    assert out["dots"]["surface"].lower() == "#28282e"

    # Paleta extendida de Ambxst: los tonos de acento se derivan para todos
    # los perfiles y cambian junto con la superficie clara u oscura.
    for role in (
        "red", "lightRed", "green", "lightGreen", "blue", "lightBlue",
        "yellow", "lightYellow", "cyan", "lightCyan", "magenta",
        "lightMagenta",
    ):
        assert re.match(r"^#[0-9a-f]{6}$", r[role]), f"{role}={r[role]}"
        for name in ("aero", "manga", "retro", "dynamic", "dots"):
            assert re.match(
                r"^#[0-9a-f]{6}$", out[name][role]
            ), f"{name}.{role}={out[name][role]}"
    assert len({r[role] for role in (
        "red", "green", "blue", "yellow", "cyan", "magenta"
    )}) == 6
    assert r["lightRed"] != r["red"]
    assert out["dynamic"]["red"] == r["red"]
    # Un perfil con acento propio lo conserva (Frutiger Aero define cyan).
    assert out["aero"]["cyan"] == "#7fd8e8"


def test_ambxst_halftone_profiles_keep_visible_contrast() -> None:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    script = r"""
"use strict";
const S = require(__MODULE__);
const dark = {
    surface: "#000000", surfaceContainerLowest: "#000000",
    surfaceContainerLow: "#080808", surfaceContainer: "#0f0f0f",
    surfaceContainerHigh: "#161616", surfaceContainerHighest: "#1e1e1e",
    fgSurface: "#f2f2f2", fgSurfaceVariant: "#b8b8b8", outline: "#6e6e6e",
    outlineVariant: "#2a2a2a", primary: "#a5a5ff", fgPrimary: "#02008b",
    secondary: "#adacf2", tertiary: "#ff9825", error: "#ff9285",
    errorContainer: "#930009", fgErrorContainer: "#ffc9c3"
};
const surfaces = S.resolveSurfaces("dotsquared", dark);
const manga = S.resolveSurfaces("manga", dark);
const retro = S.resolveSurfaces("retro", dark);
process.stdout.write(JSON.stringify({
    dots: surfaces,
    mangaKinds: Object.values(manga).map(s => s.kind),
    retroKinds: Object.values(retro).map(s => s.kind),
    mangaBg: manga.bg.halftone,
    retroBar: retro.bar.halftone
}));
""".replace("__MODULE__", json.dumps(str(STYLE_PROFILES)))
    result = subprocess.run(  # noqa: S603
        [node, "-e", script], capture_output=True, text=True, timeout=60, check=False
    )
    assert result.returncode == 0, result.stderr
    out = json.loads(result.stdout)
    dots = out["dots"]
    # Dotsquared mantiene la trama halftone con contraste visible.
    assert dots["bg"]["kind"] == "halftone"
    assert dots["bar"]["kind"] == "halftone"
    assert dots["focus"]["kind"] == "halftone"
    assert dots["internalbg"]["kind"] == "halftone"
    assert dots["bg"]["halftone"]["dotColor"].lower() != (
        dots["bg"]["halftone"]["backgroundColor"].lower()
    )
    assert dots["common"]["halftone"]["dotColor"].lower() != (
        dots["common"]["halftone"]["backgroundColor"].lower()
    )
    # Manga usa halftone en todo; Retro alterna halftone y lineales, con
    # tramas visibles en barra y fondo.
    assert set(out["mangaKinds"]) == {"halftone"}
    assert set(out["retroKinds"]) == {"halftone", "linear"}
    assert out["mangaBg"]["dotColor"].lower() != (
        out["mangaBg"]["backgroundColor"].lower()
    )
    assert out["retroBar"]["dotColor"].lower() != (
        out["retroBar"]["backgroundColor"].lower()
    )


def test_styled_surface_matches_ambxst_radial_and_halftone_math() -> None:
    contents = STYLED_SURFACE.read_text(encoding="utf-8")

    # Radial en coordenadas normalizadas (radius 1 con ctx.scale(w, h)).
    assert "ctx.scale(w, h)" in contents
    assert "ctx.createRadialGradient(cx, cy, 0, cx, cy, 1)" in contents
    assert "ctx.fillRect(0, 0, 1, 1)" in contents
    # Halftone: rejilla de 2 × dotMax, radio dotMax->dotMin y proyección del
    # gradiente, tal como el shader original.
    assert "const cellSize = Math.max(1, dotMax * 2)" in contents
    assert "dotRadius = dotMax + (dotMin - dotMax) * t" in contents
    assert "dotRadius = dotMax * (1 + growth)" in contents
    assert "projection < activeStart" in contents
    assert "projection > activeEnd" in contents


def test_control_surfaces_are_present_for_buttons_in_every_profile(data: dict) -> None:
    """Los perfiles incluyen superficies para botones/controles.

    ``focus`` (hover), ``primary`` (activo), ``primaryFocus`` (activo+hover)
    e ``internalbg`` (fondo interior) permiten que el tema/preset pinte
    también los botones, no sólo las tarjetas y los menús.
    """
    for profile in data["profiles"]:
        for variant in CONTROL_VARIANTS:
            assert variant in profile["surfaces"], (
                f"{profile['id']} no define la superficie de control {variant}"
            )
            surface = profile["surfaces"][variant]
            assert surface["stops"]
            assert HEX_COLOR.match(surface["itemColor"])
    assert data["variants"][-4:] == CONTROL_VARIANTS


def test_theme_exposes_item_color_and_styled_surface_carries_it() -> None:
    theme = THEME.read_text(encoding="utf-8")
    styled = STYLED_SURFACE.read_text(encoding="utf-8")

    assert "function surfaceItemColor(name)" in theme
    assert "surface && surface.itemColor ? surface.itemColor : theme.m3OnSurface" in theme
    assert "readonly property color itemColor:" in styled
    assert "root.surface && root.surface.itemColor" in styled
    assert "Theme.m3OnSurface" in styled


def test_duplicate_ambxst_profiles_are_removed_and_fall_back_to_caparazon(
    data: dict,
) -> None:
    assert "ambxst-default" not in data["ids"]
    assert "caelestiax" not in data["ids"]
    assert len(data["ids"]) == 12
    assert data["validation"]["legacyAmbxstDefault"] == "caparazon"
    assert data["validation"]["legacyCaelestiax"] == "caparazon"
    assert data["validation"]["legacyIsValid"] is False
