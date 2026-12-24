"""Contrato: la detección de distro cubre todo KDE (incl. inmutables).

Cada fixture es un /etc/os-release mínimo. Se ejecuta distro-detect.sh con
CAPARAZON_OS_RELEASE apuntando a la fixture y se comprueba DISTRO_FAMILY,
DISTRO_MANAGER e DISTRO_IMMUTABLE. También se verifica que el binario Go
caparazon-deps y packaging/install-deps.sh no diverjan en el mapa de paquetes.
"""

from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path

import pytest

from tests.support.backend import backend_binary

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
DETECT = REPOSITORY_ROOT / "distro-detect.sh"
DEPS_BIN = backend_binary("caparazon-deps")


def deps_json() -> dict[str, object]:
    result = subprocess.run(
        [str(DEPS_BIN), "json"],
        capture_output=True,
        text=True,
        timeout=30,
        check=True,
    )
    return json.loads(result.stdout)


def deps_detect_family(tmp_path: Path, os_release: dict[str, str]) -> str:
    fixture = tmp_path / "deps-os-release"
    lines = []
    for key, value in os_release.items():
        if " " in value:
            lines.append(f'{key}="{value}"')
        else:
            lines.append(f"{key}={value}")
    fixture.write_text("\n".join(lines) + "\n", encoding="utf-8")
    result = subprocess.run(
        [str(DEPS_BIN), "detect-family", "--os-release", str(fixture)],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return result.stdout.strip()


def run_detect(tmp_path: Path, os_release: str) -> dict[str, str]:
    fixture = tmp_path / "os-release"
    fixture.write_text(os_release, encoding="utf-8")
    script = (
        f'source "{DETECT}"\n'
        "detect_distro\n"
        'printf "FAMILY=%s\\nMANAGER=%s\\nIMMUTABLE=%s\\nID=%s\\n" '
        '"$DISTRO_FAMILY" "$DISTRO_MANAGER" "$DISTRO_IMMUTABLE" "$DISTRO_ID"\n'
    )
    env = dict(os.environ)
    env["CAPARAZON_OS_RELEASE"] = str(fixture)
    # Sin rpm-ostree en el PATH del test: la inmutabilidad debe salir del
    # propio os-release (ID exacto), no del entorno de la máquina de CI.
    env["PATH"] = "/usr/bin:/bin"
    result = subprocess.run(  # noqa: S603
        ["bash", "-c", script],
        capture_output=True,
        text=True,
        env=env,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    values: dict[str, str] = {}
    for line in result.stdout.splitlines():
        if "=" in line:
            key, value = line.split("=", 1)
            values[key.strip()] = value.strip()
    return values


CASES = [
    # (nombre, os-release, familia, manager, inmutable)
    (
        "kubuntu",
        'NAME="Kubuntu"\nID=ubuntu\nID_LIKE=debian\nVERSION_ID="26.10"\n',
        "debian",
        "apt",
        "0",
    ),
    (
        "debian-testing",
        'NAME="Debian GNU/Linux"\nID=debian\nVERSION_ID="13"\n',
        "debian",
        "apt",
        "0",
    ),
    (
        "arch",
        'NAME="Arch Linux"\nID=arch\nVERSION_ID=rolling\n',
        "arch",
        "pacman",
        "0",
    ),
    (
        "cachyos",
        'NAME="CachyOS"\nID=cachyos\nID_LIKE=arch\n',
        "arch",
        "pacman",
        "0",
    ),
    (
        "endeavouros",
        'NAME="EndeavourOS"\nID=endeavouros\nID_LIKE=arch\n',
        "arch",
        "pacman",
        "0",
    ),
    (
        "fedora-kde",
        'NAME="Fedora Linux"\nID=fedora\nVERSION_ID=44\n',
        "fedora",
        "dnf",
        "0",
    ),
    (
        "nobara",
        'NAME="Nobara Linux"\nID=nobara\nID_LIKE=fedora\n',
        "fedora",
        "dnf",
        "0",
    ),
    (
        "opensuse-tumbleweed",
        'NAME="openSUSE Tumbleweed"\nID=opensuse-tumbleweed\nID_LIKE="opensuse suse"\n',
        "opensuse",
        "zypper",
        "0",
    ),
    (
        "gentoo",
        'NAME="Gentoo"\nID=gentoo\n',
        "gentoo",
        "emerge",
        "0",
    ),
    (
        "void",
        'NAME="Void Linux"\nID=void\n',
        "void",
        "xbps",
        "0",
    ),
    (
        "alpine",
        'NAME="Alpine Linux"\nID=alpine\nVERSION_ID=3.21.0\n',
        "alpine",
        "apk",
        "0",
    ),
    (
        "steamos",
        'NAME="SteamOS"\nID=steamos\nID_LIKE=arch\n',
        "steamos",
        "pacman",
        "1",
    ),
    (
        "bazzite",
        'NAME="Bazzite"\nID=bazzite\nID_LIKE=fedora\n',
        "bazzite",
        "brew",
        "1",
    ),
    (
        "nixos",
        'NAME="NixOS"\nID=nixos\n',
        "nixos",
        "none",
        "1",
    ),
    (
        "kubuntu-mayus",
        'NAME="Kubuntu"\nID=Ubuntu\nID_LIKE=Debian\n',
        "debian",
        "apt",
        "0",
    ),
]


@pytest.mark.parametrize(
    ("name", "os_release", "family", "manager", "immutable"),
    CASES,
    ids=[c[0] for c in CASES],
)
def test_distro_detection(
    tmp_path: Path,
    name: str,
    os_release: str,
    family: str,
    manager: str,
    immutable: str,
) -> None:
    values = run_detect(tmp_path, os_release)
    assert values["FAMILY"] == family, name
    assert values["MANAGER"] == manager, name
    assert values["IMMUTABLE"] == immutable, name


def test_deps_detect_family_matches_shell(tmp_path: Path) -> None:
    """caparazon-deps y distro-detect.sh deben coincidir en la familia."""
    cases = [
        ({"ID": "steamos", "ID_LIKE": "arch"}, "steamos"),
        ({"ID": "bazzite", "ID_LIKE": "fedora"}, "bazzite"),
        ({"ID": "nixos"}, "nixos"),
        ({"ID": "cachyos", "ID_LIKE": "arch"}, "arch"),
        ({"ID": "opensuse-tumbleweed"}, "opensuse"),
        ({"ID": "void"}, "void"),
        ({"ID": "alpine"}, "alpine"),
        ({"ID": "gentoo"}, "gentoo"),
        ({"ID": "fedora"}, "fedora"),
        ({"ID": "ubuntu", "ID_LIKE": "debian"}, "debian"),
        ({"ID": "desconocida"}, "unknown"),
    ]
    for index, (release, expected) in enumerate(cases):
        expected_dir = tmp_path / str(index)
        expected_dir.mkdir()
        assert deps_detect_family(expected_dir, release) == expected, release


def test_shell_and_go_maps_do_not_diverge() -> None:
    """install-deps.sh y caparazon-deps nombran los mismos paquetes por familia."""
    shell = (REPOSITORY_ROOT / "packaging" / "install-deps.sh").read_text(
        encoding="utf-8"
    )
    package_map = deps_json()["package_map"]
    assert isinstance(package_map, dict)
    for command, by_family in package_map.items():
        assert isinstance(by_family, dict)
        # La clave del comando aparece en el shell (en _pkg_for o DEPS_*).
        assert command in shell, command
        for family, package in by_family.items():
            if package is None:
                continue
            # Cada nombre de paquete del mapa debe estar en el shell, salvo
            # variantes de ruta (gentoo category/name) que el shell escribe
            # igual. Si falta, es divergencia real.
            assert package in shell, f"{command}@{family}={package} no está en install-deps.sh"


def test_immutable_families_have_no_system_packages() -> None:
    """En inmutables, quickshell/matugen no deben mapearse a paquete del sistema."""
    package_map = deps_json()["package_map"]
    assert isinstance(package_map, dict)
    for family in ("steamos", "bazzite", "nixos"):
        for command in ("quickshell", "matugen"):
            by_family = package_map[command]
            assert isinstance(by_family, dict)
            assert by_family[family] is None
            result = subprocess.run(
                [str(DEPS_BIN), "package", command, family],
                capture_output=True,
                text=True,
                timeout=30,
                check=False,
            )
            assert result.returncode == 0
            assert result.stdout.strip() == ""


def test_installer_uses_user_bootstrap_for_immutable() -> None:
    contents = (REPOSITORY_ROOT / "packaging" / "install-deps.sh").read_text(
        encoding="utf-8"
    )
    assert "user-bootstrap.sh" in contents
    assert "user_bootstrap" in contents
    assert "steamos-bootstrap" not in contents


def test_curl_installer_handles_no_git_and_immutable() -> None:
    contents = (REPOSITORY_ROOT / "install-curl.sh").read_text(encoding="utf-8")
    assert "tarball" in contents.lower()
    assert "bazzite" in contents.lower()
    assert "/dev/tty" in contents
    assert "GIT_TERMINAL_PROMPT" in contents

    assert "exec 0</dev/tty" not in contents
    assert 'exec bash ./install.sh "$@" </dev/tty' in contents
    assert "exec bash ./install.sh \"$@\"" in contents


def test_installed_copy_includes_every_script() -> None:
    """La copia instalada debe traer scripts/ entero (playsound incluido)."""
    contents = (REPOSITORY_ROOT / "install.sh").read_text(encoding="utf-8")
    assert '"$REPO/scripts"' in contents
    assert "playsound.sh" in contents
