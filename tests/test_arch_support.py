"""El instalador habla el idioma de la distro: pacman en Arch, apt en Debian.

Las comprobaciones de dependencias ya eran neutras (``command -v``), pero los
avisos sólo daban órdenes de apt con nombres de paquete de Debian. En Arch y
CachyOS ni la orden ni los nombres existen.
"""

from __future__ import annotations

import os
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
INSTALLER = REPOSITORY_ROOT / "install.sh"

CACHYOS = 'NAME="CachyOS Linux"\nID=cachyos\nID_LIKE=arch\n'
ARCH = 'NAME="Arch Linux"\nID=arch\n'
DEBIAN = 'NAME="Debian GNU/Linux"\nID=debian\n'


def tools_without(tmp_path: Path, *missing: str) -> Path:
    """Un PATH con todo lo del sistema menos las órdenes indicadas."""
    tools = tmp_path / "tools"
    tools.mkdir()
    for directory in os.environ.get("PATH", "/usr/bin:/bin").split(":"):
        source = Path(directory)
        if not source.is_dir():
            continue
        for entry in source.iterdir():
            target = tools / entry.name
            if entry.name not in missing and not target.is_symlink():
                target.symlink_to(entry)
    return tools


def install(
    tmp_path: Path, *, os_release: str, desktop: str, missing: tuple[str, ...]
) -> subprocess.CompletedProcess[str]:
    if shutil.which("bash") is None:
        pytest.skip("bash no disponible")
    home = tmp_path / "home"
    home.mkdir(exist_ok=True)
    release = tmp_path / "os-release"
    release.write_text(os_release, encoding="utf-8")
    environ = {
        "HOME": str(home),
        "PATH": str(tools_without(tmp_path, *missing)),
        "XDG_CONFIG_HOME": str(home / ".config"),
        "XDG_DATA_HOME": str(home / ".local" / "share"),
        "XDG_CACHE_HOME": str(home / ".cache"),
        "XDG_RUNTIME_DIR": str(tmp_path / "runtime"),
        "XDG_CURRENT_DESKTOP": desktop,
        "GIT_TERMINAL_PROMPT": "0",
        "ACCENT_THEME_REPO": str(tmp_path / "engine-fake"),
        "CAPARAZON_OS_RELEASE": str(release),
    }
    return subprocess.run(  # noqa: S603
        [str(INSTALLER), "instalar"],
        input="n\n",
        capture_output=True,
        text=True,
        env=environ,
        timeout=300,
        check=False,
    )


@pytest.mark.parametrize("os_release", [CACHYOS, ARCH])
def test_missing_theme_tools_are_explained_with_pacman_on_arch(
    tmp_path: Path, os_release: str
) -> None:
    result = install(
        tmp_path, os_release=os_release, desktop="KDE", missing=("matugen",)
    )

    assert result.returncode == 1
    assert "faltan dependencias del tema: matugen" in result.stderr
    assert "sudo pacman -Syu --needed" in result.stderr
    assert "kconfig" in result.stderr
    assert "apt" not in result.stderr
    assert "libkf6config-bin" not in result.stderr


def test_missing_theme_tools_are_explained_with_apt_elsewhere(tmp_path: Path) -> None:
    result = install(tmp_path, os_release=DEBIAN, desktop="KDE", missing=("matugen",))

    assert result.returncode == 1
    assert "sudo apt install" in result.stderr
    assert "libkf6config-bin" in result.stderr
    assert "pacman" not in result.stderr


def test_missing_theme_tools_stop_the_install_before_writing_anything(
    tmp_path: Path,
) -> None:
    """Antes se abortaba al final, con el servicio ya habilitado."""
    result = install(tmp_path, os_release=ARCH, desktop="KDE", missing=("matugen",))

    assert result.returncode == 1
    assert list((tmp_path / "home").iterdir()) == []


def test_missing_theme_tools_do_not_block_the_update_of_the_shell(
    tmp_path: Path,
) -> None:
    """El actualizador ya hizo el pull: sin copiar, la shell quedaba vieja y
    Configs decía que estaba al día."""
    config = tmp_path / "home" / ".config"
    shell = config / "quickshell" / "caparazon"
    unit = config / "systemd" / "user" / "caparazon-shell.service"
    shell.mkdir(parents=True)
    unit.parent.mkdir(parents=True)
    (shell / "shell.qml").write_text("// version anterior\n", encoding="utf-8")
    unit.write_text(
        f"[Service]\nExecStart={shell}/scripts/caparazon-shell\n", encoding="utf-8"
    )

    result = install(
        tmp_path,
        os_release=ARCH,
        desktop="KDE",
        missing=("matugen", "systemctl", "gdbus"),
    )

    assert (shell / "shell.qml").read_bytes() == (
        REPOSITORY_ROOT / "shell.qml"
    ).read_bytes()
    assert result.returncode == 1
    assert "faltan dependencias del tema: matugen" in result.stderr


@pytest.mark.parametrize(
    ("os_release", "command"),
    [
        (ARCH, "sudo pacman -Syu --needed papirus-icon-theme"),
        (DEBIAN, "sudo apt install papirus-icon-theme"),
    ],
)
def test_the_papirus_notice_uses_the_package_manager_of_the_distro(
    tmp_path: Path, os_release: str, command: str
) -> None:
    if Path("/usr/share/icons/Papirus").is_dir():
        pytest.skip("Papirus está instalado: no hay aviso que esperar")
    result = install(tmp_path, os_release=os_release, desktop="niri", missing=())

    assert result.returncode == 0, result.stderr
    assert command in result.stdout


def test_papirus_is_found_without_dpkg(tmp_path: Path) -> None:
    """dpkg-query no existe en Arch: el aviso salía aunque Papirus estuviera."""
    icons = tmp_path / "home" / ".local" / "share" / "icons" / "Papirus"
    release = tmp_path / "os-release"
    release.write_text(ARCH, encoding="utf-8")
    icons.mkdir(parents=True)
    (icons / "index.theme").write_text("[Icon Theme]\nName=Papirus\n", encoding="utf-8")
    home = tmp_path / "home"

    result = subprocess.run(  # noqa: S603
        [str(INSTALLER), "instalar"],
        input="n\n",
        capture_output=True,
        text=True,
        env={
            "HOME": str(home),
            "PATH": str(tools_without(tmp_path, "dpkg-query")),
            "XDG_CONFIG_HOME": str(home / ".config"),
            "XDG_DATA_HOME": str(home / ".local" / "share"),
            "XDG_CACHE_HOME": str(home / ".cache"),
            "XDG_RUNTIME_DIR": str(tmp_path / "runtime"),
            "XDG_CURRENT_DESKTOP": "niri",
            "GIT_TERMINAL_PROMPT": "0",
            "CAPARAZON_OS_RELEASE": str(release),
        },
        timeout=300,
        check=False,
    )

    assert result.returncode == 0, result.stderr
    assert "papirus-icon-theme" not in result.stdout


def test_the_calendar_error_names_both_packages() -> None:
    contents = (REPOSITORY_ROOT / "modules" / "secondmenu" / "gcal.py").read_text(
        encoding="utf-8"
    )

    assert "python3-dateutil" in contents
    assert "python-dateutil" in contents
