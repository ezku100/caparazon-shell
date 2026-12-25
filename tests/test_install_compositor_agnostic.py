"""Contrato: install.sh instala Caparazón Shell en KDE Plasma 6 y en niri.

Comprueba el preflight de sesión, el backend Go instalado (sin restos Python),
el servicio de usuario, los atajos de KDE, la integración con niri y que las
piezas exclusivas de Plasma no se tocan fuera de Plasma.
"""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

from tests.support.backend_helpers import shared_backend_dir

try:  # El motor falso del contrato del tema vive en otro test del mismo dir.
    from test_theme_install_contract import make_fake_engine
except ImportError:  # pragma: no cover - si pytest no inserta tests/ en sys.path
    make_fake_engine = None

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
INSTALLER = REPOSITORY_ROOT / "install.sh"
AUTOSTART_TEMPLATE = (
    REPOSITORY_ROOT / "integration" / "autostart" / "caparazon.desktop.in"
)
NIRI_CONFIG = REPOSITORY_ROOT / "integration" / "niri" / "config.kdl"


def isolated_environment(
    tmp_path: Path,
    *,
    desktop: str,
    compositor: str | None = "kde",
) -> dict[str, str]:
    home = tmp_path / "home"
    home.mkdir(exist_ok=True)
    environ = {
        "HOME": str(home),
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
        "XDG_CONFIG_HOME": str(home / ".config"),
        "XDG_DATA_HOME": str(home / ".local" / "share"),
        "XDG_CACHE_HOME": str(home / ".cache"),
        "XDG_RUNTIME_DIR": str(tmp_path / "runtime"),
        "XDG_CURRENT_DESKTOP": desktop,
        "GIT_TERMINAL_PROMPT": "0",
        # El instalador no debe tocar el gestor de paquetes en las pruebas.
        "CAPARAZON_SKIP_DEPS": "1",
        # Si el instalador intentase clonar el motor, fallaría aquí.
        "ACCENT_THEME_REPO": str(tmp_path / "engine-fake"),
        "CAPARAZON_BACKEND_BIN": str(shared_backend_dir()),
    }
    if compositor is not None:
        environ["CAPARAZON_COMPOSITOR"] = compositor
    return environ


def run_installer(
    environ: dict[str, str],
    *,
    action: str = "instalar",
    answers: str = "",
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(  # noqa: S603
        [str(INSTALLER), action],
        input=answers,
        capture_output=True,
        text=True,
        env=environ,
        timeout=300,
        check=False,
    )


def icon_theme_state(environ: dict[str, str]) -> dict[str, object]:
    cli = REPOSITORY_ROOT / "integration" / "bin" / "caparazon-wm.py"
    result = subprocess.run(  # noqa: S603
        [sys.executable, str(cli), "icon-theme"],
        capture_output=True,
        text=True,
        env=environ,
        timeout=60,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def niri_config_tree(home: Path) -> str:
    niri = home / ".config" / "niri"
    parts = []
    root = niri / "config.kdl"
    if root.is_file():
        parts.append(root.read_text(encoding="utf-8"))
    snippets = niri / "config.d"
    if snippets.is_dir():
        for snippet in sorted(snippets.glob("*.kdl")):
            parts.append(snippet.read_text(encoding="utf-8"))
    return "\n".join(parts)


def test_the_autostart_entry_is_not_restricted_to_kde() -> None:
    contents = AUTOSTART_TEMPLATE.read_text(encoding="utf-8")
    assert "OnlyShowIn=KDE" not in contents


def test_the_installer_refuses_an_unknown_session(tmp_path: Path) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(
        tmp_path, desktop="GNOME", compositor="unknown"
    )

    result = run_installer(environ)

    assert result.returncode != 0
    assert "KDE Plasma 6" in result.stderr
    assert not (
        tmp_path / "home" / ".config" / "quickshell" / "caparazon" / "shell.qml"
    ).exists()


def test_the_installer_installs_the_go_backend_on_plasma(tmp_path: Path) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    engine_factory = make_fake_engine
    assert engine_factory is not None, "falta el motor falso del contrato del tema"
    engine = engine_factory(tmp_path)
    environ = isolated_environment(tmp_path, desktop="KDE")
    environ["ACCENT_THEME_REPO"] = str(engine)

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    home = tmp_path / "home"
    shell_dir = home / ".config" / "quickshell" / "caparazon"
    bin_dir = home / ".local" / "bin"
    assert (shell_dir / "shell.qml").is_file()
    # El backend mínimo en Go queda en ~/.local/bin.
    for name in (
        "caparazon-wm",
        "ezku-desktops-daemon",
        "caparazon",
        "caparazon-kde-theme",
        "caparazon-state",
        "caparazon-wallpaper",
        "caparazon-kde-wallpaper",
        "caparazon-deps",
    ):
        assert (bin_dir / name).is_file(), name
        assert os.access(bin_dir / name, os.X_OK), name
    # No quedan scripts Python del backend anterior.
    assert not (bin_dir / "caparazon-wm.py").exists()
    assert not (bin_dir / "ezku-desktops-daemon.py").exists()
    assert not (shell_dir / "scripts" / "wallpaper.py").exists()
    assert (bin_dir / "caparazon-shell-ipc").is_file()
    # En Plasma el atajo global sigue siendo el de KDE.
    shortcuts = (home / ".config" / "kglobalshortcutsrc").read_text(encoding="utf-8")
    assert "[services][net.local.caparazon-menu.desktop]" in shortcuts
    assert "_launch=Meta" in shortcuts
    desktop = (
        home
        / ".local"
        / "share"
        / "applications"
        / "net.local.caparazon-menu.desktop"
    )
    assert desktop.is_file()
    assert (
        f"Exec={bin_dir / 'caparazon-shell-ipc'} menu toggle"
        in desktop.read_text(encoding="utf-8")
    )
    # El dotfile de niri se ofrece también en Plasma.
    assert (home / ".config" / "niri" / "config.kdl").is_file()
    unit = (
        home / ".config" / "systemd" / "user" / "caparazon-shell.service"
    ).read_text(encoding="utf-8")
    assert "OnlyShowIn=KDE" not in unit
    assert "Type=exec" in unit
    # Plantillas propias del tema de apps (sincronizadas por caparazon-kde-theme).
    target = home / ".config" / "caparazon" / "app-theme"
    assert (target / "templates" / "gtk3-colors.css.tmpl").is_file()
    assert (target / "templates.d" / "caparazon-app-gtk3.toml").is_file()
    # accent-theme sólo registra las paletas de la shell, no Kvantum/GTK.
    descriptors = home / ".config" / "accent-theme" / "templates.d"
    assert (descriptors / "caparazon-shell.toml").is_file()
    assert not (descriptors / "caparazon-kvantum-config.toml").exists()
    assert not (descriptors / "caparazon-kvantum-svg.toml").exists()


def test_the_installer_asks_before_copying_the_niri_dotfile(tmp_path: Path) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri", compositor=None)

    result = run_installer(environ, answers="n\n")

    assert result.returncode == 0, result.stderr
    assert "niri" in result.stdout.lower()
    assert not (tmp_path / "home" / ".config" / "niri" / "config.kdl").exists()


def test_the_installer_copies_the_niri_dotfile_when_approved(tmp_path: Path) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri", compositor=None)

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    copied = tmp_path / "home" / ".config" / "niri" / "config.kdl"
    assert copied.is_file()
    assert copied.read_text(encoding="utf-8") == NIRI_CONFIG.read_text(encoding="utf-8")


def test_the_installer_works_on_niri_without_kde_tools(tmp_path: Path) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri", compositor=None)

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    home = tmp_path / "home"
    assert (home / ".config" / "quickshell" / "caparazon" / "shell.qml").is_file()
    assert (home / ".local" / "bin" / "caparazon-wm").is_file()
    assert (home / ".local" / "bin" / "caparazon-shell-ipc").is_file()
    assert (home / ".local" / "bin" / "niri-solo-maximize").is_file()
    assert (
        home / ".config" / "quickshell" / "caparazon" / "integration" / "bin"
        / "caparazon-wm.py"
    ).is_file()
    unit = (
        home / ".config" / "systemd" / "user" / "caparazon-shell.service"
    ).read_text(encoding="utf-8")
    assert "OnlyShowIn=KDE" not in unit
    assert "Type=exec" in unit
    assert not (home / ".config" / "kglobalshortcutsrc").exists()
    assert not (home / ".local" / "share" / "accent-theme").exists()


def test_the_installer_sets_an_installed_icon_theme_on_niri(
    tmp_path: Path,
) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri", compositor=None)

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    home = tmp_path / "home"
    assert "CAPARAZON_ICON_THEME" in niri_config_tree(home)
    state = icon_theme_state(environ)
    assert state["current"] in state["themes"]


def test_the_installer_keeps_the_icon_theme_the_user_already_has(
    tmp_path: Path,
) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri", compositor=None)
    available = icon_theme_state(environ)
    candidates = [
        name for name in available.get("themes", [])
        if isinstance(name, str) and name != "Papirus-Dark"
    ]
    if not candidates:
        pytest.skip("no hay otro tema de iconos instalado para la prueba")
    chosen = candidates[0]
    config = tmp_path / "home" / ".config" / "niri" / "config.kdl"
    config.parent.mkdir(parents=True, exist_ok=True)
    config.write_text(
        f'environment {{\n    CAPARAZON_ICON_THEME "{chosen}"\n}}\n',
        encoding="utf-8",
    )

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    written = config.read_text(encoding="utf-8")
    assert chosen in written
    assert "Papirus-Dark" not in written


def test_the_installer_does_not_touch_the_icon_theme_on_plasma(
    tmp_path: Path,
) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    engine_factory = make_fake_engine
    assert engine_factory is not None, "falta el motor falso del contrato del tema"
    engine = engine_factory(tmp_path)
    environ = isolated_environment(tmp_path, desktop="KDE")
    environ["ACCENT_THEME_REPO"] = str(engine)
    config = tmp_path / "home" / ".config" / "niri" / "config.kdl"
    config.parent.mkdir(parents=True, exist_ok=True)
    config.write_text("binds {\n    Mod+Q { quit; }\n}\n", encoding="utf-8")

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    assert "CAPARAZON_ICON_THEME" not in config.read_text(encoding="utf-8")


@pytest.mark.parametrize(
    ("command", "needle"),
    (
        ("powerprofilesctl", "power-profiles-daemon"),
        ("playerctl", "playerctl"),
        ("waywallen-layer-shell", "waywallen-layer-shell"),
    ),
)
def test_the_installer_warns_when_niri_lacks_optional_tools(
    tmp_path: Path, command: str, needle: str
) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    if shutil.which(command) is not None:
        pytest.skip(f"{command} ya está instalado: no hay aviso que esperar")
    environ = isolated_environment(tmp_path, desktop="niri", compositor=None)

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    assert needle in result.stdout


def test_the_installed_service_points_to_an_executable_launcher(tmp_path: Path) -> None:
    """El ExecStart debe existir y ser ejecutable."""
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    engine_factory = make_fake_engine
    assert engine_factory is not None, "falta el motor falso del contrato del tema"
    engine = engine_factory(tmp_path)
    environ = isolated_environment(tmp_path, desktop="KDE")
    environ["ACCENT_THEME_REPO"] = str(engine)

    result = run_installer(environ, action="instalar")

    assert result.returncode == 0, result.stderr
    home = tmp_path / "home"
    unit = home / ".config" / "systemd" / "user" / "caparazon-shell.service"
    text = unit.read_text(encoding="utf-8")
    match = re.search(r"^ExecStart=(.+)$", text, re.MULTILINE)
    assert match is not None, "la unidad no tiene ExecStart"
    launcher = Path(match.group(1).strip())
    assert launcher.is_file(), f"el lanzador no existe: {launcher}"
    assert os.access(launcher, os.X_OK), f"el lanzador no es ejecutable: {launcher}"


def test_the_installer_clears_the_blocked_service_state() -> None:
    """Un servicio que fallo en bucle queda bloqueado: el instalador lo limpia."""
    contents = INSTALLER.read_text(encoding="utf-8")

    assert "reset-failed caparazon-shell.service" in contents


def test_install_binary_replaces_atomically() -> None:
    """Un binario en uso no debe desaparecer entre rm e install."""
    contents = INSTALLER.read_text(encoding="utf-8")
    function = contents[
        contents.index("install_binary() {"):contents.index("install_bridge() {")
    ]

    assert 'rm -f "$dest"' not in function
    assert "mktemp" in function
    assert "mv -f" in function
    assert "install -m755" in function
