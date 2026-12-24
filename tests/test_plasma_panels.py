"""Las barras de Plasma se guardan enteras, se retiran y vuelven igual.

Con ellas a la vista hay dos barras por borde y plasmashell se queda con
org.freedesktop.Notifications: la shell no recibe ni una notificación.
"""

from __future__ import annotations

import importlib.util
import os
import signal
import subprocess
import time
from pathlib import Path
from types import ModuleType

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SCRIPT = REPOSITORY_ROOT / "integration" / "bin" / "caparazon-plasma-panels.py"
INSTALLER = REPOSITORY_ROOT / "install.sh"

APPLETSRC = """[ActionPlugins][0]
RightButton;NoModifier=org.kde.contextmenu

[Containments][1]
activityId=adda8b37
lastScreen=0
plugin=org.kde.plasma.folder

[Containments][1][Wallpaper][org.kde.image][General]
Image=/home/x/fondo.png

[Containments][20]
lastScreen=0
location=3
plugin=org.kde.panel

[Containments][20][Applets][21]
plugin=org.kde.plasma.kickoff

[Containments][20][Applets][22]
plugin=org.kde.plasma.systemtray

[Containments][20][Applets][22][Configuration]
SystrayContainmentId=30

[Containments][20][General]
AppletOrder=21;22

[Containments][30]
plugin=org.kde.plasma.private.systemtray

[Containments][30][Applets][31]
plugin=org.kde.plasma.notifications

[ScreenMapping]
itemsOnDisabledScreens=
"""
PLASMASHELLRC = """[PlasmaViews][Panel 20]
floating=1

[PlasmaViews][Panel 20][Defaults]
thickness=32

[Updates]
performed=x.js
"""


def module() -> ModuleType:
    spec = importlib.util.spec_from_file_location("plasma_panels", SCRIPT)
    assert spec is not None and spec.loader is not None
    loaded = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(loaded)
    return loaded


def test_hiding_takes_the_panel_with_its_applets_and_tray() -> None:
    kept, saved = module().split_applets(APPLETSRC, {20})

    assert "[Containments][1]\n" in kept
    assert "fondo.png" in kept
    assert "[ScreenMapping]" in kept
    assert "Containments][20]" not in kept
    assert "Containments][30]" not in kept
    assert "[Containments][20][Applets][21]" in saved
    assert "[Containments][30][Applets][31]" in saved


def test_hiding_takes_the_geometry_of_the_panel() -> None:
    kept, saved = module().split_views(PLASMASHELLRC, {20})

    assert kept == "[Updates]\nperformed=x.js\n"
    assert "thickness=32" in saved


def lines(text: str) -> list[str]:
    return sorted(line for line in text.split("\n") if line)


def test_showing_gives_back_every_line() -> None:
    panels = module()
    kept, saved = panels.split_applets(APPLETSRC, {20})
    kept_views, saved_views = panels.split_views(PLASMASHELLRC, {20})

    applets, views = panels.join(kept, saved, kept_views, saved_views)

    assert lines(applets) == lines(APPLETSRC)
    assert lines(views) == lines(PLASMASHELLRC)


def test_showing_renumbers_when_plasma_reused_an_id() -> None:
    """Un widget añadido mientras tanto puede llevar el número de la barra."""
    panels = module()
    kept, saved = panels.split_applets(APPLETSRC, {20})
    kept += "\n[Containments][1][Applets][20]\nplugin=org.kde.plasma.notes\n"

    applets, views = panels.join(kept, saved, "", "[PlasmaViews][Panel 20]\na=1\n")

    # Los números guardados eran 20..31 y ya hay un 20: se suman 31.
    assert "[Containments][1][Applets][20]\nplugin=org.kde.plasma.notes" in applets
    assert "[Containments][51]\n" in applets
    assert "[Containments][51][Applets][52]" in applets
    assert "AppletOrder=52;53" in applets
    assert "SystrayContainmentId=61" in applets
    assert "[Containments][61][Applets][62]" in applets
    assert "[PlasmaViews][Panel 51]" in views


def test_without_plasma_nothing_is_written(tmp_path: Path) -> None:
    config = tmp_path / ".config"
    config.mkdir()
    applets = config / "plasma-org.kde.plasma.desktop-appletsrc"
    applets.write_text(APPLETSRC, encoding="utf-8")

    result = subprocess.run(  # noqa: S603
        ["python3", str(SCRIPT), "ocultar"],  # noqa: S607
        env={
            "HOME": str(tmp_path),
            "PATH": "/usr/bin:/bin",
            "XDG_RUNTIME_DIR": str(tmp_path / "runtime"),
        },
        capture_output=True,
        text=True,
        check=False,
    )

    assert result.returncode == 3
    assert applets.read_text(encoding="utf-8") == APPLETSRC
    assert list(config.iterdir()) == [applets]


def test_the_installer_hides_the_panels_once_and_gives_them_back() -> None:
    contents = INSTALLER.read_text(encoding="utf-8")

    assert "caparazon-plasma-panels.py" in contents
    # Una actualización no debe volver a ocultar lo que se decidió mostrar.
    assert '[ -e "$PLASMA_PANELS_STATE" ]' in contents
    uninstall = contents[contents.index("\nuninstall() {") :]
    assert uninstall.index("caparazon-plasma-panels\" mostrar") < uninstall.index(
        'rm -f "$BIN_DIR/caparazon-plasma-panels"'
    )


def test_the_shell_starts_after_its_helpers_and_the_panels() -> None:
    """Arrancaba antes de instalar caparazon-wm: elegía mal el monitor."""
    contents = INSTALLER.read_text(encoding="utf-8")
    steps = contents[contents.rindex("    instalar)") :]

    start = steps.index('install_shell_service "$ACTIVE_SHELL_DIR"')
    assert steps.index("install_bridge") < start
    assert steps.index("install_scale") < start
    assert steps.index("hide_plasma_panels") < start


# --- Con órdenes falsas: qué pasa cuando algo sale mal ----------------------


def executable(path: Path, body: str) -> None:
    path.write_text(f"#!/bin/bash\n{body}\n", encoding="utf-8")
    path.chmod(0o755)


@pytest.fixture
def plasma(tmp_path: Path) -> Path:
    """Un HOME con una barra, y un systemctl que apunta lo que se le pide."""
    config = tmp_path / ".config"
    config.mkdir()
    (config / "plasma-org.kde.plasma.desktop-appletsrc").write_text(
        APPLETSRC, encoding="utf-8"
    )
    (config / "plasmashellrc").write_text(PLASMASHELLRC, encoding="utf-8")
    tools = tmp_path / "bin"
    tools.mkdir()
    executable(
        tools / "gdbus",
        'case "$*" in *evaluateScript*) echo "(\'ids:20\',)" ;; *) exit 1 ;; esac',
    )
    executable(tools / "systemctl", f'echo "$*" >> "{tmp_path}/systemctl.log"')
    executable(tools / "quickshell", "exit 0")
    return tmp_path


def environ(home: Path) -> dict[str, str]:
    return {
        "HOME": str(home),
        "PATH": f"{home / 'bin'}:/usr/bin:/bin",
        "XDG_CONFIG_HOME": str(home / ".config"),
        "XDG_RUNTIME_DIR": str(home / "runtime"),
        "CAPARAZON_COMPOSITOR": "kde",
    }


def panels_command(home: Path, order: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(  # noqa: S603
        ["python3", str(SCRIPT), order],  # noqa: S607
        env=environ(home),
        capture_output=True,
        text=True,
        check=False,
    )


def panel_count(home: Path) -> int:
    path = home / ".config" / "plasma-org.kde.plasma.desktop-appletsrc"
    return path.read_text(encoding="utf-8").count("plugin=org.kde.panel\n")


def test_a_failed_restart_is_reported(plasma: Path) -> None:
    """systemd rechaza el cuarto arranque en un minuto: no se puede callar."""
    executable(
        plasma / "bin" / "systemctl",
        f'echo "$*" >> "{plasma}/systemctl.log"\n[ "$2" != start ]',
    )

    result = panels_command(plasma, "ocultar")

    assert result.returncode != 0
    assert "systemctl --user start plasma-plasmashell.service" in result.stderr
    assert "ocultas:" not in result.stdout


def test_the_restart_limit_of_systemd_is_cleared_first(plasma: Path) -> None:
    assert panels_command(plasma, "ocultar").returncode == 0

    log = (plasma / "systemctl.log").read_text(encoding="utf-8")
    assert log.index("reset-failed plasma-plasmashell.service") < log.index(
        "--user start plasma-plasmashell.service"
    )


def test_interrupting_the_stop_brings_plasma_back(plasma: Path) -> None:
    executable(
        plasma / "bin" / "systemctl",
        f'echo "$*" >> "{plasma}/systemctl.log"\n[ "$2" = stop ] && sleep 5\nexit 0',
    )
    log = plasma / "systemctl.log"
    # Lo lanzado en segundo plano hereda SIGINT ignorado: se restaura.
    with subprocess.Popen(  # noqa: S603
        ["env", "--default-signal=INT", "python3", str(SCRIPT), "ocultar"],  # noqa: S607
        env=environ(plasma),
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    ) as process:
        deadline = time.monotonic() + 10
        while not (log.exists() and "stop" in log.read_text(encoding="utf-8")):
            assert time.monotonic() < deadline
            time.sleep(0.05)
        os.killpg(process.pid, signal.SIGINT)

    assert "--user start plasma-plasmashell.service" in log.read_text(encoding="utf-8")
    assert panel_count(plasma) == 1


def test_showing_does_not_repeat_a_panel_that_never_left(plasma: Path) -> None:
    """Un disco lleno entre la copia y el recorte dejaba la barra repetida."""
    assert panels_command(plasma, "ocultar").returncode == 0
    config = plasma / ".config"
    applets = config / "plasma-org.kde.plasma.desktop-appletsrc"
    applets.write_text(APPLETSRC, encoding="utf-8")

    assert panels_command(plasma, "mostrar").returncode == 0

    assert lines(applets.read_text(encoding="utf-8")) == lines(APPLETSRC)
    views = (config / "plasmashellrc").read_text(encoding="utf-8")
    assert lines(views) == lines(PLASMASHELLRC)


def test_a_linked_config_stays_linked(plasma: Path) -> None:
    applets = plasma / ".config" / "plasma-org.kde.plasma.desktop-appletsrc"
    dotfiles = plasma / "dotfiles"
    applets.rename(dotfiles)
    applets.symlink_to(dotfiles)

    assert panels_command(plasma, "ocultar").returncode == 0

    assert applets.is_symlink()
    assert "org.kde.panel" not in dotfiles.read_text(encoding="utf-8")


def test_the_way_back_works_without_local_bin_in_the_path(plasma: Path) -> None:
    result = panels_command(plasma, "ocultar")

    assert f"{SCRIPT} mostrar" in result.stdout


def installer_step(home: Path, calls: str, **extra: str) -> str:
    """Un paso del instalador, sin terminal: como al pulsar Actualizar."""
    source = INSTALLER.read_text(encoding="utf-8")
    functions = source[: source.index('\nCOMMAND="instalar"')]
    script = home / "funciones.sh"
    script.write_text(f"{functions}\n{calls}\n", encoding="utf-8")
    bin_dir = home / ".local" / "bin"
    bin_dir.mkdir(parents=True, exist_ok=True)
    installed = bin_dir / "caparazon-plasma-panels"
    installed.write_bytes(SCRIPT.read_bytes())
    installed.chmod(0o755)
    return subprocess.run(  # noqa: S603
        ["bash", str(script)],  # noqa: S607
        env=environ(home) | extra,
        stdin=subprocess.DEVNULL,
        capture_output=True,
        text=True,
        check=True,
    ).stdout


def test_updating_from_the_shell_does_not_hide_the_panels(plasma: Path) -> None:
    """Sin terminal nadie puede contestar: antes se tomaba como un sí."""
    output = installer_step(plasma, "hide_plasma_panels")

    assert panel_count(plasma) == 1
    assert f"{plasma}/.local/bin/caparazon-plasma-panels ocultar" in output
    # Sin decidir: el siguiente ./install.sh en una terminal sí pregunta.
    assert not (plasma / ".config/caparazon/plasma-panels/estado").exists()


def test_accepting_everything_hides_the_panels(plasma: Path) -> None:
    installer_step(plasma, "hide_plasma_panels", ASSUME_YES="1")

    assert panel_count(plasma) == 0


def test_without_quickshell_the_panels_stay(plasma: Path) -> None:
    """Sin nada que las sustituya, el escritorio quedaba sin ninguna barra."""
    calls = (
        'command() { [ "$2" = quickshell ] && return 1; builtin command "$@"; }\n'
        "hide_plasma_panels"
    )
    installer_step(plasma, calls, ASSUME_YES="1")

    assert panel_count(plasma) == 1


def test_uninstalling_stops_the_shell_before_showing_the_panels() -> None:
    """Plasma pide las notificaciones una sola vez, al arrancar."""
    contents = INSTALLER.read_text(encoding="utf-8")
    uninstall = contents[contents.index("\nuninstall() {") :]

    assert uninstall.index("disable --now caparazon-shell.service") < uninstall.index(
        'caparazon-plasma-panels" mostrar'
    )


def test_the_help_says_that_yes_also_hides_the_panels(tmp_path: Path) -> None:
    result = subprocess.run(  # noqa: S603
        ["bash", str(INSTALLER), "help"],  # noqa: S607
        env={"HOME": str(tmp_path), "PATH": "/usr/bin:/bin"},
        capture_output=True,
        text=True,
        check=True,
    )
    option = result.stdout[result.stdout.index("-y, --yes    ") :]

    assert "barras de Plasma" in option[: option.index("Notas:")]
