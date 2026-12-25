"""Pruebas del tema global Caparazón para KDE Plasma 6.

No requieren Plasma ni KWin reales: validan los archivos del paquete,
los formatos KConfig/KSvg/Aurorae y el sincronizador en directorios XDG
temporales.  Ninguna prueba escribe en el host ni ejecuta herramientas
externas de Plasma.
"""

from __future__ import annotations

import configparser
import gzip
import json
import os
import re
import subprocess
import xml.etree.ElementTree as ET
from pathlib import Path

import pytest

from tests.support.backend import backend_binary

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
KDE = REPOSITORY_ROOT / "integration" / "kde"
GO_SOURCE_DIR = REPOSITORY_ROOT / "backend" / "cmd" / "caparazon-kde-theme"
DOCS = REPOSITORY_ROOT / "docs" / "kde-theme.md"
LOGO = REPOSITORY_ROOT / "assets" / "caparazon-logo.svg"
SVG_NS = "{http://www.w3.org/2000/svg}"
CAPARAZON_BIN = backend_binary("caparazon-kde-theme")


def go_sources() -> list[Path]:
    return sorted(GO_SOURCE_DIR.glob("*.go"))


def go_text() -> str:
    return "\n".join(path.read_text(encoding="utf-8") for path in go_sources())


BASE_DARK = {
    "surface": "#141218",
    "surfaceContainerLowest": "#0f0d13",
    "surfaceContainerLow": "#1d1b20",
    "surfaceContainer": "#211f26",
    "surfaceContainerHigh": "#2b2930",
    "surfaceContainerHighest": "#36343b",
    "fgSurface": "#e6e0e9",
    "fgSurfaceVariant": "#cac4d0",
    "outline": "#938f99",
    "outlineVariant": "#49454f",
    "primary": "#d0bcff",
    "fgPrimary": "#381e72",
    "secondary": "#ccc2dc",
    "tertiary": "#efb8c8",
    "error": "#f2b8b5",
    "errorContainer": "#8c1d18",
    "fgErrorContainer": "#f9dedc",
}

BASE_LIGHT = {
    "surface": "#fef7ff",
    "surfaceContainerLowest": "#ffffff",
    "surfaceContainerLow": "#f7f2fa",
    "surfaceContainer": "#f3edf7",
    "surfaceContainerHigh": "#ece6f0",
    "surfaceContainerHighest": "#e6e0e9",
    "fgSurface": "#1d1b20",
    "fgSurfaceVariant": "#49454f",
    "outline": "#79747e",
    "outlineVariant": "#cac4d0",
    "primary": "#6750a4",
    "fgPrimary": "#ffffff",
    "secondary": "#625b71",
    "tertiary": "#7d5260",
    "error": "#b3261e",
    "errorContainer": "#f9dedc",
    "fgErrorContainer": "#410e0b",
}

BASE_PERLA = {
    "surface": "#faf9f6",
    "surfaceContainerLowest": "#ffffff",
    "surfaceContainerLow": "#f4f2ed",
    "surfaceContainer": "#edeae4",
    "surfaceContainerHigh": "#e5e1da",
    "surfaceContainerHighest": "#dbd6cd",
    "fgSurface": "#1c1b19",
    "fgSurfaceVariant": "#56534d",
    "outline": "#9b968c",
    "outlineVariant": "#d6d1c7",
    "primary": "#6750a4",
    "fgPrimary": "#ffffff",
    "secondary": "#625b71",
    "tertiary": "#7d5260",
    "error": "#b3261e",
    "errorContainer": "#f9dedc",
    "fgErrorContainer": "#410e0b",
}

VARIANT_INFO = {
    "caparazon": {
        "look_and_feel": "org.caparazon.shell.desktop",
        "scheme": "Caparazón",
        "display": "Caparazón",
        "plasma_theme": "caparazon",
        "decoration": "Caparazón",
        "palette": BASE_DARK,
        "canonical_icon": "Papirus-Dark",
        "description": (
            "Tema global Caparazón: Material 3 oscuro opaco, acento lavanda "
            "#d0bcff, superficies sólidas y decoración Aurorae redondeada."
        ),
    },
    "light": {
        "look_and_feel": "org.caparazon.shell.light.desktop",
        "scheme": "CaparazónLight",
        "display": "Caparazón Claro",
        "plasma_theme": "caparazon-light",
        "decoration": "CaparazónLight",
        "palette": BASE_LIGHT,
        "canonical_icon": "Papirus",
        "description": (
            "Variante clara de Caparazón: Material 3 opaco, acento lavanda "
            "profundo y superficies claras."
        ),
    },
    "perla": {
        "look_and_feel": "org.caparazon.shell.perla.desktop",
        "scheme": "CaparazónPerla",
        "display": "Caparazón Perla",
        "plasma_theme": "caparazon-perla",
        "decoration": "CaparazónPerla",
        "palette": BASE_PERLA,
        "canonical_icon": "Papirus",
        "description": (
            "Variante Perla de Caparazón: papel cálido, tinta oscura y acento "
            "lavanda profundo, todo opaco."
        ),
    },
}


def parse_hex(value: str) -> tuple[int, int, int]:
    text = value.strip()
    assert re.fullmatch(r"#[0-9a-fA-F]{6}", text), value
    return int(text[1:3], 16), int(text[3:5], 16), int(text[5:7], 16)


def relative_luminance(hex_color: str) -> float:
    channels: list[float] = []
    for value in parse_hex(hex_color):
        srgb = value / 255.0
        if srgb <= 0.04045:
            channels.append(srgb / 12.92)
        else:
            channels.append(((srgb + 0.055) / 1.055) ** 2.4)
    return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]


def contrast_ratio(first: str, second: str) -> float:
    lum_a = relative_luminance(first)
    lum_b = relative_luminance(second)
    high = max(lum_a, lum_b)
    low = min(lum_a, lum_b)
    return (high + 0.05) / (low + 0.05)


def rgb_csv(hex_color: str) -> str:
    red, green, blue = parse_hex(hex_color)
    return f"{red},{green},{blue}"


def rgb_xml(hex_color: str) -> str:
    return rgb_csv(hex_color)


def render_look_and_feel_defaults_expected(variant: str) -> str:
    info = VARIANT_INFO[variant]
    scheme = info["scheme"]
    lf_id = info["look_and_feel"]
    plasma_theme = info["plasma_theme"]
    decoration = info["decoration"]
    return (
        "[kdeglobals][KDE]\n"
        "widgetStyle=Breeze\n"
        "\n"
        "[kdeglobals][General]\n"
        f"ColorScheme={scheme}\n"
        "\n"
        "[kdeglobals][Icons]\n"
        f"Theme={info['canonical_icon']}\n"
        "\n"
        "[kdeglobals][Sounds]\n"
        "Theme=ocean\n"
        "\n"
        "[plasmarc][Theme]\n"
        f"name={plasma_theme}\n"
        "\n"
        "[kcminputrc][Mouse]\n"
        "cursorTheme=breeze_cursors\n"
        "cursorSize=24\n"
        "\n"
        "[kwinrc][org.kde.kdecoration2]\n"
        "library=org.kde.kwin.aurorae\n"
        f"theme=__aurorae__svg__{decoration}\n"
        "\n"
        "[ksplashrc][KSplash]\n"
        "Engine=KSplashQML\n"
        f"Theme={lf_id}\n"
    )

VARIANT_THEMES = {
    "caparazon": ("caparazon", "Caparazón", "caparazon", "Caparazón"),
    "light": ("caparazon-light", "Caparazón Claro", "caparazon-light", "CaparazónLight"),
    "perla": ("caparazon-perla", "Caparazón Perla", "caparazon-perla", "CaparazónPerla"),
}


# ---------------------------------------------------------------------------
# Utilidades de lectura KConfig / color / SVG
# ---------------------------------------------------------------------------


def parse_kconfig(text: str) -> dict[str, dict[str, str]]:
    sections: dict[str, dict[str, str]] = {}
    current: str | None = None
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            current = line[1:-1]
            sections.setdefault(current, {})
            continue
        if current is not None and "=" in line:
            key, value = line.split("=", 1)
            sections[current][key.strip()] = value.strip()
    return sections


def parse_ini(text: str) -> configparser.ConfigParser:
    parser = configparser.ConfigParser(interpolation=None)
    parser.optionxform = str  # type: ignore[assignment]
    parser.read_string(text)
    return parser


def parse_defaults(text: str) -> dict[tuple[str, str], dict[str, str]]:
    """Lee el formato KConfig de LookAndFeel: [archivo][sección]."""
    result: dict[tuple[str, str], dict[str, str]] = {}
    current: tuple[str, str] | None = None
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        match = re.match(r"^\[([^\]]+)\]\[([^\]]+)\]$", line)
        if match:
            current = (match.group(1), match.group(2))
            result.setdefault(current, {})
            continue
        if current is not None and "=" in line:
            key, value = line.split("=", 1)
            result[current][key.strip()] = value.strip()
    return result


def parse_csv_rgb(value: str) -> tuple[int, int, int]:
    parts = value.split(",")
    assert len(parts) == 3, f"color con alfa o formato inválido: {value!r}"
    channels: list[int] = []
    for part in parts:
        number = int(part.strip())
        assert 0 <= number <= 255
        channels.append(number)
    return channels[0], channels[1], channels[2]


def csv_to_hex(value: str) -> str:
    return "#{:02x}{:02x}{:02x}".format(*parse_csv_rgb(value))


def contrast(first: str, second: str) -> float:
    return contrast_ratio(first, second)


COLOR_GROUP_KEYS = {
    "BackgroundAlternate",
    "BackgroundNormal",
    "DecorationFocus",
    "DecorationHover",
    "ForegroundActive",
    "ForegroundInactive",
    "ForegroundLink",
    "ForegroundNegative",
    "ForegroundNeutral",
    "ForegroundNormal",
    "ForegroundPositive",
    "ForegroundVisited",
}

REQUIRED_COLOR_GROUPS = (
    "Colors:Window",
    "Colors:View",
    "Colors:Button",
    "Colors:Selection",
    "Colors:Tooltip",
    "Colors:Complementary",
    "Colors:Header",
    "Colors:Header][Inactive",
)

VARIANT_SPECS = (
    ("caparazon", "org.caparazon.shell.desktop", "Caparazón", "Caparazón", "Caparazón.colors"),
    (
        "light",
        "org.caparazon.shell.light.desktop",
        "Caparazón Claro",
        "CaparazónLight",
        "CaparazónLight.colors",
    ),
    (
        "perla",
        "org.caparazon.shell.perla.desktop",
        "Caparazón Perla",
        "CaparazónPerla",
        "CaparazónPerla.colors",
    ),
)


def svg_root(path: Path) -> ET.Element:
    root = ET.parse(path).getroot()
    assert root.tag == f"{SVG_NS}svg", f"{path} no es un SVG"
    return root


def svg_ids(path: Path) -> set[str]:
    root = svg_root(path)
    return {
        element.attrib["id"]
        for element in root.iter()
        if "id" in element.attrib
    }


def svg_by_id(path: Path) -> dict[str, ET.Element]:
    root = svg_root(path)
    return {
        element.attrib["id"]: element
        for element in root.iter()
        if "id" in element.attrib
    }


def svg_text(path: Path) -> str:
    if path.suffix == ".svgz":
        with gzip.open(path, "rt", encoding="utf-8") as handle:
            return handle.read()
    return path.read_text(encoding="utf-8")


def parse_svg_text(text: str) -> ET.Element:
    return ET.fromstring(text)


_INSTALLED_DATA_HOMES: dict[tuple[str, str, str], Path] = {}


def _install_variant_data_home(
    tmp_path: Path,
    variant: str,
    palette: dict[str, str] | None = None,
) -> Path:
    key = (
        str(tmp_path),
        variant,
        json.dumps(palette, sort_keys=True) if palette else "",
    )
    cached = _INSTALLED_DATA_HOMES.get(key)
    if cached is not None:
        return cached
    root = tmp_path / f"install-{variant}-{len(_INSTALLED_DATA_HOMES)}"
    root.mkdir(parents=True, exist_ok=True)
    env, _home, data_home, _config_home = make_env(root)
    if palette is not None and variant == "caparazon":
        cache = root / "xdg-cache" / "caparazon"
        cache.mkdir(parents=True, exist_ok=True)
        (cache / "colors.json").write_text(json.dumps(palette), encoding="utf-8")
    result = run_script(["--install"], env, root)
    assert result.returncode == 0, result.stderr
    _INSTALLED_DATA_HOMES[key] = data_home
    return data_home


def build_theme(
    tmp_path: Path,
    variant: str = "caparazon",
    *,
    theme_id: str | None = None,
    palette: dict[str, str] | None = None,
    light: bool | None = None,
) -> tuple[Path, dict[str, str]]:
    _ = theme_id, light
    info = VARIANT_INFO[variant]
    selected_palette = dict(palette or info["palette"])
    data_home = _install_variant_data_home(tmp_path, variant, palette)
    dest = data_home / "plasma" / "desktoptheme" / info["plasma_theme"]
    return dest, selected_palette


def build_aurorae(
    tmp_path: Path,
    variant: str = "caparazon",
    *,
    palette: dict[str, str] | None = None,
    light: bool | None = None,
) -> tuple[Path, dict[str, str]]:
    _ = light
    info = VARIANT_INFO[variant]
    selected_palette = dict(palette or info["palette"])
    data_home = _install_variant_data_home(tmp_path, variant, palette)
    dest = data_home / "aurorae" / "themes" / info["decoration"]
    return dest, selected_palette


def assert_flat_svg(path: Path) -> str:
    raw = path.read_text(encoding="utf-8")
    root = svg_root(path)
    forbidden_tags = {
        f"{SVG_NS}linearGradient",
        f"{SVG_NS}radialGradient",
        f"{SVG_NS}filter",
        f"{SVG_NS}feGaussianBlur",
        f"{SVG_NS}image",
        f"{SVG_NS}foreignObject",
        f"{SVG_NS}script",
    }
    for element in root.iter():
        assert element.tag not in forbidden_tags, f"{path}: {element.tag}"
    assert "blur(" not in raw.lower()
    assert "<linearGradient" not in raw
    assert "<radialGradient" not in raw
    assert "<filter" not in raw
    return raw


def assert_frame_ids(path: Path, prefix: str, radius: int, *, hint_prefix: str | None = None) -> None:
    ids = svg_ids(path)
    parts = (
        "topleft",
        "top",
        "topright",
        "left",
        "center",
        "right",
        "bottomleft",
        "bottom",
        "bottomright",
    )
    for part in parts:
        expected = f"{prefix}-{part}" if prefix else part
        assert expected in ids, f"{path}: falta id {expected}"
    hp = f"{prefix}-hint" if prefix else "hint"
    elements = svg_by_id(path)
    for key, dimension, expected_size in (
        (f"{hp}-top-margin", "height", radius),
        (f"{hp}-bottom-margin", "height", radius),
        (f"{hp}-left-margin", "width", radius),
        (f"{hp}-right-margin", "width", radius),
    ):
        assert key in elements, f"{path}: falta hint {key}"
        assert float(elements[key].attrib[dimension]) == expected_size


# ---------------------------------------------------------------------------
# Tema global / Look and Feel
# ---------------------------------------------------------------------------


@pytest.mark.parametrize("variant,lf_id,name,scheme,scheme_file", VARIANT_SPECS)
def test_look_and_feel_metadata_and_defaults(
    variant: str,
    lf_id: str,
    name: str,
    scheme: str,
    scheme_file: str,
) -> None:
    base = KDE / "look-and-feel" / lf_id
    metadata_path = base / "metadata.json"
    metadata = json.loads(metadata_path.read_text(encoding="utf-8"))
    assert metadata["KPackageStructure"] == "Plasma/LookAndFeel"
    plugin = metadata["KPlugin"]
    assert plugin["Id"] == lf_id
    assert plugin["Name"] == name
    assert plugin["License"] == "GPL-3.0-or-later"
    assert plugin["Version"]
    assert plugin["Description"]
    assert metadata["X-Plasma-APIVersion"] == "2"
    assert "Look and Feel" in metadata["Keywords"]

    defaults_path = base / "contents" / "defaults"
    defaults_text = defaults_path.read_text(encoding="utf-8")
    assert defaults_text == render_look_and_feel_defaults_expected(variant)
    defaults = parse_defaults(defaults_text)
    plasma_theme, _display, _theme_id, decoration = VARIANT_THEMES[variant]
    # Categorías: color, estilo/Plasma, iconos, punteros, sonidos, splash,
    # decoración de ventanas.
    assert defaults[("kdeglobals", "General")]["ColorScheme"] == scheme
    assert defaults[("kdeglobals", "KDE")]["widgetStyle"] == "Breeze"
    assert defaults[("kdeglobals", "Icons")]["Theme"] == VARIANT_INFO[variant]["canonical_icon"]
    assert defaults[("kdeglobals", "Sounds")]["Theme"] == "ocean"
    assert defaults[("plasmarc", "Theme")]["name"] == plasma_theme
    assert defaults[("kcminputrc", "Mouse")]["cursorTheme"] == "breeze_cursors"
    assert defaults[("kcminputrc", "Mouse")]["cursorSize"] == "24"
    assert defaults[("kwinrc", "org.kde.kdecoration2")]["library"] == "org.kde.kwin.aurorae"
    assert (
        defaults[("kwinrc", "org.kde.kdecoration2")]["theme"]
        == f"__aurorae__svg__{decoration}"
    )
    assert defaults[("ksplashrc", "KSplash")]["Engine"] == "KSplashQML"
    assert defaults[("ksplashrc", "KSplash")]["Theme"] == lf_id

    # Todo lo referenciado existe en el paquete fuente (Colloid + Caparazón).
    assert (KDE / "color-schemes" / scheme_file).is_file()
    colloid = KDE / "upstream" / "colloid"
    assert (colloid / "plasma" / "desktoptheme" / "Colloid-dark").is_dir()
    assert (colloid / "plasma" / "desktoptheme" / "Colloid-light").is_dir()
    assert (colloid / "aurorae" / "Colloid-dark-round").is_dir()
    assert (colloid / "aurorae" / "Colloid-light-round").is_dir()
    assert (KDE / "upstream" / "colloid" / "LICENSE").is_file()
    assert (KDE / "upstream" / "colloid" / "SOURCE.md").is_file()
    splash = base / "contents" / "splash" / "Splash.qml"
    assert splash.is_file()
    assert (base / "contents" / "splash" / "images" / "caparazon.svg").is_file()
    assert (base / "contents" / "previews" / "preview.png").is_file()
    # No se incluye layout para no pisar la disposición del usuario.
    assert not (base / "contents" / "layouts").exists()


@pytest.mark.parametrize("variant,lf_id,name,scheme,scheme_file", VARIANT_SPECS)
def test_splash_uses_theme_colors_and_caparazon_brand(
    variant: str,
    lf_id: str,
    name: str,
    scheme: str,
    scheme_file: str,
) -> None:
    base = KDE / "look-and-feel" / lf_id
    qml = (base / "contents" / "splash" / "Splash.qml").read_text(encoding="utf-8")
    assert "QtQuick.Controls" not in qml
    assert "Kirigami.Theme" in qml
    assert "images/caparazon.svg" in qml
    assert "RotationAnimator" in qml
    assert "OpacityAnimator" in qml
    assert "asynchronous: false" in qml
    assert "cache: true" in qml
    assert "duration: 900" in qml
    assert "duration: 120" in qml
    assert "duration: 100" in qml
    assert "running: true" in qml
    assert "onStageChanged" not in qml
    assert re.findall(r"#[0-9a-fA-F]{6}", qml) == []
    logo_copy = base / "contents" / "splash" / "images" / "caparazon.svg"
    assert logo_copy.read_bytes() == LOGO.read_bytes()
    assert "Caparazón Shell" in logo_copy.read_text(encoding="utf-8")

    preview = (base / "contents" / "previews" / "preview.png").read_bytes()
    assert preview.startswith(b"\x89PNG\r\n\x1a\n")
    width = int.from_bytes(preview[16:20], "big")
    height = int.from_bytes(preview[20:24], "big")
    assert width == 600 and height == 337


# ---------------------------------------------------------------------------
# Esquemas de color
# ---------------------------------------------------------------------------


@pytest.mark.parametrize("variant,lf_id,name,scheme,scheme_file", VARIANT_SPECS)
def test_color_scheme_is_valid_material3_opaque(
    tmp_path: Path,
    variant: str,
    lf_id: str,
    name: str,
    scheme: str,
    scheme_file: str,
) -> None:
    path = KDE / "color-schemes" / scheme_file
    text = path.read_text(encoding="utf-8")
    # El archivo estático debe coincidir con el que materializa el binario Go.
    info = VARIANT_INFO[variant]
    data_home = _install_variant_data_home(tmp_path, variant)
    generated = (data_home / "color-schemes" / scheme_file).read_text(
        encoding="utf-8"
    )
    assert text == generated
    sections = parse_kconfig(text)
    assert sections["General"]["ColorScheme"] == scheme
    assert sections["General"]["Name"] == info["display"]
    assert sections["KDE"]["contrast"] == "4"
    for group in REQUIRED_COLOR_GROUPS:
        assert group in sections, f"falta [{group}]"
        assert set(sections[group]) == COLOR_GROUP_KEYS, f"claves incompletas en {group}"
        for key in COLOR_GROUP_KEYS:
            parse_csv_rgb(sections[group][key])
        bg = csv_to_hex(sections[group]["BackgroundNormal"])
        fg = csv_to_hex(sections[group]["ForegroundNormal"])
        assert contrast(fg, bg) >= 4.5, f"{scheme} {group}: contraste {fg}/{bg}"

    # Foco y selección con el acento primario, todo opaco.
    primary = info["palette"]["primary"]
    assert csv_to_hex(sections["Colors:Window"]["DecorationFocus"]) == primary
    assert csv_to_hex(sections["Colors:Selection"]["BackgroundNormal"]) == primary
    assert csv_to_hex(sections["Colors:Selection"]["ForegroundNormal"]) == info["palette"]["fgPrimary"]
    assert contrast(
        csv_to_hex(sections["Colors:Selection"]["ForegroundNormal"]),
        csv_to_hex(sections["Colors:Selection"]["BackgroundNormal"]),
    ) >= 4.5
    # WM y efectos sin alfa.
    wm = sections["WM"]
    for key in (
        "activeBackground",
        "activeBlend",
        "activeForeground",
        "inactiveBackground",
        "inactiveBlend",
        "inactiveForeground",
    ):
        assert key in wm
        parse_csv_rgb(wm[key])
    assert contrast(csv_to_hex(wm["activeForeground"]), csv_to_hex(wm["activeBackground"])) >= 4.5
    for section in ("ColorEffects:Disabled", "ColorEffects:Inactive"):
        assert section in sections
        parse_csv_rgb(sections[section]["Color"])
    # Ningún valor RGB con alfa ni hexadecimal en un .colors.
    for section_name, values in sections.items():
        for key, value in values.items():
            if key == "Color" or key.startswith(("Background", "Decoration", "Foreground", "active", "inactive")):
                assert re.fullmatch(r"\d+,\d+,\d+", value), f"{section_name}.{key}={value}"
    assert re.search(r"#[0-9a-fA-F]{6}", text) is None


def test_base_dark_scheme_uses_caparazon_tokens() -> None:
    sections = parse_kconfig(
        (KDE / "color-schemes" / "Caparazón.colors").read_text(encoding="utf-8")
    )
    assert sections["Colors:Window"]["BackgroundNormal"] == "33,31,38"  # #211f26
    assert sections["Colors:Window"]["BackgroundAlternate"] == "43,41,48"  # #2b2930
    assert sections["Colors:View"]["BackgroundNormal"] == "20,18,24"  # #141218
    assert sections["Colors:Button"]["BackgroundNormal"] == "43,41,48"  # #2b2930
    assert sections["Colors:Window"]["ForegroundNormal"] == "230,224,233"  # #e6e0e9
    assert sections["Colors:Selection"]["BackgroundNormal"] == "208,188,255"  # #d0bcff
    assert sections["WM"]["activeBackground"] == "43,41,48"
    assert sections["WM"]["activeForeground"] == "230,224,233"
    all_hex = {
        csv_to_hex(value)
        for group in REQUIRED_COLOR_GROUPS
        for key, value in sections[group].items()
        if key.startswith(("Background", "Decoration", "Foreground"))
    }
    for token in ("#141218", "#211f26", "#2b2930", "#e6e0e9", "#d0bcff"):
        assert token in all_hex


def test_light_and_perla_have_light_surfaces() -> None:
    light = parse_kconfig(
        (KDE / "color-schemes" / "CaparazónLight.colors").read_text(encoding="utf-8")
    )
    perla = parse_kconfig(
        (KDE / "color-schemes" / "CaparazónPerla.colors").read_text(encoding="utf-8")
    )
    assert relative_luminance(csv_to_hex(light["Colors:Window"]["BackgroundNormal"])) > 0.8
    assert relative_luminance(csv_to_hex(perla["Colors:Window"]["BackgroundNormal"])) > 0.7
    assert csv_to_hex(light["Colors:View"]["BackgroundNormal"]) == "#fef7ff"
    assert csv_to_hex(perla["Colors:View"]["BackgroundNormal"]) == "#faf9f6"


# ---------------------------------------------------------------------------
# Tema Plasma
# ---------------------------------------------------------------------------


def test_desktoptheme_metadata_and_plasmarc(tmp_path: Path) -> None:
    base, palette = build_theme(tmp_path, "caparazon")
    metadata = json.loads((base / "metadata.json").read_text(encoding="utf-8"))
    assert metadata["KPackageStructure"] == "Plasma/Theme"
    assert metadata["X-Plasma-API"] == "5.0"
    plugin = metadata["KPlugin"]
    assert plugin["Id"] == "caparazon"
    assert plugin["Name"] == "Caparazón"
    assert plugin["License"] == "GPL-3.0-or-later"
    assert plugin["EnabledByDefault"] is True
    assert any(author["Name"] == "Vinceliuice" for author in plugin["Authors"])

    desktop = parse_ini((base / "metadata.desktop").read_text(encoding="utf-8"))
    entry = desktop["Desktop Entry"]
    assert entry["Name"] == "Caparazón"
    assert entry["X-KDE-PluginInfo-Name"] == "caparazon"
    assert entry["X-KDE-PluginInfo-EnabledByDefault"] == "true"
    assert entry["X-KDE-PluginInfo-Category"] == "Plasma Theme"
    assert entry["X-Plasma-API"] == "5.0"
    assert desktop["AdaptiveTransparency"]["enabled"] == "false"
    assert desktop["ContrastEffect"]["enabled"] == "false"

    plasmarc = parse_ini((base / "plasmarc").read_text(encoding="utf-8"))
    assert plasmarc["AdaptiveTransparency"]["enabled"] == "false"
    assert plasmarc["ContrastEffect"]["enabled"] == "false"

    colors = (base / "colors").read_text(encoding="utf-8")
    assert colors == (KDE / "color-schemes" / "Caparazón.colors").read_text(
        encoding="utf-8"
    )


@pytest.mark.parametrize(
    "variant,theme_id,display,scheme",
    (
        ("caparazon", "caparazon", "Caparazón", "Caparazón"),
        ("light", "caparazon-light", "Caparazón Claro", "CaparazónLight"),
        ("perla", "caparazon-perla", "Caparazón Perla", "CaparazónPerla"),
    ),
)
def test_desktoptheme_uses_complete_colloid_assets_recolored(
    tmp_path: Path,
    variant: str,
    theme_id: str,
    display: str,
    scheme: str,
) -> None:
    base, palette = build_theme(tmp_path, variant)
    assert json.loads((base / "metadata.json").read_text(encoding="utf-8"))[
        "KPlugin"
    ]["Id"] == theme_id

    # El tema base de Colloid trae el juego completo de widgets de Plasma
    # (no sólo unos pocos SVG hechos a mano).
    required = {
        "widgets/panel-background.svgz",
        "widgets/background.svgz",
        "widgets/tooltip.svgz",
        "widgets/button.svgz",
        "widgets/lineedit.svgz",
        "widgets/tasks.svgz",
        "widgets/listitem.svgz",
        "widgets/switch.svgz",
        "widgets/scrollbar.svgz",
        "widgets/checkmarks.svg",
        "widgets/arrows.svgz",
        "dialogs/background.svgz",
        "icons/applications.svgz",
    }
    for rel in required:
        assert (base / rel).is_file(), f"falta {rel}"
    assert len(list((base / "widgets").iterdir())) >= 30
    # Variante sólida de Colloid aplicada: sin capas translúcidas ni blur.
    assert not (base / "solid").exists()
    assert not (base / "translucent").exists()
    metadata = json.loads((base / "metadata.json").read_text(encoding="utf-8"))
    assert "blur" not in metadata["KPlugin"]["Description"].lower()

    # Todos los SVG/SVGZ generados son XML válido y conservan las clases
    # ColorScheme que KSvg recolorea con el esquema activo.
    svg_files = sorted(
        list(base.rglob("*.svg")) + list(base.rglob("*.svgz"))
    )
    assert len(svg_files) >= 60
    for path in svg_files:
        text = svg_text(path)
        parse_svg_text(text)

    panel_text = svg_text(base / "widgets" / "panel-background.svgz")
    panel = parse_svg_text(panel_text)
    ids = {element.attrib["id"] for element in panel.iter() if "id" in element.attrib}
    for expected in (
        "topleft",
        "top",
        "topright",
        "left",
        "center",
        "right",
        "bottomleft",
        "bottom",
        "bottomright",
        "thick-center",
        "mask-top",
        "mask-topleft",
        "hint-tile-center",
        "hint-top-margin",
        "hint-bottom-margin",
        "hint-left-margin",
        "hint-right-margin",
    ):
        assert expected in ids, f"{theme_id}: falta {expected} en panel-background"
    assert "current-color-scheme" in ids
    assert 'class="ColorScheme-Background"' in panel_text
    assert ".ColorScheme-Highlight" in panel_text
    # Los valores de respaldo del bloque <style> usan la paleta Caparazón.
    for role_key in ("surfaceContainer", "primary", "fgSurface"):
        assert palette[role_key] in panel_text, f"{theme_id}: {role_key}"
    # Ya no quedan los azules fijos de Breeze/Colloid como acento visible.
    for legacy_accent in ("#3daee9", "#3daee6", "#1e92ff", "#3476cf"):
        assert legacy_accent not in panel_text.lower()

    button_text = svg_text(base / "widgets" / "button.svgz")
    parse_svg_text(button_text)
    for cls in (
        "ColorScheme-ButtonBackground",
        "ColorScheme-ButtonHover",
        "ColorScheme-ButtonFocus",
        "ColorScheme-ViewBackground",
    ):
        assert cls in button_text, f"{theme_id}: {cls}"

    lineedit_text = svg_text(base / "widgets" / "lineedit.svgz")
    parse_svg_text(lineedit_text)
    for cls in (
        "ColorScheme-ViewBackground",
        "ColorScheme-ViewHover",
        "ColorScheme-ViewFocus",
    ):
        assert cls in lineedit_text, f"{theme_id}: {cls}"
    assert "#3daee6" not in lineedit_text.lower()

    # El archivo colors del tema coincide con su esquema estático.
    assert (base / "colors").read_text(encoding="utf-8") == (
        KDE / "color-schemes" / f"{scheme}.colors"
    ).read_text(encoding="utf-8")
    if variant == "light":
        assert palette["surface"] in lineedit_text
    if variant == "caparazon":
        assert "#d0bcff" in panel_text.lower()


def test_theme_light_template_uses_light_surfaces(tmp_path: Path) -> None:
    dark, _ = build_theme(tmp_path, "caparazon", theme_id="dark-test", light=False)
    light, light_palette = build_theme(tmp_path, "light", light=True)
    dark_panel = svg_text(dark / "widgets" / "panel-background.svgz")
    light_panel = svg_text(light / "widgets" / "panel-background.svgz")
    assert BASE_DARK["surfaceContainer"] in dark_panel
    assert light_palette["surfaceContainer"] in light_panel
    assert BASE_DARK["surfaceContainer"] not in light_panel
    # La plantilla clara conserva los recursos completos de Colloid.
    assert (light / "widgets" / "button.svgz").is_file()
    assert (light / "widgets" / "clock.svgz").is_file()


@pytest.mark.parametrize(
    "variant,theme_id,display,decoration",
    (
        ("caparazon", "caparazon", "Caparazón", "Caparazón"),
        ("light", "caparazon-light", "Caparazón Claro", "CaparazónLight"),
        ("perla", "caparazon-perla", "Caparazón Perla", "CaparazónPerla"),
    ),
)
def test_aurorae_metadata_and_layout_files(
    tmp_path: Path,
    variant: str,
    theme_id: str,
    display: str,
    decoration: str,
) -> None:
    base, palette = build_aurorae(tmp_path, variant)
    metadata = json.loads((base / "metadata.json").read_text(encoding="utf-8"))
    assert metadata["KPackageStructure"] == "KWin/Aurorae"
    plugin = metadata["KPlugin"]
    assert plugin["Id"] == decoration
    assert plugin["Name"] == display
    assert plugin["ServiceTypes"] == ["KWin/Aurorae"]
    assert plugin["License"] == "GPL-3.0-or-later"
    assert plugin["X-KDE-PluginInfo-blur"] is False

    desktop = parse_ini((base / "metadata.desktop").read_text(encoding="utf-8"))
    entry = desktop["Desktop Entry"]
    assert entry["Name"] == display
    assert entry["X-KDE-PluginInfo-Name"] == decoration
    assert entry["X-KDE-PluginInfo-blur"] == "false"
    assert entry["X-KDE-PluginInfo-EnabledByDefault"] == "true"

    rc_files = [path for path in base.iterdir() if path.name.endswith("rc")]
    assert [path.name for path in rc_files] == [f"{decoration}rc"]
    rc = parse_ini(rc_files[0].read_text(encoding="utf-8"))
    general = rc["General"]
    assert general["TitleAlignment"] == "Center"
    assert general["UseTextShadow"] == "false"
    assert general["Shadow"] == "false"
    assert general["Animation"] == "1"
    assert general["ActiveTextColor"] == rgb_xml(palette["fgSurface"])
    assert general["InactiveTextColor"] == rgb_xml(palette["fgSurfaceVariant"])
    layout = rc["Layout"]
    # Geometría de la decoración redondeada de Colloid (se conserva).
    assert layout["BorderLeft"] == "0"
    assert layout["BorderRight"] == "0"
    assert layout["BorderBottom"] == "0"
    assert layout["TitleHeight"] == "16"
    assert layout["ButtonWidth"] == "16"
    assert layout["ButtonHeight"] == "16"
    assert int(layout["PaddingTop"]) > 0
    assert int(layout["PaddingBottom"]) > 0
    assert int(layout["PaddingLeft"]) > 0
    assert int(layout["PaddingRight"]) > 0


def test_aurorae_decoration_svg_and_buttons(tmp_path: Path) -> None:
    base, palette = build_aurorae(tmp_path, "caparazon")
    decoration = base / "decoration.svg"
    raw = decoration.read_text(encoding="utf-8")
    root = parse_svg_text(raw)
    assert "current-color-scheme" in raw
    assert palette["primary"] in raw.lower()
    assert palette["surfaceContainer"] in raw.lower()
    ids = {
        element.attrib["id"]
        for element in root.iter()
        if "id" in element.attrib
    }
    for prefix in ("decoration", "decoration-inactive", "mask"):
        for part in (
            "topleft",
            "top",
            "topright",
            "left",
            "center",
            "right",
            "bottomleft",
            "bottom",
            "bottomright",
        ):
            assert f"{prefix}-{part}" in ids, f"falta {prefix}-{part}"
    for extra in (
        "shadow_active",
        "shadow_inactive",
        "shadow-hint-top-margin",
        "shadow-hint-bottom-margin",
    ):
        assert extra in ids, f"falta {extra}"

    for name in (
        "close",
        "maximize",
        "minimize",
        "restore",
        "keepabove",
        "keepbelow",
        "alldesktops",
    ):
        path = base / f"{name}.svg"
        assert path.is_file(), f"falta {name}.svg"
        button_raw = path.read_text(encoding="utf-8")
        button_root = parse_svg_text(button_raw)
        assert float(button_root.attrib.get("width", "0")) > 0
        assert float(button_root.attrib.get("height", "0")) > 0
        button_ids = {
            element.attrib["id"]
            for element in button_root.iter()
            if "id" in element.attrib
        }
        for state in ("active", "hover", "pressed", "inactive", "deactivated"):
            assert f"{state}-center" in button_ids, f"{name}: falta {state}-center"
        assert len(list(button_root.iter())) > 5


# ---------------------------------------------------------------------------
# Script sincronizador
# ---------------------------------------------------------------------------


def make_env(tmp_path: Path, *, path: str = "") -> tuple[dict[str, str], Path, Path, Path]:
    home = tmp_path / "home"
    data_home = tmp_path / "xdg-data"
    config_home = tmp_path / "xdg-config"
    cache_home = tmp_path / "xdg-cache"
    sys_share = tmp_path / "sys-share"
    for folder in (home, data_home, config_home, cache_home, sys_share):
        folder.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    for key in (
        "CAPARAZON_KDE_ICON_THEME",
        "CAPARAZON_KDE_CURSOR_THEME",
        "CAPARAZON_KDE_SOUND_THEME",
        "CAPARAZON_KDE_SOURCE",
    ):
        env.pop(key, None)
    env.update(
        {
            "HOME": str(home),
            "XDG_DATA_HOME": str(data_home),
            "XDG_CONFIG_HOME": str(config_home),
            "XDG_CACHE_HOME": str(cache_home),
            "XDG_DATA_DIRS": str(sys_share),
            "PATH": path,
            "CAPARAZON_KDE_SOURCE": str(KDE),
            "CAPARAZON_NO_SYSTEMCTL": "1",
            "LANG": "C.UTF-8",
            "LC_ALL": "C.UTF-8",
        }
    )
    return env, home, data_home, config_home


def run_script(
    args: list[str],
    env: dict[str, str],
    tmp_path: Path,
) -> subprocess.CompletedProcess[str]:
    _ = tmp_path
    return subprocess.run(
        [str(CAPARAZON_BIN), *args],
        env=env,
        cwd=str(REPOSITORY_ROOT),
        capture_output=True,
        text=True,
        timeout=120,
        check=False,
    )


def test_script_compiles_and_has_no_privileged_commands(tmp_path: Path) -> None:
    env, _home, _data_home, _config_home = make_env(tmp_path)
    result = run_script(["--print-config"], env, tmp_path)
    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)
    assert payload["variant"] == "caparazon"

    text = go_text()
    assert "plasma-apply-lookandfeel" in text
    assert "plasma-apply-colorscheme" in text
    assert "kwriteconfig6" in text
    assert "QtQuick.Controls" not in text
    assert "os.system" not in text


def test_print_config_outputs_json_without_writing(tmp_path: Path) -> None:
    env, _home, data_home, config_home = make_env(tmp_path)
    result = run_script(["--print-config"], env, tmp_path)
    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)
    assert payload["variant"] == "caparazon"
    assert payload["look_and_feel"]["id"] == "org.caparazon.shell.desktop"
    assert payload["color_scheme"]["name"] == "Caparazón"
    assert payload["plasma_theme"] == "caparazon"
    assert payload["plasma_theme_path"].endswith("/plasma/desktoptheme/caparazon")
    assert payload["window_decoration"]["library"] == "org.kde.kwin.aurorae"
    assert payload["window_decoration"]["theme"] == "__aurorae__svg__Caparazón"
    assert payload["window_decoration"]["path"].endswith("/aurorae/themes/Caparazón")
    assert payload["icon_theme"] == "breeze"
    assert payload["cursor_theme"] == "breeze_cursors"
    assert payload["sound_theme"] == "ocean"
    assert payload["splash_theme"] == "org.caparazon.shell.desktop"
    assert payload["external_apply_disabled"] is True

    kdeglobals = parse_kconfig(payload["kdeglobals"])
    assert kdeglobals["General"]["ColorScheme"] == "Caparazón"
    assert kdeglobals["KDE"]["widgetStyle"] == "Breeze"
    assert kdeglobals["Colors:Window"]["BackgroundNormal"] == "33,31,38"
    assert kdeglobals["Colors:View"]["BackgroundNormal"] == "20,18,24"
    assert kdeglobals["Colors:Selection"]["BackgroundNormal"] == "208,188,255"
    # --print-config no debe escribir nada.
    assert list(data_home.iterdir()) == []
    assert list(config_home.iterdir()) == []


@pytest.mark.parametrize(
    "variant,plasma_theme,decoration,scheme",
    (
        ("light", "caparazon-light", "CaparazónLight", "CaparazónLight"),
        ("perla", "caparazon-perla", "CaparazónPerla", "CaparazónPerla"),
    ),
)
def test_print_config_for_light_and_perla(
    tmp_path: Path,
    variant: str,
    plasma_theme: str,
    decoration: str,
    scheme: str,
) -> None:
    env, _home, data_home, config_home = make_env(tmp_path)
    result = run_script(["--print-config", "--variant", variant], env, tmp_path)
    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)
    assert payload["variant"] == variant
    assert payload["plasma_theme"] == plasma_theme
    assert payload["plasma_theme_path"].endswith(f"/plasma/desktoptheme/{plasma_theme}")
    assert payload["window_decoration"]["theme"] == f"__aurorae__svg__{decoration}"
    assert payload["window_decoration"]["path"].endswith(f"/aurorae/themes/{decoration}")
    assert payload["color_scheme"]["name"] == scheme
    assert list(data_home.iterdir()) == []
    assert list(config_home.iterdir()) == []


def test_install_sync_and_uninstall_in_temp_xdg(tmp_path: Path) -> None:
    env, _home, data_home, _config_home = make_env(tmp_path)
    # Simular Papirus-Dark, punteros y sonidos instalados.
    papirus = data_home / "icons" / "Papirus-Dark"
    papirus.mkdir(parents=True)
    (papirus / "index.theme").write_text("[Icon Theme]\nName=Papirus-Dark\n", encoding="utf-8")
    (data_home / "icons" / "breeze_cursors" / "cursors").mkdir(parents=True)
    (data_home / "sounds" / "ocean").mkdir(parents=True)

    result = run_script(["--install"], env, tmp_path)
    assert result.returncode == 0, result.stderr
    lf = data_home / "plasma" / "look-and-feel"
    for variant, lf_id, _name, scheme, _scheme_file in VARIANT_SPECS:
        base = lf / lf_id
        assert (base / "metadata.json").is_file()
        assert (base / "contents" / "defaults").is_file()
        assert (base / "contents" / "splash" / "Splash.qml").is_file()
        assert (data_home / "color-schemes" / f"{scheme}.colors").is_file()
        plasma_theme, _display, _theme_id, decoration = VARIANT_THEMES[variant]
        theme_dir = data_home / "plasma" / "desktoptheme" / plasma_theme
        assert (theme_dir / "widgets" / "panel-background.svgz").is_file()
        assert (theme_dir / "dialogs" / "background.svgz").is_file()
        assert (theme_dir / "icons" / "applications.svgz").is_file()
        assert not (theme_dir / "translucent").exists()
        assert not (theme_dir / "solid").exists()
        aurorae_dir = data_home / "aurorae" / "themes" / decoration
        assert (aurorae_dir / "decoration.svg").is_file()
        assert (aurorae_dir / f"{decoration}rc").is_file()
        defaults = parse_defaults(
            (base / "contents" / "defaults").read_text(encoding="utf-8")
        )
        assert defaults[("plasmarc", "Theme")]["name"] == plasma_theme
        assert (
            defaults[("kwinrc", "org.kde.kdecoration2")]["theme"]
            == f"__aurorae__svg__{decoration}"
        )
    installed_defaults = parse_defaults(
        (lf / "org.caparazon.shell.desktop" / "contents" / "defaults").read_text(
            encoding="utf-8"
        )
    )
    assert installed_defaults[("kdeglobals", "Icons")]["Theme"] == "Papirus-Dark"
    assert installed_defaults[("kdeglobals", "General")]["ColorScheme"] == "Caparazón"
    assert (data_home / "color-schemes" / "Caparazón.colors").read_text(
        encoding="utf-8"
    ) == (KDE / "color-schemes" / "Caparazón.colors").read_text(encoding="utf-8")
    assert (data_home / "plasma" / "desktoptheme" / "caparazon" / "colors").read_text(
        encoding="utf-8"
    ) == (data_home / "color-schemes" / "Caparazón.colors").read_text(encoding="utf-8")
    # El plugin QML de fondos de Caparazón se instala en el XDG del usuario.
    wallpaper_plugin = (
        data_home / "plasma" / "wallpapers" / "org.caparazon.shell.wallpaper"
    )
    assert (wallpaper_plugin / "metadata.json").is_file()
    assert (wallpaper_plugin / "contents" / "ui" / "main.qml").is_file()
    assert (wallpaper_plugin / "contents" / "ui" / "MediaLayer.qml").is_file()
    assert (wallpaper_plugin / "contents" / "config" / "main.xml").is_file()
    assert json.loads(
        (wallpaper_plugin / "metadata.json").read_text(encoding="utf-8")
    )["KPackageStructure"] == "Plasma/Wallpaper"

    # Sincronizar desde colors.json activo (estilo material por defecto).
    cache = tmp_path / "xdg-cache" / "caparazon"
    cache.mkdir(parents=True)
    palette = dict(BASE_DARK)
    palette["primary"] = "#99ccf9"
    palette["fgPrimary"] = "#003351"
    (cache / "colors.json").write_text(json.dumps(palette), encoding="utf-8")
    result = run_script(["--sync"], env, tmp_path)
    assert result.returncode == 0, result.stderr
    synced = parse_kconfig(
        (data_home / "color-schemes" / "Caparazón.colors").read_text(encoding="utf-8")
    )
    assert synced["Colors:Selection"]["BackgroundNormal"] == "153,204,249"
    assert synced["Colors:Selection"]["ForegroundNormal"] == "0,51,81"
    assert synced["Colors:Window"]["DecorationFocus"] == "153,204,249"
    theme_dir = data_home / "plasma" / "desktoptheme" / "caparazon"
    assert (theme_dir / "colors").read_text(encoding="utf-8") == (
        data_home / "color-schemes" / "Caparazón.colors"
    ).read_text(encoding="utf-8")
    # --sync también regenera los SVG de Caparazón y su Aurorae con la paleta.
    synced_panel = svg_text(theme_dir / "widgets" / "panel-background.svgz")
    assert "#99ccf9" in synced_panel
    assert "#d0bcff" not in synced_panel
    synced_decoration = (
        data_home / "aurorae" / "themes" / "Caparazón" / "decoration.svg"
    ).read_text(encoding="utf-8")
    assert "#99ccf9" in synced_decoration
    # Las variantes claro y Perla no se pisan con la paleta oscura.
    light = parse_kconfig(
        (data_home / "color-schemes" / "CaparazónLight.colors").read_text(encoding="utf-8")
    )
    assert light["Colors:Selection"]["BackgroundNormal"] == "103,80,164"

    # Resolución wallpaper + style.json.
    config_caparazon = tmp_path / "xdg-config" / "caparazon"
    config_caparazon.mkdir(parents=True)
    (config_caparazon / "style.json").write_text(
        json.dumps({"style": "oled", "paletteSource": "wallpaper"}),
        encoding="utf-8",
    )
    wallpaper_palette = dict(BASE_DARK)
    wallpaper_palette["primary"] = "#abcdef"
    wallpaper_palette["fgPrimary"] = "#101010"
    (cache / "colors-wallpaper-oled.json").write_text(
        json.dumps(wallpaper_palette), encoding="utf-8"
    )
    result = run_script(["--sync"], env, tmp_path)
    assert result.returncode == 0, result.stderr
    synced = parse_kconfig(
        (data_home / "color-schemes" / "Caparazón.colors").read_text(encoding="utf-8")
    )
    assert synced["Colors:Selection"]["BackgroundNormal"] == "171,205,239"
    assert "#abcdef" in svg_text(theme_dir / "widgets" / "panel-background.svgz")

    # Una paleta clara activa reconstruye caparazon con la plantilla clara.
    light_wallpaper = dict(BASE_LIGHT)
    light_wallpaper["primary"] = "#1188dd"
    (cache / "colors-wallpaper-oled.json").write_text(
        json.dumps(light_wallpaper), encoding="utf-8"
    )
    result = run_script(["--sync"], env, tmp_path)
    assert result.returncode == 0, result.stderr
    light_panel = svg_text(theme_dir / "widgets" / "panel-background.svgz")
    assert light_wallpaper["surfaceContainer"] in light_panel
    assert "#1188dd" in light_panel

    # Desinstalar sin tocar archivos ajenos.
    unrelated = data_home / "archivo-ajeno.txt"
    unrelated.write_text("no tocar\n", encoding="utf-8")
    result = run_script(["--uninstall"], env, tmp_path)
    assert result.returncode == 0, result.stderr
    assert unrelated.read_text(encoding="utf-8") == "no tocar\n"
    for variant, lf_id, _name, scheme, _scheme_file in VARIANT_SPECS:
        plasma_theme, _display, _theme_id, decoration = VARIANT_THEMES[variant]
        assert not (lf / lf_id).exists()
        assert not (data_home / "color-schemes" / f"{scheme}.colors").exists()
        assert not (data_home / "plasma" / "desktoptheme" / plasma_theme).exists()
        assert not (data_home / "aurorae" / "themes" / decoration).exists()
    assert not wallpaper_plugin.exists()


def test_sync_updates_active_caparazon_kdeglobals_for_splash(tmp_path: Path) -> None:
    """KColorScheme/KSplashQML lee kdeglobals, no solo Caparazón.colors."""
    env, _home, data_home, config_home = make_env(tmp_path)
    (config_home / "kdeglobals").write_text(
        "[General]\n"
        "ColorScheme=Caparazón\n"
        "KeepMe=1\n"
        "\n"
        "[Colors:Window]\n"
        "BackgroundNormal=1,2,3\n"
        "ForegroundNormal=4,5,6\n",
        encoding="utf-8",
    )
    (config_home / "ksplashrc").write_text(
        "[KSplash]\n"
        "Engine=KSplashQML\n"
        "Theme=org.caparazon.shell.desktop\n",
        encoding="utf-8",
    )
    config = config_home / "caparazon"
    config.mkdir(parents=True)
    (config / "style.json").write_text(
        json.dumps({"style": "oled", "paletteSource": "wallpaper"}),
        encoding="utf-8",
    )
    cache = tmp_path / "xdg-cache" / "caparazon"
    cache.mkdir(parents=True)
    wallpaper_palette = dict(BASE_DARK)
    wallpaper_palette["surface"] = "#101820"
    wallpaper_palette["surfaceContainer"] = "#1a222b"
    wallpaper_palette["primary"] = "#11aaee"
    wallpaper_palette["fgPrimary"] = "#001122"
    (cache / "colors-wallpaper-oled.json").write_text(
        json.dumps(wallpaper_palette), encoding="utf-8"
    )

    result = run_script(
        [
            "--sync",
            "--no-apply",
            "--palette-source",
            "wallpaper",
            "--style",
            "oled",
        ],
        env,
        tmp_path,
    )
    assert result.returncode == 0, result.stderr

    kdeglobals = parse_kconfig(
        (config_home / "kdeglobals").read_text(encoding="utf-8")
    )
    assert kdeglobals["General"]["ColorScheme"] == "Caparazón"
    assert kdeglobals["General"]["KeepMe"] == "1"
    assert kdeglobals["Colors:Window"]["BackgroundNormal"] == rgb_csv(
        wallpaper_palette["surfaceContainer"]
    )
    assert kdeglobals["Colors:View"]["BackgroundNormal"] == rgb_csv(
        wallpaper_palette["surface"]
    )
    assert kdeglobals["Colors:Selection"]["BackgroundNormal"] == rgb_csv(
        wallpaper_palette["primary"]
    )
    assert kdeglobals["Colors:Selection"]["ForegroundNormal"] == rgb_csv(
        wallpaper_palette["fgPrimary"]
    )
    assert kdeglobals["WM"]["activeBackground"] == rgb_csv(
        wallpaper_palette["surfaceContainerHigh"]
    )
    synced = parse_kconfig(
        (data_home / "color-schemes" / "Caparazón.colors").read_text(encoding="utf-8")
    )
    assert synced["Colors:Selection"]["BackgroundNormal"] == rgb_csv(
        wallpaper_palette["primary"]
    )
    # La selección de splash/ksplashrc no se pisa al sincronizar colores.
    ksplash = parse_kconfig(
        (config_home / "ksplashrc").read_text(encoding="utf-8")
    )
    assert ksplash["KSplash"]["Theme"] == "org.caparazon.shell.desktop"


@pytest.mark.parametrize("scheme", ("CaparazónLight", "BreezeDark"))
def test_sync_does_not_touch_non_dynamic_kdeglobals(
    tmp_path: Path, scheme: str
) -> None:
    env, _home, _data_home, config_home = make_env(tmp_path)
    stale = (
        "[General]\n"
        f"ColorScheme={scheme}\n"
        "\n"
        "[Colors:Window]\n"
        "BackgroundNormal=1,2,3\n"
    )
    kdeglobals_path = config_home / "kdeglobals"
    kdeglobals_path.write_text(stale, encoding="utf-8")
    cache = tmp_path / "xdg-cache" / "caparazon"
    cache.mkdir(parents=True)
    palette = dict(BASE_DARK)
    palette["primary"] = "#11aaee"
    (cache / "colors-wallpaper-oled.json").write_text(
        json.dumps(palette), encoding="utf-8"
    )
    result = run_script(
        [
            "--sync",
            "--no-apply",
            "--palette-source",
            "wallpaper",
            "--style",
            "oled",
        ],
        env,
        tmp_path,
    )
    assert result.returncode == 0, result.stderr
    assert kdeglobals_path.read_text(encoding="utf-8") == stale


def test_sync_accent_palette_updates_active_caparazon_kdeglobals(
    tmp_path: Path,
) -> None:
    env, _home, _data_home, config_home = make_env(tmp_path)
    kdeglobals_path = config_home / "kdeglobals"
    kdeglobals_path.write_text(
        "[General]\nColorScheme=Caparazón\n\n[Colors:Selection]\nBackgroundNormal=1,2,3\n",
        encoding="utf-8",
    )
    cache = tmp_path / "xdg-cache" / "caparazon"
    cache.mkdir(parents=True)
    accent = dict(BASE_DARK)
    accent["primary"] = "#336699"
    accent["fgPrimary"] = "#ffffff"
    (cache / "colors-oled.json").write_text(json.dumps(accent), encoding="utf-8")
    result = run_script(
        ["--sync", "--no-apply", "--palette-source", "accent", "--style", "oled"],
        env,
        tmp_path,
    )
    assert result.returncode == 0, result.stderr
    kdeglobals = parse_kconfig(kdeglobals_path.read_text(encoding="utf-8"))
    assert kdeglobals["General"]["ColorScheme"] == "Caparazón"
    assert kdeglobals["Colors:Selection"]["BackgroundNormal"] == "51,102,153"
    assert kdeglobals["Colors:View"]["BackgroundNormal"] == rgb_csv(
        accent["surface"]
    )


def test_install_falls_back_without_papirus(tmp_path: Path) -> None:
    env, _home, data_home, _config_home = make_env(tmp_path)
    result = run_script(["--install"], env, tmp_path)
    assert result.returncode == 0, result.stderr
    defaults = parse_defaults(
        (
            data_home
            / "plasma"
            / "look-and-feel"
            / "org.caparazon.shell.desktop"
            / "contents"
            / "defaults"
        ).read_text(encoding="utf-8")
    )
    assert defaults[("kdeglobals", "Icons")]["Theme"] == "breeze"
    assert defaults[("kdeglobals", "Sounds")]["Theme"] == "ocean"
    assert defaults[("kcminputrc", "Mouse")]["cursorTheme"] == "breeze_cursors"


def test_apply_generates_kdeglobals_and_preserves_user_keys(tmp_path: Path) -> None:
    env, _home, _data_home, config_home = make_env(tmp_path)
    existing = (
        "[General]\n"
        "ColorScheme=Old\n"
        "KeepMe=1\n"
        "\n"
        "[SomeApp]\n"
        "X=Y\n"
    )
    (config_home / "kdeglobals").write_text(existing, encoding="utf-8")
    result = run_script(["--install", "--apply", "--no-apply"], env, tmp_path)
    assert result.returncode == 0, result.stderr
    assert "aviso" not in result.stderr.lower()

    kdeglobals = parse_kconfig((config_home / "kdeglobals").read_text(encoding="utf-8"))
    assert kdeglobals["General"]["ColorScheme"] == "Caparazón"
    assert kdeglobals["General"]["KeepMe"] == "1"
    assert kdeglobals["SomeApp"]["X"] == "Y"
    assert kdeglobals["KDE"]["widgetStyle"] == "Breeze"
    assert kdeglobals["Icons"]["Theme"] == "breeze"
    assert kdeglobals["Sounds"]["Theme"] == "ocean"
    assert kdeglobals["Colors:Window"]["BackgroundNormal"] == "33,31,38"
    assert kdeglobals["Colors:Selection"]["BackgroundNormal"] == "208,188,255"
    assert kdeglobals["WM"]["activeForeground"] == "230,224,233"

    kwinrc = parse_kconfig((config_home / "kwinrc").read_text(encoding="utf-8"))
    assert kwinrc["org.kde.kdecoration2"]["library"] == "org.kde.kwin.aurorae"
    assert kwinrc["org.kde.kdecoration2"]["theme"] == "__aurorae__svg__Caparazón"
    plasmarc = parse_kconfig((config_home / "plasmarc").read_text(encoding="utf-8"))
    assert plasmarc["Theme"]["name"] == "caparazon"
    kcminputrc = parse_kconfig((config_home / "kcminputrc").read_text(encoding="utf-8"))
    assert kcminputrc["Mouse"]["cursorTheme"] == "breeze_cursors"
    assert kcminputrc["Mouse"]["cursorSize"] == "24"
    ksplashrc = parse_kconfig((config_home / "ksplashrc").read_text(encoding="utf-8"))
    assert ksplashrc["KSplash"]["Engine"] == "KSplashQML"
    assert ksplashrc["KSplash"]["Theme"] == "org.caparazon.shell.desktop"


def test_apply_without_install_fails_cleanly(tmp_path: Path) -> None:
    env, _home, _data_home, _config_home = make_env(tmp_path)
    result = run_script(["--apply", "--no-apply"], env, tmp_path)
    assert result.returncode == 1
    assert "no está instalado" in result.stderr


@pytest.mark.parametrize(
    "variant,scheme,primary",
    (
        ("light", "CaparazónLight", "103,80,164"),
        ("perla", "CaparazónPerla", "103,80,164"),
    ),
)
def test_light_and_perla_variants_apply_their_own_palette(
    tmp_path: Path, variant: str, scheme: str, primary: str
) -> None:
    env, _home, _data_home, config_home = make_env(tmp_path)
    result = run_script(
        ["--install", "--apply", "--no-apply", "--variant", variant],
        env,
        tmp_path,
    )
    assert result.returncode == 0, result.stderr
    kdeglobals = parse_kconfig((config_home / "kdeglobals").read_text(encoding="utf-8"))
    assert kdeglobals["General"]["ColorScheme"] == scheme
    assert kdeglobals["Colors:Selection"]["BackgroundNormal"] == primary
    assert (
        relative_luminance(
            csv_to_hex(kdeglobals["Colors:Window"]["BackgroundNormal"])
        )
        > 0.7
    )
    ksplashrc = parse_kconfig((config_home / "ksplashrc").read_text(encoding="utf-8"))
    assert ksplashrc["KSplash"]["Theme"] == f"org.caparazon.shell.{variant}.desktop"


def test_apply_commands_only_use_allowed_tools(tmp_path: Path) -> None:
    bin_dir = tmp_path / "fake-bin"
    bin_dir.mkdir()
    log = tmp_path / "commands.log"
    for tool in (
        "plasma-apply-lookandfeel",
        "plasma-apply-colorscheme",
        "kwriteconfig6",
    ):
        script = bin_dir / tool
        script.write_text(
            "#!/bin/sh\n"
            f'printf "%s %s\\n" "${{0##*/}}" "$*" >> "{log}"\n',
            encoding="utf-8",
        )
        script.chmod(0o755)
    env, _home, _data_home, _config_home = make_env(tmp_path, path=str(bin_dir))
    env["CAPARAZON_NO_SYSTEMCTL"] = "0"
    result = run_script(["--install", "--apply"], env, tmp_path)
    assert result.returncode == 0, result.stderr
    lines = log.read_text(encoding="utf-8").splitlines()
    tools = {line.split(" ", 1)[0] for line in lines}
    assert tools == {
        "plasma-apply-lookandfeel",
        "plasma-apply-colorscheme",
        "kwriteconfig6",
    }
    assert any(
        "plasma-apply-lookandfeel --apply org.caparazon.shell.desktop" in line
        for line in lines
    )
    assert any("plasma-apply-colorscheme Caparazón" in line for line in lines)
    assert any(
        "kwriteconfig6 --file kdeglobals --group General --key ColorScheme"
        in line
        for line in lines
    )
    assert all("sudo" not in line and "systemctl" not in line for line in lines)


def test_kconfig_merge_keeps_unrelated_sections(tmp_path: Path) -> None:
    env, _home, _data_home, config_home = make_env(tmp_path)
    existing = (
        "# comentario del usuario\n"
        "[General]\n"
        "ColorScheme=Old\n"
        "Keep=si\n"
        "\n"
        "[Icons]\n"
        "Theme=OldIcons\n"
        "\n"
        "[Otro]\n"
        "Clave=Valor\n"
    )
    (config_home / "kdeglobals").write_text(existing, encoding="utf-8")
    result = run_script(["--install", "--apply", "--no-apply"], env, tmp_path)
    assert result.returncode == 0, result.stderr
    merged = (config_home / "kdeglobals").read_text(encoding="utf-8")
    assert "# comentario del usuario" in merged
    sections = parse_kconfig(merged)
    assert sections["General"]["ColorScheme"] == "Caparazón"
    assert sections["General"]["Keep"] == "si"
    assert sections["Icons"]["Theme"] == "breeze"
    assert sections["Otro"]["Clave"] == "Valor"


# ---------------------------------------------------------------------------
# Coherencia de colores y documentación
# ---------------------------------------------------------------------------


def test_no_foreign_hardcoded_hex_in_caparazon_authored_assets() -> None:
    """Los archivos propios de Caparazón usan su paleta; Colloid conserva la suya."""
    allowed = set()
    for palette in (BASE_DARK, BASE_LIGHT, BASE_PERLA):
        allowed.update(value.lower() for value in palette.values())
    # Sello de marca reutilizado en el splash (assets/caparazon-logo.svg).
    allowed.update({"#111318", "#3d4452", "#ffffff"})
    logo_text = LOGO.read_text(encoding="utf-8")
    allowed.update(match.lower() for match in re.findall(r"#[0-9a-fA-F]{6}", logo_text))

    hex_re = re.compile(r"#[0-9a-fA-F]{6}\b")
    files = [
        path
        for path in KDE.rglob("*")
        if path.is_file()
        and path.suffix != ".png"
        and "upstream" not in path.parts
    ]
    files.append(DOCS)
    # El sincronizador contiene la tabla de equivalencias de los acentos
    # heredados de Colloid que sustituye por la paleta Caparazón.
    sync_allowed = allowed | {
        "#3daee9",
        "#3daee6",
        "#3476cf",
        "#1e92ff",
        "#3281ea",
        "#93cee9",
        "#9abbe7",
        "#2ecc71",
    }
    sources = go_sources()
    for path in files + sources:
        text = path.read_text(encoding="utf-8", errors="ignore")
        permitted = sync_allowed if path in sources else allowed
        for match in hex_re.findall(text):
            assert match.lower() in permitted, f"{path}: hex ajeno {match}"


def test_colloid_upstream_provenance_and_license() -> None:
    upstream = KDE / "upstream" / "colloid"
    license_text = (upstream / "LICENSE").read_text(encoding="utf-8")
    assert "GNU GENERAL PUBLIC LICENSE" in license_text
    assert "Version 3" in license_text
    source = (upstream / "SOURCE.md").read_text(encoding="utf-8")
    assert "github.com/vinceliuice/Colloid-kde" in source
    assert "b768904" in source
    assert "GPL-3.0" in source or "GPLv3" in source
    assert (upstream / "AUTHORS").is_file()
    # Reimplementación/adaptación propia: el sincronizador parte de upstream.
    script = go_text()
    assert "upstream/colloid" in script
    assert "Colloid-dark" in script
    assert "Colloid-light" in script


@pytest.mark.parametrize(
    "variant,theme_id,display,scheme",
    (
        ("caparazon", "caparazon", "Caparazón", "Caparazón"),
        ("light", "caparazon-light", "Caparazón Claro", "CaparazónLight"),
        ("perla", "caparazon-perla", "Caparazón Perla", "CaparazónPerla"),
    ),
)
def test_theme_svg_style_blocks_use_variant_palette(
    tmp_path: Path,
    variant: str,
    theme_id: str,
    display: str,
    scheme: str,
) -> None:
    base, palette = build_theme(tmp_path, variant)
    key_files = (
        "widgets/panel-background.svgz",
        "widgets/background.svgz",
        "dialogs/background.svgz",
        "widgets/button.svgz",
        "widgets/lineedit.svgz",
        "widgets/tooltip.svgz",
    )
    for rel in key_files:
        text = svg_text(base / rel)
        assert palette["primary"] in text, f"{theme_id} {rel}: primary"
        if rel != "widgets/lineedit.svgz":
            assert palette["surfaceContainer"] in text, f"{theme_id} {rel}: background"
    lineedit = svg_text(base / "widgets" / "lineedit.svgz")
    assert palette["surface"] in lineedit
    # Ningún SVG generado conserva los acentos azules fijos de Breeze.
    for path in list(base.rglob("*.svg")) + list(base.rglob("*.svgz")):
        text = svg_text(path).lower()
        for legacy in ("#3daee9", "#3daee6", "#1e92ff", "#3476cf"):
            assert legacy not in text, f"{path}: acento heredado {legacy}"


def test_docs_explain_architecture_fallbacks_and_install() -> None:
    docs = DOCS.read_text(encoding="utf-8")
    for needle in (
        "org.caparazon.shell.desktop",
        "caparazon-kde-theme",
        "Papirus-Dark",
        "Aurorae",
        "fallback",
        "--install",
        "--sync",
        "--apply",
        "--uninstall",
        "kdeglobals",
        "Splash.qml",
        "GPL-3.0",
        "org.caparazon.shell.wallpaper",
        "caparazon-kde-wallpaper",
    ):
        assert needle in docs
    readme = (KDE / "README.md").read_text(encoding="utf-8")
    assert "Papirus" in readme
    assert "caparazon-kde-theme" in readme


def test_installer_integrates_the_kde_theme() -> None:
    """El instalador instala, sincroniza y desinstala el tema con Caparazón."""
    installer = (REPOSITORY_ROOT / "install.sh").read_text(encoding="utf-8")

    assert 'KDE_THEME_SOURCE="$REPO/integration/kde"' in installer
    assert "scripts/build-backend.sh" in installer
    assert "install_kde_theme()" in installer
    assert "--install --sync --no-apply" in installer
    assert "caparazon-kde-theme" in installer
    assert "remove_kde_theme" in installer
    assert '"$REPO/integration/kde"' in installer
    assert "Configuracion del Sistema > Tema global > Caparazón" in installer
