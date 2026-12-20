"""Las apps se lanzan con openapp.sh, que resuelve el .desktop por su id.

`gio launch` trata su argumento como una RUTA, no como un id de .desktop:
`gio launch nuvio.desktop` busca `./nuvio.desktop` en el directorio actual y
falla con "No se pudo cargar «...»: No existe el archivo". Añadir la extensión
no arregla nada: el problema no es el nombre, es que gio no busca en las rutas
XDG de aplicaciones (ni en las de Flatpak, que viven fuera de ellas).

Por eso el dock y el menú central delegan en `openapp.sh`, que busca el
archivo en todas las rutas de aplicaciones y le pasa a gio la ruta completa.

El menú central usa siempre `openapp.sh` cuando la entrada tiene id, aunque
traiga `execute()`: ese método lanza la app dentro del cgroup del servicio y
systemd se la lleva al reiniciar la shell. openapp.sh la abre en su propio
scope para que sobreviva.
"""

from __future__ import annotations

import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
APP_MENU = REPOSITORY_ROOT / "modules" / "appmenu" / "AppMenu.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
OPEN_APP = REPOSITORY_ROOT / "modules" / "secondmenu" / "openapp.sh"


def _function_body(source: str, name: str) -> str:
    pattern = (
        "function " + name + r"\([^)]*\)[^{]*\{(.*?)\n    \}"
    )
    match = re.search(pattern, source, re.DOTALL)
    assert match is not None, f"no se encuentra {name}"
    return match.group(1)


def launch_function() -> str:
    return _function_body(APP_MENU.read_text(encoding="utf-8"), "launchEntry")


def dock_launch_function() -> str:
    return _function_body(DOCK.read_text(encoding="utf-8"), "launch")


def _strip_comments(source: str) -> str:
    """Deja el código sin comentarios: los tests miran lo que se ejecuta."""
    without_block = re.sub(r"/\*.*?\*/", "", source, flags=re.DOTALL)
    return re.sub(r"//.*", "", without_block)


def test_the_app_menu_delegates_in_openapp() -> None:
    """El menú central lanza con openapp.sh, no con gio y un id pelado."""
    body = _strip_comments(launch_function())

    assert "openAppScript" in body, (
        "el menú debe lanzar con openapp.sh: gio launch trata el id como ruta"
    )
    assert "gio" not in body, (
        "gio launch no busca en las rutas XDG: deja de usarse en el respaldo"
    )


def test_the_app_menu_launches_ids_through_openapp_before_execute() -> None:
    """Con id se va siempre por openapp.sh, no por execute().

    execute() lanza el proceso dentro del cgroup de caparazon-shell.service:
    al reiniciar la shell, systemd mata el cgroup entero y la app se cierra.
    """
    body = _strip_comments(launch_function())

    assert re.search(r"if\s*\(\s*entry\.id\s*\)", body), (
        "la rama de entry.id debe ir primero: es la que saca la app del cgroup"
    )
    assert body.index("entry.id") < body.index("entry.execute"), (
        "entry.execute sólo puede quedar como respaldo sin id"
    )
    assert "openAppScript" in body.split("entry.execute", 1)[0], (
        "la rama de entry.id debe lanzar openAppScript"
    )


def test_the_dock_menu_actions_are_scoped_out_of_the_shell_cgroup() -> None:
    """Las acciones del .desktop (nueva ventana, etc.) también van en scope.

    DockMenu las lanzaba con action.execute(), dentro del cgroup del
    servicio: al reiniciar la shell se cerraban igual que las apps.
    """
    dock_menu = (
        REPOSITORY_ROOT / "modules" / "dock" / "DockMenu.qml"
    ).read_text(encoding="utf-8")
    launch = _strip_comments(_function_body(dock_menu, "launchAction"))
    activate = _strip_comments(_function_body(dock_menu, "activate"))

    assert '"systemd-run"' in launch
    assert '"--scope"' in launch
    assert "action.execute" not in launch
    assert "action.execute" not in activate
    assert "launchAction(entry.action)" in activate


def test_the_app_menu_still_adds_the_desktop_extension() -> None:
    """openapp.sh recibe el id con extensión; el script también la tolera."""
    body = launch_function()

    assert re.search(r'"\.desktop"', body), (
        "el id debe llegar con la extensión .desktop"
    )


def test_the_dock_delegates_in_openapp() -> None:
    """El dock lanza las apps ancladas con openapp.sh."""
    body = _strip_comments(dock_launch_function())

    assert "openAppScript" in body, (
        "el dock debe lanzar con openapp.sh: gio launch trata el id como ruta"
    )
    assert not re.search(r'"gio",\s*"launch"', body), (
        "el dock no debe llamar a gio launch con el id pelado"
    )


def test_both_callers_resolve_the_same_script() -> None:
    """Dock y menú apuntan al mismo openapp.sh, no a dos copias."""
    for source in (APP_MENU.read_text(encoding="utf-8"), DOCK.read_text(encoding="utf-8")):
        assert "secondmenu/openapp.sh" in source, (
            "el script debe resolverse desde el módulo de la segunda barra"
        )


def test_open_app_scripts_are_real_paths_not_urls() -> None:
    """Qt.resolvedUrl devuelve "file:///..."; execDetached y bash no abren URLs.

    Con la URL el respaldo falla en silencio (el proceso no arranca y no queda
    rastro en el journal): hay que convertirla a ruta real antes de lanzarla.
    """
    second_menu = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"

    for source_path in (APP_MENU, DOCK, second_menu):
        source = source_path.read_text(encoding="utf-8")
        assert 'String(Qt.resolvedUrl(' in source, (
            f"{source_path.name}: el script se resuelve con Qt.resolvedUrl"
        )
        assert r'.replace(/^file:\/\//, "")' in source, (
            f"{source_path.name}: hay que quitar el esquema file:// de la URL"
        )
        assert "decodeURIComponent" in source, (
            f"{source_path.name}: una ruta con espacios llega escapada (%20)"
        )


def test_openapp_is_executable() -> None:
    """El script se invoca directamente: tiene que ser ejecutable."""
    assert OPEN_APP.exists(), "falta modules/secondmenu/openapp.sh"
    assert OPEN_APP.stat().st_mode & 0o111, "openapp.sh no es ejecutable"


def test_openapp_resolves_the_file_before_launching() -> None:
    """openapp.sh busca el .desktop y le pasa la ruta, no el id."""
    contents = OPEN_APP.read_text(encoding="utf-8")

    # Tiene que recorrer las rutas de aplicaciones, incluidas las de Flatpak.
    assert "/usr/share/applications" in contents
    assert "flatpak/exports/share/applications" in contents, (
        "las entradas de Flatpak viven fuera de las rutas XDG estándar"
    )
    # Y lanzar con la ruta completa: "$dir/$candidate.desktop".
    assert re.search(r'gio launch "\$dir/\$candidate\.desktop"', contents), (
        "gio launch necesita la ruta completa del .desktop"
    )


def test_openapp_validates_the_entry() -> None:
    """El id puede venir de fuera: se valida antes de tocar el sistema."""
    contents = OPEN_APP.read_text(encoding="utf-8")

    assert re.search(r"\^?\[A-Za-z0-9\._-\]\+\$", contents) or "A-Za-z0-9._-" in contents, (
        "la entrada debe validarse: nada de rutas ni metacaracteres"
    )
