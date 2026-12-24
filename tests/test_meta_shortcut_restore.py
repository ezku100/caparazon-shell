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


def run_functions(tmp_path: Path, calls: str, path: str = "/usr/bin:/bin") -> str:
    """Ejecuta funciones sueltas del instalador en un HOME aislado."""
    source = INSTALLER.read_text(encoding="utf-8")
    functions = source[: source.index('\nCOMMAND="instalar"')]
    script = tmp_path / "funciones.sh"
    script.write_text(f"{functions}\n{calls}\n", encoding="utf-8")
    result = subprocess.run(  # noqa: S603
        ["bash", str(script)],  # noqa: S607
        env={
            "HOME": str(tmp_path),
            "PATH": path,
            "XDG_CONFIG_HOME": str(tmp_path / ".config"),
            "XDG_RUNTIME_DIR": str(tmp_path / "runtime"),
            "CAPARAZON_COMPOSITOR": "kde",
        },
        check=True,
        capture_output=True,
        text=True,
    )
    return result.stdout


def fake_gdbus(
    tmp_path: Path, owner: str, keys: str = "[([16777250, 0, 0, 0],)]"
) -> tuple[str, Path]:
    """Un gdbus que apunta las llamadas y dice que Meta es de `owner`."""
    tools = tmp_path / "bin"
    tools.mkdir()
    calls = tmp_path / "gdbus.log"
    stub = tools / "gdbus"
    stub.write_text(
        f'#!/bin/bash\nprintf "%s\\n" "$*" >> "{calls}"\n'
        f"case \"$*\" in *actionList*) echo \"(['{owner}', '_launch'],)\" ;;\n"
        f" *.shortcutKeys*) echo '({keys},)' ;; esac\n",
        encoding="utf-8",
    )
    stub.chmod(0o755)
    return f"{tools}:/usr/bin:/bin", calls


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


def test_meta_opens_the_menu_without_restarting_the_session(tmp_path: Path) -> None:
    """KWin sólo lee kglobalshortcutsrc al arrancar: se registra por D-Bus."""
    path, calls = fake_gdbus(tmp_path, "net.local.quickshell-2.desktop")

    output = run_functions(
        tmp_path, "bind_shortcut_key; activate_menu_shortcut", path
    )

    log = calls.read_text(encoding="utf-8")
    free = log.index("activate application launcher")
    register = log.index("doRegister ['net.local.quickshell-2.desktop'")
    bind = log.index("setForeignShortcutKeys ['net.local.quickshell-2.desktop'")
    assert free < register < bind
    assert "[([16777250,0,0,0],)]" in log[bind:]
    assert "Meta ya abre el menu" in output


def test_the_restart_notice_stays_when_meta_could_not_be_bound(tmp_path: Path) -> None:
    path, _ = fake_gdbus(tmp_path, "plasmashell")

    output = run_functions(tmp_path, "activate_menu_shortcut", path)

    assert "al reiniciar el compositor" in output


def test_uninstalling_releases_meta_before_giving_it_back(tmp_path: Path) -> None:
    path, calls = fake_gdbus(tmp_path, "net.local.quickshell-2.desktop")
    run_functions(tmp_path, "bind_shortcut_key", path)
    calls.unlink()

    run_functions(tmp_path, "remove_shortcut", path)

    log = calls.read_text(encoding="utf-8")
    release = log.index("setForeignShortcutKeys ['net.local.quickshell-2.desktop'")
    assert release < log.index("activate application launcher")
    assert "[([16777250, 0, 0, 0],)]" in log[release:]


@pytest.mark.parametrize("previous", ["Meta", "Meta\\tAlt+F1"])
def test_without_saved_keys_the_factory_ones_are_used(
    tmp_path: Path, previous: str
) -> None:
    """Plasma podía no responder al instalar: quedan los atajos de fábrica."""
    config = tmp_path / ".config" / "kglobalshortcutsrc"
    config.parent.mkdir()
    config.write_text(f"[plasmashell]\n{PREFIX}{previous}{TAIL}\n", encoding="utf-8")
    path, calls = fake_gdbus(tmp_path, "plasmashell", keys="")
    run_functions(tmp_path, "bind_shortcut_key", path)
    calls.unlink()

    run_functions(tmp_path, "remove_shortcut", path)

    log = calls.read_text(encoding="utf-8")
    second = ",([150994992,0,0,0],)" if "Alt+F1" in previous else ""
    assert f"[([16777250,0,0,0],){second}]" in log


def test_a_launcher_on_meta_and_another_key_comes_back_exactly(tmp_path: Path) -> None:
    """Meta+Espacio volvía como Meta sola: se guardan los códigos reales."""
    config = tmp_path / ".config" / "kglobalshortcutsrc"
    config.parent.mkdir()
    config.write_text(f"[plasmashell]\n{PREFIX}Meta+Space{TAIL}\n", encoding="utf-8")
    path, calls = fake_gdbus(tmp_path, "plasmashell", "[([268435488, 0, 0, 0],)]")
    # Dos veces: actualizar no debe cambiar los códigos guardados.
    run_functions(tmp_path, "bind_shortcut_key; bind_shortcut_key", path)
    calls.unlink()

    run_functions(tmp_path, "remove_shortcut", path)

    log = calls.read_text(encoding="utf-8")
    assert "[([268435488, 0, 0, 0],)]" in log
    assert "[([16777250,0,0,0],)]" not in log
    assert launcher_line(tmp_path) == f"{PREFIX}Meta+Space{TAIL}"


def test_meta_comes_back_after_updating_an_older_install(tmp_path: Path) -> None:
    """La versión anterior ya se la había quitado sin guardar copia."""
    config = tmp_path / ".config" / "kglobalshortcutsrc"
    config.parent.mkdir()
    config.write_text(
        f"[plasmashell]\n{PREFIX}Alt+F1{TAIL}\n\n"
        "[services][net.local.quickshell-2.desktop]\n_launch=Meta\n",
        encoding="utf-8",
    )

    run_functions(tmp_path, "bind_shortcut_key; bind_shortcut_key; remove_shortcut")

    assert launcher_line(tmp_path) == f"{PREFIX}Meta\\tAlt+F1{TAIL}"


def test_a_launcher_only_on_alt_f1_does_not_get_meta(tmp_path: Path) -> None:
    config = tmp_path / ".config" / "kglobalshortcutsrc"
    config.parent.mkdir()
    config.write_text(f"[plasmashell]\n{PREFIX}Alt+F1{TAIL}\n", encoding="utf-8")

    run_functions(tmp_path, "bind_shortcut_key; bind_shortcut_key; remove_shortcut")

    assert launcher_line(tmp_path) == f"{PREFIX}Alt+F1{TAIL}"
