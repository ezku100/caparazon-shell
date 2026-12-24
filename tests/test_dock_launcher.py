"""Botón del menú de aplicaciones en el dock, apagado mientras nadie lo encienda.

El menú se abre con el kanji de la barra o con la tecla Meta. Quien use el
dock como punto de partida puede añadir ahí el mismo acceso.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SHELL = REPOSITORY_ROOT / "shell.qml"
LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
BUTTON = REPOSITORY_ROOT / "modules" / "dock" / "DockLauncher.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_the_button_is_off_by_default_and_is_saved() -> None:
    contents = read(LAYOUT)

    assert contents.count("property bool dockLauncher: false") == 2
    assert '\\"dockLauncher\\":" + (root.dockLauncher ? "true" : "false")' in contents
    assert "root.dockLauncher = adapter.dockLauncher === true;" in contents
    assert "onDockLauncherChanged: if (!root.syncing) root.save()" in contents


def test_the_button_goes_before_the_apps_in_both_directions() -> None:
    contents = read(DOCK)

    for start, music in (("id: dockRow", "id: musicWidget"), ("id: dockColumn", "id: musicTile")):
        block = contents[contents.index(start) :]
        button = block.index("DockLauncher {")
        assert block.index(music) < button < block.index("model: dock.dockApps")

    assert contents.count("visible: ShellLayout.dockLauncher") == 2


def test_the_button_toggles_the_app_menu_on_its_own_screen() -> None:
    contents = read(DOCK)
    body = contents[contents.index("function toggleLauncher()") :]
    body = body[: body.index("\n    }")]

    assert "dock.appMenuState.close()" in body
    assert "dock.appMenuState.open(dock.screen)" in body
    assert contents.count("onActivated: dock.toggleLauncher()") == 2


def test_the_shell_gives_the_dock_the_menu_state() -> None:
    contents = read(SHELL)
    dock = contents[contents.index("delegate: Dock {") :]

    assert "appMenuState: shellRoot.appMenuState" in dock[: dock.index("}")]


def test_the_button_does_not_depend_on_the_icon_theme() -> None:
    """Con un tema sin ese icono quedaría el genérico, como pasaba en la barra."""
    contents = read(BUTTON)

    assert "IconResolver" not in contents
    assert "IconImage" not in contents


def test_the_button_is_the_same_kanji_as_in_the_bar() -> None:
    contents = read(BUTTON)

    assert 'text: "猫"' in contents
    assert "color: Theme.m3Primary" in contents
    assert "font.family: Theme.fontJP" in contents


def test_the_panel_offers_the_switch_in_the_dock_tab() -> None:
    contents = read(PANEL)
    row = contents[contents.index('label: "Botón de aplicaciones"') - 300 :][:900]

    assert 'visible: root.configuring === "dock"' in row
    assert "ShellLayout.setDockLauncher(!ShellLayout.dockLauncher)" in row


def test_the_dock_tab_fits_in_marea() -> None:
    """La tarjeta tiene alto fijo: con el aviso, la última fila quedaba fuera."""
    contents = read(PANEL)

    assert "el dock no puede ir arriba: ese borde es de la barra" not in contents
    assert 'visible: ShellLayout.mareaActive && root.configuring === "bar"' in contents
    # La explicación sigue a la vista, en la etiqueta de los botones.
    assert '? " (arriba va la barra)" : ""' in contents
