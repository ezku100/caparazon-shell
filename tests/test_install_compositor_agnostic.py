"""Contrato: install.sh funciona sin KDE (niri) y sin niri (Plasma)."""

from __future__ import annotations

import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

import pytest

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


def isolated_environment(tmp_path: Path, *, desktop: str) -> dict[str, str]:
    home = tmp_path / "home"
    home.mkdir(exist_ok=True)
    return {
        "HOME": str(home),
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
        "XDG_CONFIG_HOME": str(home / ".config"),
        "XDG_DATA_HOME": str(home / ".local" / "share"),
        "XDG_CACHE_HOME": str(home / ".cache"),
        "XDG_RUNTIME_DIR": str(tmp_path / "runtime"),
        "XDG_CURRENT_DESKTOP": desktop,
        "GIT_TERMINAL_PROMPT": "0",
        # Si el instalador intentase clonar el motor, fallaría aquí de forma
        # local en vez de tocar la red.
        "ACCENT_THEME_REPO": str(tmp_path / "engine-fake"),
    }


def run_installer(
    environ: dict[str, str],
    *,
    answers: str = "",
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(  # noqa: S603
        [str(INSTALLER), "instalar"],
        input=answers,
        capture_output=True,
        text=True,
        env=environ,
        timeout=300,
        check=False,
    )


def test_the_autostart_entry_is_not_restricted_to_kde() -> None:
    contents = AUTOSTART_TEMPLATE.read_text(encoding="utf-8")
    assert "OnlyShowIn=KDE" not in contents


def test_the_installer_asks_before_copying_the_niri_dotfile(tmp_path: Path) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri")

    result = run_installer(environ, answers="n\n")

    assert result.returncode == 0, result.stderr
    assert "niri" in result.stdout.lower()
    assert not (tmp_path / "home" / ".config" / "niri" / "config.kdl").exists()


def test_the_installer_copies_the_niri_dotfile_when_approved(tmp_path: Path) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri")

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    copied = tmp_path / "home" / ".config" / "niri" / "config.kdl"
    assert copied.is_file()
    assert copied.read_text(encoding="utf-8") == NIRI_CONFIG.read_text(encoding="utf-8")


def test_the_installer_works_on_niri_without_kde_tools(tmp_path: Path) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri")

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    home = tmp_path / "home"
    # La shell y el puente se instalan igual.
    assert (home / ".config" / "quickshell" / "caparazon" / "shell.qml").is_file()
    assert (home / ".local" / "bin" / "caparazon-wm").is_file()
    assert (home / ".local" / "bin" / "caparazon-shell-ipc").is_file()
    # El arranque automático no está limitado a KDE: lo lleva un servicio.
    unit = (
        home / ".config" / "systemd" / "user" / "caparazon-shell.service"
    ).read_text(encoding="utf-8")
    assert "OnlyShowIn=KDE" not in unit
    assert "Type=exec" in unit
    # Y no se tocan las piezas exclusivas de Plasma.
    assert not (home / ".config" / "kglobalshortcutsrc").exists()
    assert not (home / ".local" / "share" / "accent-theme").exists()


def test_the_installer_works_on_plasma_without_niri(tmp_path: Path) -> None:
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
    assert (home / ".config" / "quickshell" / "caparazon" / "shell.qml").is_file()
    # En Plasma el atajo global sigue siendo el de KDE.
    assert (home / ".config" / "kglobalshortcutsrc").is_file()
    # El dotfile de niri también se ofrece (por si se instala niri después).
    assert (home / ".config" / "niri" / "config.kdl").is_file()


def test_the_installer_warns_when_niri_has_no_power_profiles_daemon(
    tmp_path: Path,
) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    if shutil.which("powerprofilesctl") is not None:
        pytest.skip("power-profiles-daemon ya está instalado: no hay aviso que esperar")
    environ = isolated_environment(tmp_path, desktop="niri")

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    assert "power-profiles-daemon" in result.stdout


def test_the_installer_warns_when_niri_has_no_playerctl(tmp_path: Path) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    if shutil.which("playerctl") is not None:
        pytest.skip("playerctl ya está instalado: no hay aviso que esperar")
    environ = isolated_environment(tmp_path, desktop="niri")

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    assert "playerctl" in result.stdout


def test_the_installer_warns_when_niri_has_no_waywallen_layer_shell(
    tmp_path: Path,
) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    if shutil.which("waywallen-layer-shell") is not None:
        pytest.skip("waywallen-layer-shell ya está instalado: no hay aviso que esperar")
    environ = isolated_environment(tmp_path, desktop="niri")

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    assert "waywallen-layer-shell" in result.stdout


def _package_installed(name: str) -> bool:
    """Si el paquete está instalado, según dpkg."""
    result = subprocess.run(  # noqa: S603
        ["dpkg-query", "-W", "-f=${db:Status-Abbrev}", name],  # noqa: S607
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )
    return result.returncode == 0 and result.stdout.startswith("ii")


def icon_theme_state(environ: dict[str, str]) -> dict[str, object]:
    """El JSON de `caparazon-wm icon-theme` dentro del HOME aislado."""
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
    """El config de niri instalado más sus snippets."""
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


def test_the_installer_sets_an_installed_icon_theme_on_niri(
    tmp_path: Path,
) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri")

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    home = tmp_path / "home"
    config = home / ".config" / "niri" / "config.kdl"
    assert config.is_file()
    assert "CAPARAZON_ICON_THEME" in niri_config_tree(home)
    state = icon_theme_state(environ)
    assert state["current"] in state["themes"]


def test_the_installer_replaces_an_icon_theme_that_is_not_installed(
    tmp_path: Path,
) -> None:
    """Un dotfile viejo con Reversal-dark dejaba la shell sin iconos."""
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri")
    config = tmp_path / "home" / ".config" / "niri" / "config.kdl"
    config.parent.mkdir(parents=True, exist_ok=True)
    config.write_text(
        'environment {\n    CAPARAZON_ICON_THEME "Reversal-dark"\n}\n',
        encoding="utf-8",
    )

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    written = config.read_text(encoding="utf-8")
    assert "Reversal-dark" not in written
    state = icon_theme_state(environ)
    assert state["current"] in state["themes"]
    assert state["configured"] is True


def test_the_installer_replaces_a_missing_theme_in_an_included_snippet(
    tmp_path: Path,
) -> None:
    """El Reversal-dark del config modular se corrige en su propio snippet."""
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri")
    niri = tmp_path / "home" / ".config" / "niri"
    snippets = niri / "config.d"
    snippets.mkdir(parents=True, exist_ok=True)
    root = niri / "config.kdl"
    root.write_text('include "config.d/40-environment.kdl"\n', encoding="utf-8")
    snippet = snippets / "40-environment.kdl"
    snippet.write_text(
        "environment {\n"
        '    CAPARAZON_ICON_THEME "Reversal-dark"\n'
        '    QS_ICON_THEME "Reversal-dark"\n'
        "}\n",
        encoding="utf-8",
    )

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    written = snippet.read_text(encoding="utf-8")
    assert "Reversal-dark" not in written
    assert "CAPARAZON_ICON_THEME" in written
    assert "CAPARAZON_ICON_THEME" not in root.read_text(encoding="utf-8")
    state = icon_theme_state(environ)
    assert state["current"] in state["themes"]


def test_the_installer_respects_the_theme_in_an_included_snippet(
    tmp_path: Path,
) -> None:
    """El tema puede vivir en config.d/: no se pisa con el valor por defecto."""
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri")
    niri = tmp_path / "home" / ".config" / "niri"
    snippets = niri / "config.d"
    snippets.mkdir(parents=True, exist_ok=True)
    (niri / "config.kdl").write_text(
        'include "config.d/40-environment.kdl"\n',
        encoding="utf-8",
    )
    snippet = snippets / "40-environment.kdl"
    snippet.write_text(
        'environment {\n    CAPARAZON_ICON_THEME "Adwaita"\n}\n',
        encoding="utf-8",
    )

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    assert "Adwaita" in snippet.read_text(encoding="utf-8")
    assert "Papirus-Dark" not in (niri / "config.kdl").read_text(encoding="utf-8")


def test_the_installer_keeps_the_icon_theme_the_user_already_has(
    tmp_path: Path,
) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri")
    config = tmp_path / "home" / ".config" / "niri" / "config.kdl"
    config.parent.mkdir(parents=True, exist_ok=True)
    config.write_text(
        'environment {\n    CAPARAZON_ICON_THEME "Adwaita"\n}\n',
        encoding="utf-8",
    )

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    written = config.read_text(encoding="utf-8")
    assert "Adwaita" in written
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


def test_the_installer_mentions_papirus_only_when_it_is_missing(
    tmp_path: Path,
) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri")

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    if _package_installed("papirus-icon-theme"):
        assert "sudo apt install papirus-icon-theme" not in result.stdout
    else:
        assert "sudo apt install papirus-icon-theme" in result.stdout


def test_installer_copies_app_theme_assets_on_niri(tmp_path: Path) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri")

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    target = tmp_path / "home" / ".config" / "caparazon" / "app-theme"
    assert (target / "templates" / "gtk3-colors.css.tmpl").is_file()
    assert (target / "templates.d" / "caparazon-app-gtk3.toml").is_file()


def test_installer_does_not_register_app_theme_templates(tmp_path: Path) -> None:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    environ = isolated_environment(tmp_path, desktop="niri")

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    descriptors = tmp_path / "home" / ".config" / "accent-theme" / "templates.d"
    assert not descriptors.exists()
    assert "accent-theme" in result.stdout


def test_the_installed_cli_is_not_older_than_the_repo() -> None:
    """La copia instalada de caparazon-wm debe conocer los subcomandos del repo.

    El panel invoca el binario del PATH, no el script del repo: si la copia
    instalada está desfasada, la shell usa una versión antigua en silencio
    (pasó con `nightlight`).
    """
    installed = shutil.which("caparazon-wm")
    if installed is None:
        pytest.skip("caparazon-wm no está instalado en el PATH")

    # Sólo lecturas: ningún subcomando con efectos secundarios.
    for command in ("detect", "brightness", "nightlight", "power-profile", "icon-theme"):
        result = subprocess.run(  # noqa: S603
            [installed, command],
            capture_output=True,
            text=True,
            timeout=20,
            check=False,
        )
        assert "comando desconocido" not in result.stderr, (
            f"la copia instalada de caparazon-wm no conoce '{command}'; "
            "hay que reinstalarla (install.sh)"
        )


def test_the_installed_service_points_to_an_executable_launcher(tmp_path: Path) -> None:
    """El ExecStart debe existir y ser ejecutable.

    Si el lanzador no está, systemd responde 203/EXEC, el servicio entra en
    bucle de reinicios y acaba bloqueado ("attempted too often").
    """
    environ = isolated_environment(tmp_path, desktop="niri")

    result = run_installer(environ, answers="y\n")

    assert result.returncode == 0, result.stderr
    unit = tmp_path / "home" / ".config" / "systemd" / "user" / "caparazon-shell.service"
    text = unit.read_text(encoding="utf-8")
    match = re.search(r"^ExecStart=(.+)$", text, re.MULTILINE)
    assert match is not None, "la unidad no tiene ExecStart"
    launcher = Path(match.group(1).strip())
    assert launcher.is_file(), f"el lanzador no existe: {launcher}"
    assert os.access(launcher, os.X_OK), f"el lanzador no es ejecutable: {launcher}"


def test_the_installer_clears_the_blocked_service_state() -> None:
    """Un servicio que fallo en bucle queda bloqueado: el instalador lo limpia."""
    contents = (REPOSITORY_ROOT / "install.sh").read_text(encoding="utf-8")

    assert "reset-failed caparazon-shell.service" in contents
