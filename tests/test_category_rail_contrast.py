"""El raíl de categorías tiene que verse sobre la tarjeta.

La tarjeta del menú y la del submenú se pintan con `Theme.surface`, que es
el tono más bajo de superficie. El raíl usaba `Theme.m3SurfaceContainerLow`,
un tono casi idéntico: entre `#21191f` (raíl) y `#181117` (tarjeta) el
contraste da 1.08:1, así que la sección de categorías se perdía contra el
fondo y el menú y el submenú parecían no tener raíl.

El raíl tiene que ser un contenedor elevado. Sin borde: el color del
contenedor ya lo separa de la tarjeta y el borde lo sobraba.
"""

from __future__ import annotations

import re
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
APP_MENU = REPOSITORY_ROOT / "modules" / "appmenu" / "AppMenu.qml"
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"
RAIL_BUTTON = REPOSITORY_ROOT / "modules" / "appmenu" / "RailButton.qml"

RAIL_PROPERTIES = re.compile(r"id:\s*rail\b[^\n]*\n(.*?)\n\s*Column\s*\{", re.DOTALL)


def rail_properties(menu: Path) -> str:
    """Devuelve las propiedades propias del raíl de categorías."""
    contents = menu.read_text(encoding="utf-8")
    match = RAIL_PROPERTIES.search(contents)

    assert match is not None, f"{menu.name} no tiene raíl"
    return match.group(1)


@pytest.mark.parametrize("menu", [APP_MENU, SECOND_MENU], ids=lambda path: path.name)
def test_the_category_rail_does_not_use_the_lowest_surface(menu: Path) -> None:
    """`m3SurfaceContainerLow` se confunde con el fondo de la tarjeta."""
    properties = rail_properties(menu)

    assert "m3SurfaceContainerLow" not in properties


@pytest.mark.parametrize("menu", [APP_MENU, SECOND_MENU], ids=lambda path: path.name)
def test_the_category_rail_uses_the_theme_rail_surface(menu: Path) -> None:
    """El raíl usa la superficie "rail" del perfil activo."""
    contents = menu.read_text(encoding="utf-8")
    properties = rail_properties(menu)

    assert re.search(r"StyledSurface\s*\{\s*\n\s*id:\s*rail\b", contents)
    assert 'variant: "rail"' in properties
    assert "color: Theme.chip" not in properties


@pytest.mark.parametrize("menu", [APP_MENU, SECOND_MENU], ids=lambda path: path.name)
def test_the_category_rail_has_no_border(menu: Path) -> None:
    """El color del contenedor basta; el borde estorba."""
    properties = rail_properties(menu)

    assert "border.width" not in properties
    assert "border.color" not in properties


def test_the_selected_category_icon_keeps_the_default_tint() -> None:
    """La píldora marca la selección; el icono mantiene la tinta de reposo."""
    contents = RAIL_BUTTON.read_text(encoding="utf-8")

    assert "hover.hovered ? Theme.iconTintHover : Theme.iconTintMuted" in contents
    assert "root.selected" not in contents[contents.index("readonly property color iconColor"):contents.index("readonly property color iconColor")+160]
    assert "colorizationColor: root.iconColor" in contents
    assert "color: root.iconColor" in contents


def test_the_rail_glyph_uses_the_icon_tint() -> None:
    """El kanji del raíl sigue el mismo color que el icono."""
    contents = RAIL_BUTTON.read_text(encoding="utf-8")
    glyph = re.search(r"text:\s*root\.glyph(.*?)\n\s*\}", contents, re.DOTALL)

    assert glyph is not None
    assert "color: root.iconColor" in glyph.group(1)
    assert "Theme.iconTintMuted" in contents


def test_the_selected_category_pill_uses_the_primary_control_surface() -> None:
    """La píldora de selección usa la superficie primary del perfil activo."""
    contents = RAIL_BUTTON.read_text(encoding="utf-8")
    primary = re.search(
        r'StyledSurface \{[^}]*variant: "primary".*?opacity: root\.selected \? 1 : 0',
        contents,
        re.DOTALL,
    )

    assert primary is not None
    assert "radius: 11" in primary.group(0)
    assert "showBorder: false" in primary.group(0)
    assert 'variant: "focus"' in contents
