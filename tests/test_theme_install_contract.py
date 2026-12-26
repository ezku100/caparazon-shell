"""Contrato de la integración de Caparazón con el motor accent-theme."""

from __future__ import annotations

import json
import os
import re
import shutil
import stat
import subprocess
import tomllib
from pathlib import Path
from typing import TYPE_CHECKING, cast

import pytest

if TYPE_CHECKING:
    from collections.abc import Mapping

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
THEME_DIR = REPOSITORY_ROOT / "integration" / "theme"
TEMPLATE_FILE = THEME_DIR / "quickshell-matugen.json"
DESCRIPTOR_FILE = THEME_DIR / "accent-theme.toml"
TOKENS_FILE = THEME_DIR / "required-tokens.txt"
INSTALLER = REPOSITORY_ROOT / "install.sh"
PALETTE_QML = REPOSITORY_ROOT / "theme" / "MatugenPalette.qml"
ENGINE_REPOSITORY = "https://github.com/ezku100/accent-theme.git"
ADAPTER_PROPERTY_PATTERN = re.compile(r"^\s+property string (\w+):", re.MULTILINE)

FAKE_ENGINE_INSTALLER = """#!/bin/bash
set -euo pipefail
SOURCE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ACTION="${1:-instalar}"
MARKER="$HOME/.local/share/accent-theme/fake-engine-marker"
case "$ACTION" in
    instalar)
        mkdir -p "$HOME/.local/bin" "$HOME/.local/share/accent-theme"
        cp "$SOURCE/accent-theme" "$HOME/.local/bin/accent-theme"
        chmod 0755 "$HOME/.local/bin/accent-theme"
        printf 'instalado\\n' > "$MARKER"
        ;;
    desinstalar)
        rm -f "$HOME/.local/bin/accent-theme"
        printf 'desinstalado\\n' > "$MARKER"
        ;;
    *)
        exit 2
        ;;
esac
"""

FAKE_ENGINE_CLI = """#!/usr/bin/env python3
import json
import os
import shutil
import sys
import tomllib
from pathlib import Path

HOME = Path(os.environ["HOME"])
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME", HOME / ".config"))
REGISTRY = CONFIG / "accent-theme"


def register(app, descriptor):
    path = Path(descriptor)
    values = tomllib.loads(path.read_text(encoding="utf-8"))
    template_name = Path(values["input_path"]).name
    source = path.parent / template_name
    installed = REGISTRY / "templates" / app / template_name
    installed.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(source, installed)
    output = Path(os.path.expanduser(values["output_path"]))
    descriptor_dir = REGISTRY / "templates.d"
    descriptor_dir.mkdir(parents=True, exist_ok=True)
    (descriptor_dir / f"{app}.toml").write_text(
        "name = " + json.dumps(values["name"]) + "\\n"
        + "input_path = " + json.dumps(str(installed)) + "\\n"
        + "output_path = " + json.dumps(str(output)) + "\\n",
        encoding="utf-8",
    )


def generate():
    for descriptor in sorted((REGISTRY / "templates.d").glob("*.toml")):
        values = tomllib.loads(descriptor.read_text(encoding="utf-8"))
        template = Path(values["input_path"])
        output = Path(os.path.expanduser(values["output_path"]))
        output.parent.mkdir(parents=True, exist_ok=True)
        try:
            payload = json.loads(template.read_text(encoding="utf-8"))
        except json.JSONDecodeError:
            output.write_text("generado\\n", encoding="utf-8")
            continue
        rendered = {key: "#112233" for key in payload}
        output.write_text(json.dumps(rendered, indent=2) + "\\n", encoding="utf-8")


def main(argv):
    if argv[0] == "register":
        register(argv[2], argv[4])
        return 0
    if argv[0] == "generate":
        generate()
        return 0
    return 2


raise SystemExit(main(sys.argv[1:]))
"""


def run_git(repository: Path, *arguments: str) -> None:
    """Ejecuta git en el repositorio indicado."""
    git = shutil.which("git") or "git"
    _ = subprocess.run(  # noqa: S603
        [git, "-C", str(repository), *arguments],
        check=True,
    )


def make_fake_engine(tmp_path: Path) -> Path:
    """Crea un repositorio Git local que imita al motor accent-theme."""
    source = tmp_path / "engine"
    source.mkdir()
    installer = source / "install.sh"
    _ = installer.write_text(FAKE_ENGINE_INSTALLER, encoding="utf-8")
    installer.chmod(installer.stat().st_mode | stat.S_IXUSR)
    cli = source / "accent-theme"
    _ = cli.write_text(FAKE_ENGINE_CLI, encoding="utf-8")
    cli.chmod(cli.stat().st_mode | stat.S_IXUSR)
    git = shutil.which("git") or "git"
    _ = subprocess.run([git, "init", "--quiet", str(source)], check=True)  # noqa: S603
    run_git(source, "add", "-A")
    run_git(
        source,
        "-c",
        "user.email=contrato@accent-theme.test",
        "-c",
        "user.name=Contrato",
        "commit",
        "--quiet",
        "-m",
        "motor falso",
    )
    return source


def isolated_environment(
    tmp_path: Path,
    *,
    engine_repository: Path,
) -> dict[str, str]:
    """Prepara un HOME aislado con el motor local como repositorio remoto."""
    home = tmp_path / "home"
    home.mkdir()
    return {
        "HOME": str(home),
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
        "XDG_CONFIG_HOME": str(home / ".config"),
        "XDG_DATA_HOME": str(home / ".local" / "share"),
        "XDG_CACHE_HOME": str(home / ".cache"),
        "XDG_RUNTIME_DIR": str(tmp_path / "runtime"),
        "ACCENT_THEME_REPO": str(engine_repository),
        # Este contrato es de Plasma: sin esto el instalador deduce el
        # compositor de los procesos vivos y la prueba dependería de en qué
        # sesión esté la máquina.
        "CAPARAZON_COMPOSITOR": "kde",
    }


def run_installer(
    action: str,
    environ: Mapping[str, str],
) -> subprocess.CompletedProcess[str]:
    """Ejecuta el instalador de Caparazón con la acción indicada."""
    return subprocess.run(  # noqa: S603
        [str(INSTALLER), action],
        capture_output=True,
        text=True,
        timeout=300,
        check=False,
        env=dict(environ),
    )


def test_installer_does_not_duplicate_an_existing_shell(tmp_path: Path) -> None:
    if shutil.which("git") is None:
        pytest.skip("git no disponible")
    engine = make_fake_engine(tmp_path)
    environ = isolated_environment(tmp_path, engine_repository=engine)
    home = tmp_path / "home"
    existing = home / "Projects" / "caparazon-shell"
    (existing / "scripts").mkdir(parents=True)
    _ = (existing / "shell.qml").write_text(
        "// shell del clon\n",
        encoding="utf-8",
    )
    launcher = existing / "scripts" / "caparazon-shell"
    _ = launcher.write_text("#!/bin/sh\nexit 0\n", encoding="utf-8")
    launcher.chmod(0o755)
    unit_dir = home / ".config" / "systemd" / "user"
    unit_dir.mkdir(parents=True)
    _ = (unit_dir / "caparazon-shell.service").write_text(
        f"[Service]\nExecStart={launcher}\n",
        encoding="utf-8",
    )

    result = run_installer("instalar", environ)

    assert result.returncode == 0, result.stderr
    assert (
        existing / "shell.qml"
    ).read_text(encoding="utf-8") == "// shell del clon\n"
    assert not (home / ".config" / "quickshell" / "caparazon").exists()
    unit = (
        home / ".config" / "systemd" / "user" / "caparazon-shell.service"
    ).read_text(encoding="utf-8")
    assert str(existing) in unit


def test_installer_removes_stale_autostart_entries(tmp_path: Path) -> None:
    """Un resto del ``.desktop`` en autostart abre una segunda shell."""
    if shutil.which("git") is None:
        pytest.skip("git no disponible")
    engine = make_fake_engine(tmp_path)
    environ = isolated_environment(tmp_path, engine_repository=engine)
    home = tmp_path / "home"
    autostart = home / ".config" / "autostart"
    autostart.mkdir(parents=True)
    stale = autostart / "caparazon.desktop.bak.20260101-000000"
    _ = stale.write_text("[Desktop Entry]\n", encoding="utf-8")

    result = run_installer("instalar", environ)

    assert result.returncode == 0, result.stderr
    assert not stale.exists()


def test_installer_registers_the_global_menu_shortcut(tmp_path: Path) -> None:
    if shutil.which("git") is None:
        pytest.skip("git no disponible")
    engine = make_fake_engine(tmp_path)
    environ = isolated_environment(tmp_path, engine_repository=engine)

    result = run_installer("instalar", environ)

    assert result.returncode == 0, result.stderr
    home = tmp_path / "home"
    desktop = (
        home / ".local" / "share" / "applications" / "net.local.quickshell-2.desktop"
    )
    assert desktop.is_file()
    content = desktop.read_text(encoding="utf-8")
    assert "ipc call menu toggle" in content
    assert str(home / ".config" / "quickshell" / "caparazon") in content
    shortcuts = (home / ".config" / "kglobalshortcutsrc").read_text(encoding="utf-8")
    assert "[services][net.local.quickshell-2.desktop]" in shortcuts
    assert "_launch=Meta" in shortcuts


def test_installer_frees_meta_from_the_plasma_launcher(tmp_path: Path) -> None:
    """Meta no puede estar en dos acciones: KGlobalAccel no dispara ninguna."""
    if shutil.which("git") is None:
        pytest.skip("git no disponible")
    engine = make_fake_engine(tmp_path)
    environ = isolated_environment(tmp_path, engine_repository=engine)
    home = tmp_path / "home"
    config = home / ".config"
    config.mkdir(parents=True)
    shortcuts = config / "kglobalshortcutsrc"
    shortcuts.write_text(
        "[plasmashell]\n"
        "activate application launcher=Meta\\tAlt+F1,Meta\\tAlt+F1,Lanzador\n"
        "other action=Ctrl+Space,Ctrl+Space,Otra\n",
        encoding="utf-8",
    )

    result = run_installer("instalar", environ)

    assert result.returncode == 0, result.stderr
    content = shortcuts.read_text(encoding="utf-8")
    assert "activate application launcher=Alt+F1," in content
    assert "_launch=Meta" in content
    # El resto de atajos de plasmashell no se toca.
    assert "other action=Ctrl+Space,Ctrl+Space,Otra" in content


def test_installer_keeps_a_custom_plasma_launcher_shortcut(tmp_path: Path) -> None:
    """Si el lanzador ya no usa Meta, no se le cambia el atajo."""
    if shutil.which("git") is None:
        pytest.skip("git no disponible")
    engine = make_fake_engine(tmp_path)
    environ = isolated_environment(tmp_path, engine_repository=engine)
    home = tmp_path / "home"
    config = home / ".config"
    config.mkdir(parents=True)
    shortcuts = config / "kglobalshortcutsrc"
    shortcuts.write_text(
        "[plasmashell]\n"
        "activate application launcher=Ctrl+Space,Ctrl+Space,Lanzador\n",
        encoding="utf-8",
    )

    result = run_installer("instalar", environ)

    assert result.returncode == 0, result.stderr
    content = shortcuts.read_text(encoding="utf-8")
    assert "activate application launcher=Ctrl+Space,Ctrl+Space,Lanzador" in content
    assert "_launch=Meta" in content


def test_template_publishes_every_required_token() -> None:
    template = cast(
        "dict[str, str]",
        json.loads(TEMPLATE_FILE.read_text(encoding="utf-8")),
    )
    tokens = TOKENS_FILE.read_text(encoding="utf-8").split()

    assert set(template) == set(tokens)
    for value in template.values():
        assert value.startswith("{{colors.")
        assert value.endswith(".dark.hex}}")


def test_descriptor_registers_the_caparazon_palette() -> None:
    values = cast(
        "dict[str, str]",
        tomllib.loads(DESCRIPTOR_FILE.read_text(encoding="utf-8")),
    )

    assert values["name"] == "caparazon-shell-matugen"
    assert values["input_path"].endswith(
        "templates/caparazon-shell/quickshell-matugen.json",
    )
    assert values["output_path"] == "~/.cache/caparazon/colors.json"


def load_descriptor(filename: str) -> dict[str, object]:
    """Carga un descriptor del tema como diccionario sin tipar sus valores."""
    return cast(
        "dict[str, object]",
        tomllib.loads((THEME_DIR / filename).read_text(encoding="utf-8")),
    )


def test_the_templates_share_the_same_tokens() -> None:
    tokens = set(TOKENS_FILE.read_text(encoding="utf-8").split())

    for name in (
        "quickshell-matugen.json",
        "quickshell-oled.json",
        "quickshell-perla.json",
        "quickshell-ghost.json",
        "quickshell-mamba-negra.json",
        "quickshell-liquid-glass.json",
    ):
        template = cast(
            "dict[str, str]",
            json.loads((THEME_DIR / name).read_text(encoding="utf-8")),
        )
        assert set(template) == tokens, name


def test_the_descriptors_cover_the_six_styles() -> None:
    material = load_descriptor("accent-theme.toml")
    oled = load_descriptor("accent-theme-oled.toml")
    perla = load_descriptor("accent-theme-perla.toml")
    ghost = load_descriptor("accent-theme-ghost.toml")
    mamba = load_descriptor("accent-theme-mamba-negra.toml")
    glass = load_descriptor("accent-theme-liquid-glass.toml")

    assert material["name"] == "caparazon-shell-matugen"
    assert oled["name"] == "caparazon-shell-oled"
    assert perla["name"] == "caparazon-shell-perla"
    assert ghost["name"] == "caparazon-shell-ghost"
    assert mamba["name"] == "caparazon-shell-mamba-negra"
    assert glass["name"] == "caparazon-shell-liquid-glass"
    assert oled["saturation"] == 1.45
    assert ghost["saturation"] == 1.45
    assert "saturation" not in material
    assert "saturation" not in perla
    # Mamba Negra no sube la saturación: usa la intensidad de acento de Perla.
    assert "saturation" not in mamba
    assert oled["output_path"] == "~/.cache/caparazon/colors-oled.json"
    assert perla["output_path"] == "~/.cache/caparazon/colors-perla.json"
    assert ghost["output_path"] == "~/.cache/caparazon/colors-ghost.json"
    assert mamba["output_path"] == "~/.cache/caparazon/colors-mamba-negra.json"
    assert glass["output_path"] == "~/.cache/caparazon/colors-liquid-glass.json"


def test_the_oled_and_perla_templates_use_their_own_backgrounds() -> None:
    oled = cast(
        "dict[str, str]",
        json.loads((THEME_DIR / "quickshell-oled.json").read_text(encoding="utf-8")),
    )
    perla = cast(
        "dict[str, str]",
        json.loads((THEME_DIR / "quickshell-perla.json").read_text(encoding="utf-8")),
    )

    assert oled["surface"] == "#000000"
    assert oled["primary"] == "{{colors.primary.dark.hex}}"
    assert perla["surface"] == "#FAF9F6"
    accent_keys = (
        "primary",
        "fgPrimary",
        "secondary",
        "tertiary",
        "error",
        "errorContainer",
        "fgErrorContainer",
    )
    assert all(perla[key].endswith(".light.hex}}") for key in accent_keys)


def test_ghost_keeps_a_white_base_but_the_capsule_stands_out() -> None:
    """Ghost: la base es blanco puro, la cápsula un blanco apenas distinto."""
    perla = cast(
        "dict[str, str]",
        json.loads((THEME_DIR / "quickshell-perla.json").read_text(encoding="utf-8")),
    )
    ghost = cast(
        "dict[str, str]",
        json.loads((THEME_DIR / "quickshell-ghost.json").read_text(encoding="utf-8")),
    )

    # La base sí es blanco puro.
    assert ghost["surface"] == "#FFFFFF"
    assert ghost["surfaceContainerLowest"] == "#FFFFFF"
    assert perla["surface"] == "#FAF9F6"

    # La cápsula (surfaceContainer) no puede ser blanco: se perdería.
    assert ghost["surfaceContainer"] != "#FFFFFF"
    assert ghost["surfaceContainer"] != ghost["surface"]

    # Los contenedores bajan de tono para que chips y hover se distingan.
    scale = (
        "surfaceContainerLowest",
        "surfaceContainerLow",
        "surfaceContainer",
        "surfaceContainerHigh",
        "surfaceContainerHighest",
    )
    values = [ghost[key] for key in scale]
    assert values == sorted(values, reverse=True), values

    # El texto y los contornos son los de Perla; los acentos, los de OLED.
    for key in ("fgSurface", "fgSurfaceVariant", "outline", "outlineVariant"):
        assert ghost[key] == perla[key]
    oled = cast(
        "dict[str, str]",
        json.loads((THEME_DIR / "quickshell-oled.json").read_text(encoding="utf-8")),
    )
    for key in (
        "primary",
        "fgPrimary",
        "secondary",
        "tertiary",
        "error",
        "errorContainer",
        "fgErrorContainer",
    ):
        assert ghost[key] == oled[key]
    assert ghost["primary"] == "{{colors.primary.dark.hex}}"


def test_mamba_negra_is_oled_with_perla_accent_intensity() -> None:
    """Mamba Negra: superficies de OLED y acentos saturados de Perla.

    Desde el fondo negro puro, los contenedores bajos son #000000 aunque
    OLED use tonos casi negros.
    """
    oled = cast(
        "dict[str, str]",
        json.loads((THEME_DIR / "quickshell-oled.json").read_text(encoding="utf-8")),
    )
    perla = cast(
        "dict[str, str]",
        json.loads((THEME_DIR / "quickshell-perla.json").read_text(encoding="utf-8")),
    )
    mamba = cast(
        "dict[str, str]",
        json.loads(
            (THEME_DIR / "quickshell-mamba-negra.json").read_text(encoding="utf-8")
        ),
    )

    surfaces = (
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
    )
    pure_black = ("surfaceContainerLow", "surfaceContainer")
    assert all(mamba[key] == "#000000" for key in pure_black)
    assert all(
        mamba[key] == oled[key] for key in surfaces if key not in pure_black
    )
    accent_keys = (
        "primary",
        "fgPrimary",
        "secondary",
        "tertiary",
        "error",
        "errorContainer",
        "fgErrorContainer",
    )
    # El acento es el de Perla (tono saturado), no el `.dark` de OLED.
    assert all(mamba[key] == perla[key] for key in accent_keys)
    assert mamba["primary"] == "{{colors.primary.light.hex}}"
    assert mamba["surface"] == "#000000"


def test_liquid_glass_follows_the_wallpaper_palette() -> None:
    """Todas las muestras del cristal salen de los roles dinámicos de matugen."""
    glass = cast(
        "dict[str, str]",
        json.loads(
            (THEME_DIR / "quickshell-liquid-glass.json").read_text(encoding="utf-8")
        ),
    )
    tokens = set(TOKENS_FILE.read_text(encoding="utf-8").split())

    assert set(glass) == tokens
    assert all(value.startswith("{{colors.") and value.endswith(".dark.hex}}")
               for value in glass.values())
    assert glass["primary"] == "{{colors.primary.dark.hex}}"
    assert glass["secondary"] == "{{colors.secondary.dark.hex}}"
    assert glass["tertiary"] == "{{colors.tertiary.dark.hex}}"


def test_qml_reads_exactly_the_contract_tokens() -> None:
    contents = PALETTE_QML.read_text(encoding="utf-8")
    adapter = set(ADAPTER_PROPERTY_PATTERN.findall(contents))
    tokens = set(TOKENS_FILE.read_text(encoding="utf-8").split())

    assert adapter == tokens


def test_installer_bootstraps_the_engine_repository() -> None:
    contents = INSTALLER.read_text(encoding="utf-8")

    assert ENGINE_REPOSITORY in contents
    assert "accent-theme/source" in contents
    assert "--app caparazon-shell" in contents


def test_installer_requires_the_theme_dependencies() -> None:
    contents = INSTALLER.read_text(encoding="utf-8")

    for dependency in ("matugen", "inotifywait", "flock", "kreadconfig6"):
        assert dependency in contents
    assert "apt install" in contents


def test_installer_validates_the_generated_palette() -> None:
    contents = INSTALLER.read_text(encoding="utf-8")

    assert "required-tokens.txt" in contents
    assert "caparazon/colors.json" in contents


def test_installer_registers_and_validates_the_six_palettes() -> None:
    contents = INSTALLER.read_text(encoding="utf-8")

    for descriptor in (
        "accent-theme-oled.toml",
        "accent-theme-perla.toml",
        "accent-theme-ghost.toml",
        "accent-theme-mamba-negra.toml",
        "accent-theme-liquid-glass.toml",
    ):
        assert descriptor in contents
    for palette in (
        "colors-oled.json",
        "colors-perla.json",
        "colors-ghost.json",
        "colors-mamba-negra.json",
        "colors-liquid-glass.json",
    ):
        assert palette in contents
    assert contents.count("register --app caparazon-shell") == 6


def test_palette_read_errors_are_visible() -> None:
    contents = PALETTE_QML.read_text(encoding="utf-8")

    assert "printErrors: true" in contents
    assert 'property string surface: "#141218"' in contents


def test_isolated_install_registers_the_palette(tmp_path: Path) -> None:
    if shutil.which("git") is None:
        pytest.skip("git no disponible")
    engine = make_fake_engine(tmp_path)
    environ = isolated_environment(tmp_path, engine_repository=engine)

    result = run_installer("instalar", environ)

    home = tmp_path / "home"
    assert result.returncode == 0, result.stderr
    palette = home / ".cache" / "caparazon" / "colors.json"
    assert palette.is_file()
    payload = cast(
        "dict[str, str]",
        json.loads(palette.read_text(encoding="utf-8")),
    )
    tokens = TOKENS_FILE.read_text(encoding="utf-8").split()
    assert set(payload) == set(tokens)
    assert (
        home / ".config" / "accent-theme" / "templates.d" / "caparazon-shell.toml"
    ).is_file()
    for app in ("oled", "perla", "ghost", "mamba-negra", "liquid-glass"):
        assert (
            home
            / ".config"
            / "accent-theme"
            / "templates.d"
            / f"caparazon-shell-{app}.toml"
        ).is_file()
        palette = home / ".cache" / "caparazon" / f"colors-{app}.json"
        assert palette.is_file(), palette
        generated = cast(
            "dict[str, str]",
            json.loads(palette.read_text(encoding="utf-8")),
        )
        assert set(generated) == set(tokens)
    assert (
        home / ".local" / "share" / "accent-theme" / "source" / "install.sh"
    ).is_file()


def test_isolated_uninstall_removes_the_registration(tmp_path: Path) -> None:
    if shutil.which("git") is None:
        pytest.skip("git no disponible")
    engine = make_fake_engine(tmp_path)
    environ = isolated_environment(tmp_path, engine_repository=engine)
    _ = run_installer("instalar", environ)

    result = run_installer("desinstalar", environ)

    home = tmp_path / "home"
    assert result.returncode == 0, result.stderr
    assert not (
        home / ".config" / "accent-theme" / "templates.d" / "caparazon-shell.toml"
    ).exists()
    assert not (home / ".cache" / "caparazon" / "colors.json").exists()
    for app in ("oled", "perla", "ghost", "mamba-negra", "liquid-glass"):
        assert not (
            home
            / ".config"
            / "accent-theme"
            / "templates.d"
            / f"caparazon-shell-{app}.toml"
        ).exists()
        assert not (home / ".cache" / "caparazon" / f"colors-{app}.json").exists()
    marker = home / ".local" / "share" / "accent-theme" / "fake-engine-marker"
    assert marker.read_text(encoding="utf-8").strip() == "desinstalado"
