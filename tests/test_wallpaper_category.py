"""La categoría «Fondos» del menú secundario carga el selector de wallpapers."""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"
LINE_ICONS = REPOSITORY_ROOT / "modules" / "icons" / "LineIcons.js"


def test_second_menu_has_a_fondos_category() -> None:
    contents = SECOND_MENU.read_text(encoding="utf-8")

    assert 'import "../wallpaper"' in contents
    assert 'key: "fondos"' in contents
    assert 'icon: "wallpaper"' in contents
    assert 'label: "Fondos"' in contents
    assert 'root.category === "fondos"' in contents
    assert "return wallpaperComponent;" in contents
    assert "id: wallpaperComponent" in contents
    assert "WallpaperPanel {" in contents
    # El icono lineal propio está registrado con alias de tema de respaldo.
    line_icons = LINE_ICONS.read_text(encoding="utf-8")
    assert '"wallpaper": "wallpaper.svg"' in line_icons
    assert '"preferences-desktop-wallpaper": "wallpaper"' in line_icons
