"""Desinstalar devuelve Meta al lanzador de Plasma, tal como estaba.

El instalador se la quita a plasmashell para el menú de Caparazón. Sin esto,
al desinstalar la tecla Meta se quedaba sin hacer nada.
"""

from __future__ import annotations

import subprocess
from pathlib import Path

import pytest

INSTALLER = Path(__file__).resolve().parents[1] / "install.sh"
PREFIX = "activate application launcher="
TAIL = ",Meta\\tAlt+F1,Activar el lanzador de aplicaciones"


def run_functions(tmp_path: Path, calls: str) -> None:
    """Ejecuta funciones sueltas del instalador en un HOME aislado."""
    source = INSTALLER.read_text(encoding="utf-8")
    functions = source[: source.index('\nCOMMAND="instalar"')]
    script = tmp_path / "funciones.sh"
    script.write_text(f"{functions}\n{calls}\n", encoding="utf-8")
    subprocess.run(  # noqa: S603
        ["bash", str(script)],  # noqa: S607
        env={
            "HOME": str(tmp_path),
            "PATH": "/usr/bin:/bin",
            "XDG_CONFIG_HOME": str(tmp_path / ".config"),
            "XDG_RUNTIME_DIR": str(tmp_path / "runtime"),
            "CAPARAZON_COMPOSITOR": "kde",
        },
        check=True,
        capture_output=True,
        text=True,
    )


def launcher_line(tmp_path: Path) -> str:
    contents = (tmp_path / ".config" / "kglobalshortcutsrc").read_text(encoding="utf-8")
    return next(line for line in contents.splitlines() if line.startswith(PREFIX))


@pytest.mark.parametrize("previous", ["Meta\\tAlt+F1", "Meta"])
def test_uninstalling_gives_meta_back(tmp_path: Path, previous: str) -> None:
    config = tmp_path / ".config" / "kglobalshortcutsrc"
    config.parent.mkdir()
    config.write_text(f"[plasmashell]\n{PREFIX}{previous}{TAIL}\n", encoding="utf-8")

    # Dos veces: una actualización vuelve a pasar por el instalador.
    run_functions(tmp_path, "bind_shortcut_key; bind_shortcut_key")
    assert launcher_line(tmp_path) == f"{PREFIX}Alt+F1{TAIL}"

    run_functions(tmp_path, "remove_shortcut")
    assert launcher_line(tmp_path) == f"{PREFIX}{previous}{TAIL}"


def test_uninstalling_respects_a_launcher_that_never_used_meta(tmp_path: Path) -> None:
    config = tmp_path / ".config" / "kglobalshortcutsrc"
    config.parent.mkdir()
    config.write_text(f"[plasmashell]\n{PREFIX}Alt+F2{TAIL}\n", encoding="utf-8")

    run_functions(tmp_path, "bind_shortcut_key; remove_shortcut")

    assert launcher_line(tmp_path) == f"{PREFIX}Alt+F2{TAIL}"
