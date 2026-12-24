"""El menú muestra el logo de Arch y CachyOS sólo en esas distribuciones."""

from __future__ import annotations

import re
from pathlib import Path

import pytest

APP_MENU = Path(__file__).resolve().parents[1] / "modules/appmenu/AppMenu.qml"


@pytest.mark.parametrize(
    ("os_release", "arch"),
    [
        ('NAME="CachyOS Linux"\nID=cachyos\nID_LIKE=arch\n', True),
        ("NAME=Arch\nID=arch\n", True),
        ('NAME="Kubuntu"\nID=ubuntu\nID_LIKE=debian\n', False),
        ("NAME=Debian\nID=debian\nHOME_URL=https://search.example/arch\n", False),
        ("", False),
    ],
)
def test_the_arch_names_depend_on_the_distribution(os_release: str, arch: bool) -> None:
    """Papirus trae el logo de Arch: en Debian no debe salir."""
    contents = APP_MENU.read_text(encoding="utf-8")
    match = re.search(r"archLike:\s*/(.+)/m\s*\.test\(osRelease\.text\(\)\)", contents)

    assert match is not None
    assert bool(re.search(match[1], os_release, re.MULTILINE)) is arch


def test_the_arch_names_go_first_there() -> None:
    contents = APP_MENU.read_text(encoding="utf-8")
    block = contents[contents.index("distroIcon: root.findIcon(") :]
    own, common = block[: block.index("\n    readonly")].split(".concat(")

    assert "root.archLike ?" in own
    names = re.findall(r'"([^"]+)"', own)
    assert names == ["cachyos", "distributor-logo-archlinux", "archlinux-logo"]
    assert "arch" not in common
