#!/usr/bin/env python3
"""Retira las barras de Plasma y las devuelve tal como estaban.

    caparazon-plasma-panels ocultar | mostrar | estado

Plasma no tiene un "ocultar del todo": el modo automático las saca al tocar el
borde, justo donde vive la barra de Caparazón, y mientras exista una bandeja
plasmashell retiene org.freedesktop.Notifications. Por eso se guardan sus
grupos de configuración (widgets, bandeja y geometría) y se quitan de los
archivos de Plasma. Eso sólo es seguro con plasmashell parado, así que se
detiene un instante y se vuelve a arrancar.

Códigos: 0 hecho o nada que hacer, 3 Plasma no responde.
"""

from __future__ import annotations

import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")
APPLETS = CONFIG / "plasma-org.kde.plasma.desktop-appletsrc"
VIEWS = CONFIG / "plasmashellrc"
STORE = CONFIG / "caparazon" / "plasma-panels"
STATE = STORE / "estado"
UNIT = "plasma-plasmashell.service"
PLASMA = "org.kde.plasmashell"

HEADER = re.compile(r"^\[.*\]$")
CONTAINMENT = re.compile(r"^\[Containments\]\[(\d+)\]")
VIEW = re.compile(r"^\[PlasmaViews\]\[Panel (\d+)\]")
APPLET_ID = re.compile(r"\[(?:Containments|Applets)\]\[(\d+)\]")
TRAY = re.compile(r"^SystrayContainmentId=(\d+)$", re.MULTILINE)
PLUGIN = re.compile(r"^plugin=.*$", re.MULTILINE)


# --- Texto: grupos de KConfig, sin perder una línea -------------------------


def groups(text: str) -> list[str]:
    """El archivo partido en grupos, cada uno con su cabecera y sus líneas."""
    found: list[list[str]] = [[]]
    for line in text.splitlines(keepends=True):
        if HEADER.match(line.rstrip("\n")):
            found.append([])
        found[-1].append(line)
    return ["".join(group) for group in found if group]


def split(text: str, pattern: re.Pattern[str], ids: set[int]) -> tuple[str, str]:
    kept, saved = [], []
    for group in groups(text):
        match = pattern.match(group)
        (saved if match and int(match[1]) in ids else kept).append(group)
    return "".join(kept), "".join(saved)


def split_applets(text: str, panels: set[int]) -> tuple[str, str]:
    """Separa las barras y las bandejas del sistema que cuelgan de ellas."""
    _, own = split(text, CONTAINMENT, panels)
    trays = {int(tray) for tray in TRAY.findall(own)}
    return split(text, CONTAINMENT, panels | trays)


def split_views(text: str, panels: set[int]) -> tuple[str, str]:
    return split(text, VIEW, panels)


def shift(applets: str, views: str, offset: int) -> tuple[str, str]:
    """Suma `offset` a todos los números de barra y de widget guardados."""

    def add(match: re.Match[str]) -> str:
        return str(int(match[0]) + offset)

    def header(match: re.Match[str]) -> str:
        return re.sub(r"\d+", add, match[0])

    applets = APPLET_ID.sub(header, applets)
    applets = re.sub(
        r"^(?:SystrayContainmentId|AppletOrder)=.*$", header, applets, flags=re.M
    )
    views = re.sub(r"^\[PlasmaViews\]\[Panel \d+\]", header, views, flags=re.M)
    return applets, views


def still_there(now: str, saved: str) -> set[int]:
    """Barras guardadas que siguen en su sitio, con los mismos widgets.

    Pasa si un corte (disco lleno, apagón) llegó con la copia ya hecha.
    """

    def shape(text: str) -> set[tuple[str, ...]]:
        return {
            (group.split("\n", 1)[0], *PLUGIN.findall(group))
            for group in groups(text)
            if CONTAINMENT.match(group)
        }

    panels = {
        int(match[1])
        for group in groups(saved)
        if (match := CONTAINMENT.match(group)) and "\nplugin=org.kde.panel\n" in group
    }
    current = shape(now)
    return {
        panel for panel in panels if shape(split_applets(saved, {panel})[1]) <= current
    }


def missing(text: str, extra: str) -> str:
    """Los grupos de `extra` que `text` todavía no tiene."""
    present = {group.split("\n", 1)[0] for group in groups(text)}
    return "".join(
        group for group in groups(extra) if group.split("\n", 1)[0] not in present
    )


def join(kept: str, saved: str, kept_views: str, saved_views: str) -> tuple[str, str]:
    """Reúne lo guardado con la configuración actual, sin repetir números."""
    there = still_there(kept, saved)
    saved, _ = split_applets(saved, there)
    saved_views, own_views = split_views(saved_views, there)
    kept_views = append(kept_views, missing(kept_views, own_views))
    used = {int(number) for number in APPLET_ID.findall(kept)}
    stored = {int(number) for number in APPLET_ID.findall(saved)}
    if used & stored:
        saved, saved_views = shift(saved, saved_views, max(used | stored))
    return append(kept, saved), append(kept_views, missing(kept_views, saved_views))


def append(text: str, extra: str) -> str:
    if text and extra and not text.endswith("\n\n"):
        text = text.rstrip("\n") + "\n\n"
    return text + extra


# --- Plasma -----------------------------------------------------------------


def run(*command: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(command, capture_output=True, text=True, check=False)


def panel_ids() -> set[int] | None:
    """Las barras que Plasma muestra ahora; None si no responde."""
    result = run(
        "gdbus", "call", "--session", "--timeout", "10",
        "--dest", PLASMA, "--object-path", "/PlasmaShell",
        "--method", "org.kde.PlasmaShell.evaluateScript",
        'print("ids:" + panels().map(p => p.id).join(","))',
    )
    match = re.search(r"ids:([\d,]*)", result.stdout)
    if result.returncode != 0 or match is None:
        return None
    return {int(number) for number in match[1].split(",") if number}


def plasma_pid() -> int | None:
    """El plasmashell de este bus: puede haber otra sesión del mismo usuario."""
    result = run(
        "gdbus", "call", "--session",
        "--dest", "org.freedesktop.DBus", "--object-path", "/org/freedesktop/DBus",
        "--method", "org.freedesktop.DBus.GetConnectionUnixProcessID", PLASMA,
    )
    match = re.search(r"uint32 (\d+)", result.stdout)
    return int(match[1]) if match else None


def alive(pid: int | None) -> bool:
    return pid is not None and Path(f"/proc/{pid}").exists()


class StoppedPlasma:
    """plasmashell parado mientras se tocan sus archivos; siempre vuelve."""

    def __enter__(self) -> None:
        pid = plasma_pid()
        self.unit = run("systemctl", "--user", "is-active", UNIT).returncode == 0
        try:
            if self.unit:
                run("systemctl", "--user", "stop", UNIT)
            else:
                run("kquitapp6", "plasmashell")
            deadline = time.monotonic() + 15
            while alive(pid):
                if time.monotonic() > deadline:
                    raise SystemExit("plasmashell no se detuvo: no se toca nada")
                time.sleep(0.2)
        except BaseException:  # También Ctrl+C: aquí Python no llama a __exit__.
            self.start()
            raise

    def __exit__(self, *_: object) -> None:
        self.start()

    def start(self) -> None:
        if self.unit:
            # systemd rechaza el cuarto arranque en un minuto si no se limpia.
            run("systemctl", "--user", "reset-failed", UNIT)
            if run("systemctl", "--user", "start", UNIT).returncode != 0:
                raise SystemExit(
                    "plasmashell no arranco. Prueba con:\n"
                    f"  systemctl --user start {UNIT}"
                )
        elif plasma_pid() is None:
            subprocess.Popen(  # noqa: S603
                ["plasmashell"],
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8") if path.is_file() else ""


def write(path: Path, text: str) -> None:
    """Escritura atómica que conserva los permisos y los enlaces simbólicos."""
    path = path.resolve()
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".caparazon")
    temporary.write_text(text, encoding="utf-8")
    if path.exists():
        shutil.copymode(path, temporary)
    temporary.replace(path)


# --- Órdenes ----------------------------------------------------------------


def state() -> str:
    return read(STATE).strip() or "sin decidir"


def hide() -> int:
    if state() == "ocultas":
        print("Las barras de Plasma ya estan ocultas.")
        return 0
    panels = panel_ids()
    if panels is None:
        print("Plasma no responde: no se tocan sus barras.", file=sys.stderr)
        return 3
    if panels:
        with StoppedPlasma():
            applets, views = read(APPLETS), read(VIEWS)
            kept, saved = split_applets(applets, panels)
            kept_views, saved_views = split_views(views, panels)
            # Primero la copia: si algo falla después, no se pierde nada.
            write(STORE / "original" / APPLETS.name, applets)
            write(STORE / "original" / VIEWS.name, views)
            write(STORE / APPLETS.name, saved)
            write(STORE / VIEWS.name, saved_views)
            write(STATE, "ocultas\n")
            write(APPLETS, kept)
            write(VIEWS, kept_views)
    else:
        write(STATE, "visibles\n")
    print(f"Barras de Plasma ocultas: {len(panels)}. Para recuperarlas:")
    print(f"  {Path(sys.argv[0]).resolve()} mostrar")
    return 0


def show() -> int:
    if state() != "ocultas":
        print("Las barras de Plasma no estan ocultas.")
        return 0
    if panel_ids() is None:
        print("Plasma no responde: abre la sesion de Plasma primero.", file=sys.stderr)
        return 3
    with StoppedPlasma():
        applets, views = join(
            read(APPLETS),
            read(STORE / APPLETS.name),
            read(VIEWS),
            read(STORE / VIEWS.name),
        )
        write(APPLETS, applets)
        write(VIEWS, views)
        write(STATE, "visibles\n")
    print("Barras de Plasma devueltas.")
    return 0


def main(arguments: list[str]) -> int:
    commands = {"ocultar": hide, "mostrar": show}
    if arguments == ["estado"]:
        print(state())
        return 0
    if len(arguments) != 1 or arguments[0] not in commands:
        print("Uso: caparazon-plasma-panels ocultar|mostrar|estado", file=sys.stderr)
        return 2
    return commands[arguments[0]]()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
