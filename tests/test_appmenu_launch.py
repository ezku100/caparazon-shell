"""El menú central lanza las apps con un id que gio pueda resolver.

`gio launch` no busca en las rutas XDG: trata su argumento como una ruta y
falla con "No se pudo cargar". El id que da DesktopEntries no lleva la
extensión (es "heroic", no "heroic.desktop"), así que el respaldo del menú
nunca encontraba la entrada y la app no abría.

El camino normal es `entry.execute()`, que sí funciona; este contrato vigila
el respaldo, que se usa cuando una entrada no trae el método.
"""

from __future__ import annotations

import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
APP_MENU = REPOSITORY_ROOT / "modules" / "appmenu" / "AppMenu.qml"


def launch_function() -> str:
    contents = APP_MENU.read_text(encoding="utf-8")
    match = re.search(
        r"function launchEntry\(entry\)[^{]*\{(.*?)\n    \}", contents, re.DOTALL
    )
    assert match is not None, "no se encuentra launchEntry en el menú central"
    return match.group(1)


def test_the_fallback_launch_resolves_the_desktop_file() -> None:
    """El respaldo de gio necesita el nombre con extensión .desktop."""
    body = launch_function()

    assert "gio" in body, "el menú debe seguir teniendo un respaldo con gio"
    # El id de DesktopEntries no lleva extensión: hay que añadirsela.
    assert re.search(r'"\.desktop"', body), (
        "el respaldo debe pasar el id con la extensión .desktop"
    )


def test_the_fallback_does_not_launch_a_bare_id() -> None:
    """Un id pelado no lo resuelve gio: siempre falla."""
    body = launch_function()

    # No vale String(entry.id) a secas como argumento de gio.
    assert not re.search(r'"gio",\s*"launch",\s*String\(entry\.id\)\s*\)', body), (
        "gio no busca en las rutas XDG: el id necesita la extensión .desktop"
    )
