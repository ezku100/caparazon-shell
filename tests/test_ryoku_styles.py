"""Perfiles visuales Lithic, Material, Adwaita y Fluent (lenguajes Ryoku).

Comprueba los cuatro perfiles del final del catálogo: metadatos y paletas
propias o dinámicas, separación entre lenguaje (geometría por parte en
`corner`/`steps`, tipografía, sombra) y paleta, rasgos de cada lenguaje
(Lithic papel/tinta/oro con corte y dither; Material tonal expresivo con
píldoras y superficies planas; Adwaita claro con bordes tenues; Fluent Mica
oscuro por capas con contorno de 1 px), resolución de superficies, contraste
de itemColor, inmutabilidad y el contrato estático de StyledSurface/Theme
para el corte a 45°.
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
STYLED_SURFACE = REPOSITORY_ROOT / "components" / "StyledSurface.qml"
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"

CLASSIC_IDS = [
    "lithic",
    "material",
    "adwaita",
    "fluent",
]

SURFACE_VARIANTS = [
    "bg", "popup", "bar", "dock", "rail", "card", "chip", "pane", "common",
    "focus", "primary", "primaryFocus", "internalbg",
]

EXTRA_ROLES = [
    "background", "surfaceDim", "surfaceBright", "surfaceVariant",
    "surfaceTint", "onSurface", "onSurfaceVariant", "onPrimary",
    "onErrorContainer", "primaryContainer", "secondaryContainer",
    "tertiaryContainer", "blueContainer", "greenContainer", "cyan",
    "secondaryFixed", "inverseSurface", "inverseOnSurface", "shadow",
]

HEX_COLOR = re.compile(r"^#[0-9a-fA-F]{6}$")

NODE_SCRIPT = r"""
"use strict";
const S = require(__MODULE__);

const darkPalette = {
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

function surfacesFor(id, basePalette) {
    const profile = S.profile(S.normalizeId(id));
    return S.resolveSurfaces(
        profile,
        S.resolvePalette(profile, basePalette));
}

const pBefore = JSON.stringify(S.profile("lithic"));
const sBefore = JSON.stringify(S.resolveSurfaces("lithic", darkPalette));

const pCopy = S.profile("lithic");
pCopy.name = "Otro";
pCopy.corners = "round";
pCopy.chamfer = 0;
pCopy.corner.button = 99;
pCopy.colors.primary = "#000000";
pCopy.surfaces.popup.border.width = 99;
pCopy.bar.shape = "lip";
const pCopySurfaces = surfacesFor("lithic", darkPalette);
pCopySurfaces.card.stops[0].color = "#000000";
pCopySurfaces.card.border.width = 99;
const listCopy = S.profiles();
listCopy[10].name = "Otro";
listCopy[10].corner.card = 77;
listCopy[10].colors.primary = "#000000";
listCopy.push({ id: "falso" });

const out = {
    ids: S.ids(),
    m3Tokens: S.M3_TOKENS,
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
        cornersOf: S.cornersOf(p.id),
        chamferOf: S.chamferOf(p.id),
        shadows: p.shadows,
        fonts: p.fonts,
        bar: p.bar,
        dock: p.dock,
        rawSurfaces: p.surfaces,
        surfaces: surfacesFor(p.id, darkPalette),
        surfacesDark: surfacesFor(p.id, darkPalette),
        surfacesLight: surfacesFor(p.id, lightPalette),
        resolvedPaletteDark: S.resolvePalette(p, darkPalette),
        resolvedPaletteLight: S.resolvePalette(p, lightPalette),
        missingM3Tokens: p.colors
            ? S.M3_TOKENS.filter((key) => p.colors[key] === undefined)
            : []
    })),
    surfacesFor: Object.fromEntries(
        S.ids().concat(["no-existe"]).map((id) => [
            id, surfacesFor(id, darkPalette)
        ])),
    caparazonSurfacesFor: surfacesFor("caparazon", darkPalette),
    resolvedLithic: S.resolvePalette("lithic", darkPalette),
    resolvedMaterialDark: S.resolvePalette("material", darkPalette),
    resolvedMaterialLight: S.resolvePalette("material", lightPalette),
    resolvedAdwaita: S.resolvePalette("adwaita", darkPalette),
    resolvedFluent: S.resolvePalette("fluent", darkPalette),
    immutability: {
        profileUnchanged: JSON.stringify(S.profile("lithic")) === pBefore,
        surfacesUnchanged:
            JSON.stringify(S.resolveSurfaces("lithic", darkPalette)) === sBefore,
        cornersStillCut: S.cornersOf("lithic") === "cut",
        chamferStill8: S.chamferOf("lithic") === 8,
        cornerStillButton4: S.profile("lithic").corner.button === 4,
        nameStill: S.profile("lithic").name === "Lithic",
        listUnchanged: S.profiles().length === 12
    },
    fallbacks: {
        invalidId: S.normalizeId("no-existe"),
        invalidProfileId: S.profile("no-existe").id,
        invalidSurfacesFor: surfacesFor("no-existe", darkPalette),
        invalidCorners: S.cornersOf("no-existe"),
        invalidChamfer: S.chamferOf("no-existe"),
        caparazonCorners: S.cornersOf("caparazon"),
        caparazonChamfer: S.chamferOf("caparazon"),
        legacyLithic: S.normalizeId("ryoku-lithic"),
        legacyMaterial: S.normalizeId("ryoku-material"),
        legacyAdwaita: S.normalizeId("ryoku-adwaita"),
        legacyFluent: S.normalizeId("ryoku-fluent"),
        legacyValid: S.isValidId("ryoku-fluent")
    }
};
process.stdout.write(JSON.stringify(out));
"""


def _node_available() -> str:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    return node


@pytest.fixture(scope="module")
def data() -> dict:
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


def test_the_four_classic_profiles_are_at_the_end_of_the_catalog(data: dict) -> None:
    assert data["ids"][-4:] == CLASSIC_IDS
    assert [profile["id"] for profile in data["profiles"]][-4:] == CLASSIC_IDS
    assert len(data["ids"]) == 12


def test_classic_profiles_have_their_own_metadata(data: dict) -> None:
    expected = {
        "lithic": ("Lithic", "石"),
        "material": ("Material", "材"),
        "adwaita": ("Adwaita", "藍"),
        "fluent": ("Fluent", "流"),
    }
    profiles = by_id(data)

    for profile_id, (name, kanji) in expected.items():
        profile = profiles[profile_id]
        assert profile["name"] == name
        assert profile["kanji"] == kanji
        assert profile["description"].strip()
        assert len(profile["description"]) >= 40
        assert profile["palette"] is None
        assert profile["screenCorners"] is False
        assert profile["bar"]["transparent"] is False
        assert profile["corner"] is not None
        assert profile["fonts"]["family"].strip()
        assert profile["fonts"]["serif"].strip()
        assert profile["fonts"]["jp"].strip()
        assert profile["fonts"]["mono"].strip()
        assert profile["fonts"]["size"] >= 12

    # Lithic lleva su escalera propia (paleta fija); Material sigue la paleta
    # dinámica; Adwaita y Fluent tienen paletas fijas propias distintas.
    assert profiles["lithic"]["colors"] is not None
    assert profiles["material"]["colors"] is None
    assert profiles["adwaita"]["colors"] is not None
    assert profiles["fluent"]["colors"] is not None
    assert len({
        json.dumps(profiles[pid]["colors"], sort_keys=True)
        for pid in ("lithic", "adwaita", "fluent")
    }) == 3
    assert profiles["lithic"]["steps"] is None
    for pid in ("material", "adwaita", "fluent"):
        assert profiles[pid]["steps"] is not None

    kanji = [profile["kanji"] for profile in data["profiles"]]
    assert len(set(kanji)) == len(kanji), "los kanjis de los perfiles no se repiten"


def test_every_classic_profile_resolves_all_surfaces_with_valid_hex(data: dict) -> None:
    allowed_kinds = {"solid", "linear", "radial", "halftone"}
    profiles = by_id(data)

    for profile_id in CLASSIC_IDS:
        profile = profiles[profile_id]
        assert profile["roundness"] >= 0
        assert profile["corners"] in {"round", "cut"}
        assert isinstance(profile["chamfer"], int)
        assert profile["fonts"]["kind"] in {"sans", "condensed", "mono"}
        assert profile["fonts"]["family"].strip()
        assert profile["bar"]["shape"] in {"contained", "pill"}
        assert profile["bar"]["shape"] != "lip"
        assert profile["dock"]["variant"] == "floating"
        assert 0 <= profile["shadows"]["opacity"] <= 1
        assert 0 <= profile["shadows"]["blur"] <= 1
        assert isinstance(profile["bar"]["frame"], bool)
        assert profile["bar"]["frame"] is False

        for variant in SURFACE_VARIANTS:
            for surface_key in ("surfacesDark", "surfacesLight"):
                surface = profile[surface_key][variant]
                assert surface["variant"] == variant
                assert surface["kind"] in allowed_kinds
                assert surface["stops"]
                for color in all_surface_colors(surface):
                    assert HEX_COLOR.match(color), (
                        f"{profile_id}.{variant}: color inválido {color}"
                    )
                assert surface["border"]["width"] >= 0
                assert 0 <= surface["opacity"] <= 1

        if profile["colors"] is not None:
            assert profile["colors"], f"{profile_id} sin paleta fija"
            for role, value in profile["colors"].items():
                assert HEX_COLOR.match(value), f"{profile_id}: {role}={value}"
            assert profile["missingM3Tokens"] == [], (
                f"{profile_id} no define todos los tokens M3: "
                f"{profile['missingM3Tokens']}"
            )
            for role in EXTRA_ROLES:
                assert role in profile["colors"], (
                    f"{profile_id} no define el rol extra {role}"
                )
            assert profile["surfacesDark"] == profile["surfacesLight"]

    # Material es el único dinámico: reacciona a la paleta activa.
    material = profiles["material"]
    assert material["surfacesDark"] != material["surfacesLight"]


def test_ryoku_profiles_define_part_tables_and_steps(data: dict) -> None:
    profiles = by_id(data)

    lithic = profiles["lithic"]
    assert lithic["corners"] == "cut"
    assert lithic["roundness"] == 0
    assert lithic["chamfer"] == 8
    # En Lithic el valor de la tabla es el corte en px; nada de píldoras.
    assert all(value < 999 for value in lithic["corner"].values())
    for part, value in {
        "button": 4, "iconButton": 3, "chip": 3, "field": 4,
        "search": 8, "card": 8, "tile": 8, "pane": 14, "menu": 14,
        "dialog": 14, "tooltip": 4, "bar": 8, "dock": 8, "panel": 14,
    }.items():
        assert lithic["corner"][part] == value, part

    material = profiles["material"]
    assert material["corners"] == "round"
    assert material["roundness"] == 24
    assert material["steps"] == [[3, 4], [5, 8], [8, 12], [12, 16], [999, 28]]
    for part, value in {
        "button": 999, "chip": 12, "field": 4, "card": 12, "tile": 12,
        "pane": 16, "menu": 16, "dialog": 28, "bar": 999, "dock": 999,
        "tooltip": 4, "tab": 0,
    }.items():
        assert material["corner"][part] == value, part

    adwaita = profiles["adwaita"]
    assert adwaita["corners"] == "round"
    assert adwaita["roundness"] == 12
    assert adwaita["steps"] == [[3, 6], [5, 9], [8, 12], [999, 18]]
    for part, value in {
        "button": 9, "iconButton": 9, "chip": 999, "field": 9,
        "segment": 6, "row": 12, "rowInner": 0, "card": 12, "pane": 0,
        "menu": 15, "dialog": 15, "bar": 15, "dock": 12, "tooltip": 9,
    }.items():
        assert adwaita["corner"][part] == value, part

    fluent = profiles["fluent"]
    assert fluent["corners"] == "round"
    assert fluent["roundness"] == 8
    assert fluent["steps"] == [[5, 4], [999, 8]]
    for part, value in {
        "button": 4, "iconButton": 4, "chip": 4, "field": 4,
        "switchTrack": 999, "slider": 2, "row": 4, "card": 4, "tile": 4,
        "pane": 8, "menu": 8, "dialog": 8, "bar": 8, "dock": 8,
        "tooltip": 4,
    }.items():
        assert fluent["corner"][part] == value, part

    tables = [json.dumps(profiles[pid]["corner"], sort_keys=True)
              for pid in CLASSIC_IDS]
    assert len(set(tables)) == 4


def test_ryoku_item_colors_have_readable_contrast(data: dict) -> None:
    for profile in data["profiles"]:
        if profile["id"] not in CLASSIC_IDS:
            continue
        for palette_key, surface_key in (
            ("resolvedPaletteDark", "surfacesDark"),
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


def test_lithic_is_paper_ink_gold_with_cut_corners_and_dither(data: dict) -> None:
    profile = by_id(data)["lithic"]
    colors = profile["colors"]

    assert profile["corners"] == "cut"
    assert profile["cornersOf"] == "cut"
    assert profile["chamfer"] == 8
    assert profile["chamferOf"] == 8
    assert profile["roundness"] == 0
    assert profile["palette"] is None
    # Cromo plano de Ryoku: sin sombra de tabla ni blur.
    assert profile["shadows"] == {
        "opacity": 0, "blur": 0, "offsetX": 0, "offsetY": 0,
        "color": "#1B1813"
    }
    assert profile["bar"]["shape"] == "contained"
    assert profile["bar"]["frame"] is False
    assert profile["bar"]["frameThickness"] == 0
    assert profile["bar"]["contain"] is True
    assert profile["bar"]["showBorder"] is True
    assert profile["bar"]["showShadow"] is False
    assert profile["bar"]["position"] == "top"
    assert profile["dock"]["variant"] == "floating"
    assert profile["dock"]["margin"] == 8

    # Papel cálido claro, tinta oscura y alto contraste.
    assert luminance(colors["background"]) > 0.7
    assert luminance(colors["surface"]) > 0.7
    assert luminance(colors["fgSurface"]) < 0.08
    assert contrast(colors["fgSurface"], colors["background"]) >= 7.0
    assert colors["background"].lower() != colors["surface"].lower()

    # Un solo oro como acento y minerales fijos para los estados.
    assert colors["primary"].lower() == "#b8892e"
    assert colors["gold"].lower() == "#b8892e"
    for mineral in ("jade", "lapis", "amber", "jasper"):
        assert mineral in colors
        assert HEX_COLOR.match(colors[mineral])
    assert len({
        colors["jade"].lower(), colors["lapis"].lower(),
        colors["amber"].lower(), colors["jasper"].lower()
    }) == 4

    # Dither fino de papel/puntos y hairline vein de 1 px.
    kinds = {surface["kind"] for surface in profile["surfaces"].values()}
    assert {"halftone", "linear", "solid"}.issubset(kinds)
    for variant in ("bg", "rail", "card", "internalbg"):
        surface = profile["surfaces"][variant]
        assert surface["kind"] == "halftone"
        assert surface["halftone"] is not None
        assert surface["halftone"]["dotMax"] <= 2.0
    for variant in (
        "popup", "bar", "dock", "rail", "card", "chip", "pane", "common",
        "internalbg",
    ):
        raw = raw_surface(profile, variant)
        assert raw["border"]["width"] == 1, variant
        assert raw["border"]["color"] == "outlineVariant", variant
        assert profile["surfaces"][variant]["border"]["color"].lower() == (
            colors["outlineVariant"].lower()
        )
    focus_raw = raw_surface(profile, "focus")
    assert focus_raw["border"] == {"color": "outline", "width": 1}
    assert profile["surfaces"]["focus"]["border"]["color"].lower() == (
        colors["outline"].lower()
    )
    assert raw_surface(profile, "primary")["border"]["color"] == "goldInk"
    assert raw_surface(profile, "primary")["itemColor"] == "onGold"
    assert profile["surfaces"]["primary"]["itemColor"].lower() == "#1b1405"
    assert contrast(
        profile["surfaces"]["primary"]["itemColor"],
        profile["surfaces"]["primary"]["stops"][0]["color"],
    ) >= 4.5

    # La paleta fija no depende de la paleta dinámica activa.
    assert profile["surfacesDark"] == profile["surfacesLight"]
    resolved = data["resolvedLithic"]
    for mineral in ("jade", "lapis", "amber", "jasper", "gold", "paper", "ink"):
        assert resolved[mineral].lower() == colors[mineral].lower()


def test_material_is_expressive_tonal_dynamic_with_pills(data: dict) -> None:
    profile = by_id(data)["material"]

    assert profile["palette"] is None
    assert profile["colors"] is None
    assert profile["roundness"] >= 20
    assert profile["roundness"] == 24
    assert profile["corners"] == "round"
    assert profile["chamfer"] == 0
    assert profile["bar"]["shape"] == "pill"
    assert profile["bar"]["frame"] is False
    assert profile["bar"]["contain"] is True
    assert profile["bar"]["showBorder"] is False
    assert profile["bar"]["showShadow"] is False
    assert profile["dock"]["variant"] == "floating"
    assert profile["dock"]["margin"] == 6
    assert profile["shadows"] == {
        "opacity": 0.30, "blur": 0.55, "offsetX": 0, "offsetY": 2,
        "color": "#000000"
    }

    # Material de Ryoku separa por tono: superficies planas, sin contornos,
    # sin degradados ni halftone.
    kinds = {surface["kind"] for surface in profile["surfaces"].values()}
    assert kinds == {"solid"}
    for surface in profile["surfaces"].values():
        assert surface["border"]["width"] == 0
        assert surface["opacity"] == 1

    # Sigue la paleta dinámica: cambia con la paleta base (Material You).
    assert profile["surfacesDark"] != profile["surfacesLight"]
    dark = profile["surfacesDark"]
    assert dark["popup"]["stops"][0]["color"].lower() == "#2b2930"
    assert dark["bar"]["stops"][0]["color"].lower() == "#211f26"
    assert dark["card"]["stops"][0]["color"].lower() == "#211f26"
    assert dark["chip"]["stops"][0]["color"].lower() == "#2b2930"
    assert dark["pane"]["stops"][0]["color"].lower() == "#1d1b20"
    assert dark["focus"]["stops"][0]["color"].lower() == "#36343b"
    assert dark["internalbg"]["stops"][0]["color"].lower() == "#1d1b20"
    assert dark["primary"]["stops"][0]["color"].lower() == "#d0bcff"
    assert dark["primary"]["itemColor"].lower() == "#381e72"
    assert data["resolvedMaterialDark"]["background"].lower() == "#141218"
    assert data["resolvedMaterialLight"]["background"].lower() == "#fdf8f3"


def test_adwaita_is_clean_light_libadwaita_with_tenuous_borders(data: dict) -> None:
    profile = by_id(data)["adwaita"]
    colors = profile["colors"]

    assert profile["palette"] is None
    assert profile["colors"] is not None
    assert profile["roundness"] == 12
    assert profile["corners"] == "round"
    assert profile["chamfer"] == 0
    assert profile["bar"]["shape"] == "contained"
    assert profile["bar"]["frame"] is False
    assert profile["bar"]["frameThickness"] == 0
    assert profile["bar"]["contain"] is True
    assert profile["bar"]["showBorder"] is True
    assert profile["bar"]["showShadow"] is True
    assert profile["dock"]["variant"] == "floating"
    assert profile["dock"]["margin"] == 6
    assert profile["shadows"] == {
        "opacity": 0.20, "blur": 0.55, "offsetX": 0, "offsetY": 2,
        "color": "#000000"
    }

    # Gris suave de libadwaita: sidebar < ventana < tarjeta, un solo azul.
    assert colors["background"].lower() == "#fafafb"
    assert colors["surfaceContainerHigh"].lower() == "#ebebed"
    assert colors["surfaceContainerLowest"].lower() == "#ffffff"
    assert colors["primary"].lower() == "#3584e4"
    assert colors["fgSurface"].lower() == "#1d1d20"
    assert colors["secondary"].lower() == "#2ec27e"
    assert colors["error"].lower() == "#e01b24"
    assert luminance(colors["background"]) > 0.8
    assert luminance(colors["fgSurface"]) < 0.08

    for surface in profile["surfaces"].values():
        assert surface["kind"] == "solid"
        assert surface["opacity"] == 1
    assert raw_surface(profile, "bg")["border"]["width"] == 0
    for variant in (
        "popup", "bar", "dock", "rail", "card", "chip", "pane", "common",
        "focus", "primaryFocus", "internalbg",
    ):
        raw = raw_surface(profile, variant)
        assert raw["border"]["width"] == 1, variant
        assert raw["border"]["color"] == "outlineVariant", variant
        assert profile["surfaces"][variant]["border"]["color"].lower() == (
            colors["outlineVariant"].lower()
        )
    assert raw_surface(profile, "primary")["border"]["width"] == 0

    assert profile["surfacesDark"] == profile["surfacesLight"]
    resolved = data["resolvedAdwaita"]
    assert resolved["primary"].lower() == "#3584e4"
    assert resolved["background"].lower() == "#fafafb"


def test_fluent_is_dark_mica_layered_with_one_pixel_contours(data: dict) -> None:
    profile = by_id(data)["fluent"]
    colors = profile["colors"]

    assert profile["palette"] is None
    assert profile["colors"] is not None
    assert profile["roundness"] == 8
    assert profile["corners"] == "round"
    assert profile["chamfer"] == 0
    assert profile["bar"]["shape"] == "contained"
    assert profile["bar"]["frame"] is False
    assert profile["bar"]["frameThickness"] == 0
    assert profile["bar"]["contain"] is True
    assert profile["bar"]["showBorder"] is True
    assert profile["bar"]["showShadow"] is False
    assert profile["dock"]["variant"] == "floating"
    assert profile["dock"]["margin"] == 8
    assert profile["shadows"] == {
        "opacity": 0.28, "blur": 0.75, "offsetX": 0, "offsetY": 4,
        "color": "#000000"
    }

    # Mica oscuro por capas planas (#1B1B1B/#202020/#2B2B2B/#333333).
    assert colors["background"].lower() in {"#1b1b1b", "#202020"}
    assert colors["surface"].lower() == "#202020"
    assert colors["surfaceContainer"].lower() == "#2b2b2b"
    assert colors["surfaceContainerHigh"].lower() == "#333333"
    assert colors["primary"].lower() in {"#60cdff", "#4cc2ff"}
    assert colors["fgPrimary"].lower() == "#0a1a24"
    assert luminance(colors["background"]) < 0.05
    assert luminance(colors["fgSurface"]) > 0.85

    # Capas Mica sólidas + contorno de 1 px (sin degradados ni halftone).
    kinds = {surface["kind"] for surface in profile["surfaces"].values()}
    assert kinds == {"solid"}
    for surface in profile["surfaces"].values():
        assert surface["opacity"] == 1
    assert raw_surface(profile, "bg")["border"]["width"] == 0
    for variant in (
        "popup", "bar", "dock", "rail", "card", "chip", "pane", "common",
        "focus", "primaryFocus", "internalbg",
    ):
        raw = raw_surface(profile, variant)
        assert raw["border"]["width"] == 1, variant
        assert raw["border"]["color"] == "outlineVariant", variant
        assert profile["surfaces"][variant]["border"]["color"].lower() == (
            colors["outlineVariant"].lower()
        )
    assert raw_surface(profile, "primary")["border"]["width"] == 0
    assert profile["surfacesDark"] == profile["surfacesLight"]
    resolved = data["resolvedFluent"]
    assert resolved["primary"].lower() == "#60cdff"
    assert resolved["mica"].lower() == "#2b2b2b"
    assert resolved["micaAlt"].lower() == "#333333"


def test_classic_profiles_return_copies(data: dict) -> None:
    assert data["immutability"] == {
        "profileUnchanged": True,
        "surfacesUnchanged": True,
        "cornersStillCut": True,
        "chamferStill8": True,
        "cornerStillButton4": True,
        "nameStill": True,
        "listUnchanged": True
    }
    assert data["fallbacks"]["legacyLithic"] == "lithic"
    assert data["fallbacks"]["legacyMaterial"] == "material"
    assert data["fallbacks"]["legacyAdwaita"] == "adwaita"
    assert data["fallbacks"]["legacyFluent"] == "fluent"
    assert data["fallbacks"]["legacyValid"] is True


def test_styled_surface_implements_cutrect_and_uses_it_for_cut_profiles() -> None:
    assert STYLED_SURFACE.is_file()
    contents = STYLED_SURFACE.read_text(encoding="utf-8")

    assert "QtQuick.Controls" not in contents
    assert not re.search(r"#[0-9a-fA-F]{3,8}\b", contents)

    # Polígono de ocho vértices con chaflanes a 45°.
    assert "function chamferPath(ctx, x, y, w, h, cut)" in contents
    assert "ctx.moveTo(x + c, y)" in contents
    assert "ctx.lineTo(x + w - c, y)" in contents
    assert "ctx.lineTo(x + w, y + c)" in contents
    assert "ctx.lineTo(x + w, y + h - c)" in contents
    assert "ctx.lineTo(x + w - c, y + h)" in contents
    assert "ctx.lineTo(x + c, y + h)" in contents
    assert "ctx.lineTo(x, y + h - c)" in contents
    assert "ctx.lineTo(x, y + c)" in contents
    assert "ctx.closePath()" in contents

    # outlinePath elige chamferPath cuando el perfil es cut, sin depender del
    # radio (radius explícito o 0 incluidos).
    outline = contents[
        contents.index("function outlinePath("):contents.index("function stopColor(")
    ]
    assert "if (root.cutCorners)" in outline
    assert "root.chamferPath(ctx, x, y, w, h, cut)" in outline
    assert "else" in outline
    assert "root.roundedPath(ctx, x, y, w, h, radius)" in outline

    # El recorte del relleno/gradiente/halftone y el borde usan el mismo
    # trazado; el chaflán activo sale del perfil o de la vista previa.
    assert contents.count("root.outlinePath(") >= 2
    assert "root.chamferSize" in contents
    assert "StyleProfiles.cornersOf(root.previewData) === \"cut\"" in contents
    assert "StyleProfiles.chamferOf(root.previewData)" in contents
    assert "Theme.corners === \"cut\"" in contents
    assert "Theme.chamfer" in contents
    assert "onCutCornersChanged" in contents
    assert "onChamferSizeChanged" in contents
    assert "ctx.clip()" in contents
    assert "ctx.stroke()" in contents


def test_theme_exposes_corner_geometry_for_cut_profiles() -> None:
    contents = THEME.read_text(encoding="utf-8")

    assert "readonly property string corners:" in contents
    assert "StyleProfiles.cornersOf(theme.styleProfile)" in contents
    assert "readonly property int chamfer:" in contents
    assert "StyleProfiles.chamferOf(theme.styleProfile)" in contents
    assert "readonly property bool cutCorners:" in contents


def test_theme_surfaces_for_resolves_the_twelve_profiles_and_fallback(
    data: dict,
) -> None:
    contents = THEME.read_text(encoding="utf-8")

    assert "function surfacesFor(id)" in contents
    assert "StyleProfiles.profile(StyleProfiles.normalizeId(id))" in contents
    assert "StyleProfiles.resolvePalette(profile, theme.basePalette)" in contents
    assert "StyleProfiles.resolveSurfaces(" in contents

    for profile_id in data["ids"]:
        surfaces = data["surfacesFor"][profile_id]
        assert set(surfaces) == set(SURFACE_VARIANTS)
        for variant, surface in surfaces.items():
            assert surface["variant"] == variant
            assert surface["kind"] in {"solid", "linear", "radial", "halftone"}
            for color in all_surface_colors(surface):
                assert HEX_COLOR.match(color), f"{profile_id}.{variant}: {color}"

    assert data["fallbacks"]["invalidId"] == "caparazon"
    assert data["fallbacks"]["invalidProfileId"] == "caparazon"
    assert data["fallbacks"]["invalidSurfacesFor"] == data["caparazonSurfacesFor"]
    assert data["fallbacks"]["invalidCorners"] == "round"
    assert data["fallbacks"]["invalidChamfer"] == 0
    assert data["fallbacks"]["caparazonCorners"] == "round"
    assert data["fallbacks"]["caparazonChamfer"] == 0
    assert data["surfacesFor"]["no-existe"] == data["surfacesFor"]["caparazon"]
