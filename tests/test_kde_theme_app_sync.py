"""Sincronización del tema de apps (Kvantum/GTK/Qt) con la paleta activa de Caparazón."""

from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path

import pytest

from tests.support.backend import backend_binary

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
KDE = REPOSITORY_ROOT / "integration" / "kde"
CAPARAZON_BIN = backend_binary("caparazon-kde-theme")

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


def make_env(tmp_path: Path) -> tuple[dict[str, str], Path, Path]:
    home = tmp_path / "home"
    data_home = tmp_path / "xdg-data"
    config_home = tmp_path / "xdg-config"
    cache_home = tmp_path / "xdg-cache"
    for folder in (home, data_home, config_home, cache_home):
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
            "XDG_DATA_DIRS": str(tmp_path / "sys-share"),
            "PATH": "",
            "CAPARAZON_KDE_SOURCE": str(KDE),
            "CAPARAZON_NO_SYSTEMCTL": "1",
            "LANG": "C.UTF-8",
            "LC_ALL": "C.UTF-8",
        }
    )
    return env, config_home, cache_home


def run_caparazon(args: list[str], env: dict[str, str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [str(CAPARAZON_BIN), *args],
        env=env,
        cwd=str(REPOSITORY_ROOT),
        capture_output=True,
        text=True,
        timeout=120,
        check=False,
    )


def custom_palette(**overrides: str) -> dict[str, str]:
    palette = dict(BASE_DARK)
    palette.update(overrides)
    return palette


APP_OUTPUTS = (
    ("gtk-3.0", "colors.css"),
    ("gtk-4.0", "colors.css"),
    ("Kvantum", "matugen", "matugen.kvconfig"),
    ("Kvantum", "matugen", "matugen.svg"),
    ("qt5ct", "colors", "matugen.conf"),
    ("qt6ct", "colors", "matugen.conf"),
)


@pytest.mark.parametrize(
    "style,source,palette_file,palette",
    (
        (
            "oled",
            "wallpaper",
            "colors-wallpaper-oled.json",
            custom_palette(
                surface="#000000",
                surfaceContainerLowest="#000000",
                surfaceContainerLow="#050505",
                surfaceContainer="#0a0a0a",
                surfaceContainerHigh="#161616",
                surfaceContainerHighest="#252525",
                fgSurface="#f3e5ea",
                fgSurfaceVariant="#cdbcc4",
                outline="#807078",
                outlineVariant="#3a3038",
                primary="#ffd8eb",
                fgPrimary="#3a1126",
                secondary="#e8c7d6",
                tertiary="#d4a6bd",
                error="#ffb4ab",
                errorContainer="#93000a",
                fgErrorContainer="#ffdad6",
            ),
        ),
        (
            "material",
            "accent",
            "colors.json",
            custom_palette(
                surface="#102030",
                surfaceContainer="#203040",
                surfaceContainerHigh="#304050",
                fgSurface="#f0f0f0",
                primary="#55aaff",
                fgPrimary="#001122",
            ),
        ),
        (
            "perla",
            "accent",
            "colors-perla.json",
            custom_palette(
                surface="#faf9f6",
                surfaceContainerLowest="#ffffff",
                surfaceContainerLow="#f4f2ed",
                surfaceContainer="#edeae4",
                surfaceContainerHigh="#e5e1da",
                surfaceContainerHighest="#dbd6cd",
                fgSurface="#1c1b19",
                fgSurfaceVariant="#56534d",
                outline="#9b968c",
                outlineVariant="#d6d1c7",
                primary="#7a5c9e",
                fgPrimary="#ffffff",
                secondary="#625b71",
                tertiary="#7d5260",
                error="#b3261e",
                errorContainer="#f9dedc",
                fgErrorContainer="#410e0b",
            ),
        ),
        (
            "mamba-negra",
            "accent",
            "colors-mamba-negra.json",
            custom_palette(
                surface="#000000",
                surfaceContainerLowest="#000000",
                surfaceContainerLow="#000000",
                surfaceContainer="#000000",
                surfaceContainerHigh="#161616",
                surfaceContainerHighest="#1e1e1e",
                outline="#6e6e6e",
                outlineVariant="#2a2a2a",
                primary="#d0a0ff",
                fgPrimary="#221133",
                fgSurface="#ebe0f0",
                fgSurfaceVariant="#c0b0c8",
            ),
        ),
    ),
)
def test_sync_renders_app_theme_from_active_palette(
    tmp_path: Path,
    style: str,
    source: str,
    palette_file: str,
    palette: dict[str, str],
) -> None:
    env, config_home, cache_home = make_env(tmp_path)
    caparazon_config = config_home / "caparazon"
    caparazon_config.mkdir(parents=True)
    (caparazon_config / "style.json").write_text(
        json.dumps({"style": style, "paletteSource": source}),
        encoding="utf-8",
    )
    cache = cache_home / "caparazon"
    cache.mkdir(parents=True)
    (cache / palette_file).write_text(json.dumps(palette), encoding="utf-8")

    result = run_caparazon(["--sync", "--no-apply"], env)

    assert result.returncode == 0, result.stderr
    outputs = {}
    for parts in APP_OUTPUTS:
        path = config_home.joinpath(*parts)
        assert path.is_file(), f"falta {path}"
        text = path.read_text(encoding="utf-8")
        assert "{{colors." not in text
        outputs[parts[0] + "/" + parts[-1]] = text

    gtk3 = outputs["gtk-3.0/colors.css"]
    gtk4 = outputs["gtk-4.0/colors.css"]
    for text in (gtk3, gtk4):
        assert f"@define-color theme_bg_color_breeze {palette['surface']};" in text
        assert f"@define-color theme_fg_color_breeze {palette['fgSurface']};" in text
        assert (
            f"@define-color theme_selected_bg_color_breeze {palette['primary']};"
            in text
        )
        assert (
            f"@define-color theme_selected_fg_color_breeze {palette['fgPrimary']};"
            in text
        )
        assert (
            f"@define-color theme_unfocused_fg_color_breeze {palette['fgSurface']};"
            in text
        )
        assert f"@define-color borders_breeze {palette['outlineVariant']};" in text
        assert (
            "@define-color content_view_bg_breeze "
            f"{palette['surfaceContainerLowest']};" in text
        )

    kvconfig = outputs["Kvantum/matugen.kvconfig"]
    assert f"window.color={palette['surface']}" in kvconfig
    assert f"base.color={palette['surfaceContainer']}" in kvconfig
    assert f"button.color={palette['surfaceContainerHigh']}" in kvconfig
    assert f"highlight.color={palette['primary']}" in kvconfig
    assert f"highlight.text.color={palette['fgPrimary']}" in kvconfig
    assert f"text.color={palette['fgSurface']}" in kvconfig
    assert f"tooltip.text.color={palette['fgSurface']}" in kvconfig
    assert f"link.visited.color={palette['tertiary']}" in kvconfig
    if palette["primary"] != BASE_DARK["primary"]:
        assert BASE_DARK["primary"] not in kvconfig

    matugen_svg = outputs["Kvantum/matugen.svg"]
    assert palette["surfaceContainerHigh"] in matugen_svg
    assert palette["primary"] in matugen_svg
    assert palette["fgSurface"] in matugen_svg

    for name in ("qt5ct/matugen.conf", "qt6ct/matugen.conf"):
        text = outputs[name]
        assert "[ColorScheme]" in text
        assert palette["surface"] in text
        assert palette["fgSurface"] in text
        assert palette["primary"] in text


def test_sync_prefers_user_app_theme_templates(tmp_path: Path) -> None:
    env, config_home, cache_home = make_env(tmp_path)
    templates = config_home / "caparazon" / "app-theme" / "templates"
    templates.mkdir(parents=True)
    (templates / "gtk3-colors.css.tmpl").write_text(
        "bg={{colors.surface.dark.hex}} fg={{colors.on_surface.light.hex}}\n",
        encoding="utf-8",
    )
    palette = custom_palette(surface="#123456", fgSurface="#abcdef")
    cache = cache_home / "caparazon"
    cache.mkdir(parents=True)
    (cache / "colors.json").write_text(json.dumps(palette), encoding="utf-8")

    result = run_caparazon(["--sync", "--no-apply"], env)

    assert result.returncode == 0, result.stderr
    gtk3 = (config_home / "gtk-3.0" / "colors.css").read_text(encoding="utf-8")
    assert gtk3 == "bg=#123456 fg=#abcdef\n"
    # Las plantillas que no están en la configuración del usuario salen del repo.
    assert (config_home / "qt6ct" / "colors" / "matugen.conf").is_file()


def test_install_also_syncs_app_theme_from_wallpaper_palette(tmp_path: Path) -> None:
    env, config_home, cache_home = make_env(tmp_path)
    caparazon_config = config_home / "caparazon"
    caparazon_config.mkdir(parents=True)
    (caparazon_config / "style.json").write_text(
        json.dumps({"style": "oled", "paletteSource": "wallpaper"}),
        encoding="utf-8",
    )
    palette = custom_palette(
        surface="#000000",
        surfaceContainer="#111111",
        surfaceContainerHigh="#202020",
        fgSurface="#f5f5f5",
        primary="#ffcc00",
        fgPrimary="#332200",
    )
    cache = cache_home / "caparazon"
    cache.mkdir(parents=True)
    (cache / "colors-wallpaper-oled.json").write_text(
        json.dumps(palette), encoding="utf-8"
    )

    result = run_caparazon(["--install"], env)

    assert result.returncode == 0, result.stderr
    kvconfig = (
        config_home / "Kvantum" / "matugen" / "matugen.kvconfig"
    ).read_text(encoding="utf-8")
    assert "window.color=#000000" in kvconfig
    assert "highlight.color=#ffcc00" in kvconfig
    assert "text.color=#f5f5f5" in kvconfig
    gtk3 = (config_home / "gtk-3.0" / "colors.css").read_text(encoding="utf-8")
    assert "@define-color theme_bg_color_breeze #000000;" in gtk3


def test_missing_role_falls_back_to_variant_palette(tmp_path: Path) -> None:
    env, config_home, cache_home = make_env(tmp_path)
    cache = cache_home / "caparazon"
    cache.mkdir(parents=True)
    (cache / "colors.json").write_text(
        json.dumps({"surface": "#010203", "primary": "#a1b2c3"}),
        encoding="utf-8",
    )

    result = run_caparazon(["--sync", "--no-apply"], env)

    assert result.returncode == 0, result.stderr
    gtk3 = (config_home / "gtk-3.0" / "colors.css").read_text(encoding="utf-8")
    assert "theme_bg_color_breeze #010203;" in gtk3
    assert "theme_selected_bg_color_breeze #a1b2c3;" in gtk3
    # error_container no venía en el JSON: se usa el respaldo de la variante.
    assert f"error_color_insensitive_breeze {BASE_DARK['errorContainer']};" in gtk3
