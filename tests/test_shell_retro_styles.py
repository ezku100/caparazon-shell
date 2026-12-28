"""Contrato de la forma Retro: cápsula con las esquinas cuadradas.

Retro es una forma (ShellLayout.shellShape = "retro") que comparte la
maquinaria de Cápsula (silueta rectangular, pieza pegada o flotante); el
filo de énfasis es un interruptor aparte (shellBorder) que vale para
todas las formas. Todas las esquinas salen rectas: los tokens de radio
del tema valen 0 y los radios fijos (incluidos los circulitos y píldoras
de la barra) pasan por ShellLayout.retroRadius. Excepciones: los anillos
de progreso y la carátula circular del widget de música del dock, que se
quedan circulares.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"
LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def test_the_layout_validates_and_flags_the_retro_shape() -> None:
    layout = contents(LAYOUT)

    assert 'return value === "caparazon" || value === "capsula"\n            || value === "retro";' in layout
    assert 'readonly property bool shellRetro: root.shellShape === "retro"' in layout
    # Retro es familia de cápsula: silueta rectangular.
    assert '|| root.shellShape === "retro"' in layout
    # El filo de énfasis es un interruptor aparte, igual para todas las
    # formas (ya no depende de la forma).
    assert "readonly property bool shellAccentBorder: root.shellBorder" in layout
    # Legado: "retro-borde"/"retro-liso" migran a la forma retro y el
    # sufijo decide el filo.
    assert 'if (style === "retro-borde")\n            return "retro";' in layout
    assert 'if (style === "retro-liso")\n            return "retro";' in layout
    assert '|| style === "retro-borde";' in layout


def test_the_layout_maps_retro_to_square_corners() -> None:
    layout = contents(LAYOUT)

    assert "function retroRadius(value)" in layout
    assert "return root.shellRetro ? 0 : value;" in layout


def test_the_theme_squares_its_radius_tokens_in_retro() -> None:
    theme = contents(THEME)

    assert "readonly property int radius:    ShellLayout.shellRetro ? 0 : 16" in theme
    assert "readonly property int capsuleRadius: ShellLayout.shellRetro ? 0 : 16" in theme


def test_the_shell_surfaces_route_their_radii_through_retro_radius() -> None:
    """Los radios fijos de menús, barra y tarjetas pasan por retroRadius:
    en retro salen rectos y en el resto conservan su valor."""
    for path in (
        REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml",
        REPOSITORY_ROOT / "modules" / "appmenu" / "AppMenu.qml",
        REPOSITORY_ROOT / "modules" / "bar" / "ResourceRing.qml",
        REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml",
    ):
        assert "ShellLayout.retroRadius(" in contents(path)


def test_the_small_circles_square_in_retro_but_the_rings_do_not() -> None:
    """Los circulitos y píldoras de la barra (lanzador, escritorios, red,
    energía, bandeja…) salen rectos en retro; los anillos de progreso
    son la única forma que se queda circular."""
    ring = contents(REPOSITORY_ROOT / "modules" / "bar" / "ResourceRing.qml")
    assert "radius: width / 2" in ring, "el círculo del anillo debe quedar intacto"

    for path in (
        REPOSITORY_ROOT / "modules" / "bar" / "Tray.qml",
        REPOSITORY_ROOT / "modules" / "bar" / "LauncherButton.qml",
        REPOSITORY_ROOT / "modules" / "bar" / "Workspaces.qml",
        REPOSITORY_ROOT / "modules" / "bar" / "Network.qml",
        REPOSITORY_ROOT / "modules" / "bar" / "QuickSettingsButton.qml",
        REPOSITORY_ROOT / "modules" / "appmenu" / "PillButton.qml",
        REPOSITORY_ROOT / "modules" / "secondmenu" / "QuickSlider.qml",
    ):
        assert "ShellLayout.retroRadius(" in contents(path), f"falta en {path.name}"

    # La bandeja (el fondo de las apps en segundo plano) es un píldora.
    tray = contents(REPOSITORY_ROOT / "modules" / "bar" / "Tray.qml")
    assert "radius: ShellLayout.retroRadius(Math.min(width, height) / 2)" in tray


def test_the_panel_offers_the_retro_shape_with_a_separate_border() -> None:
    panel = contents(PANEL)

    assert 'key: "retro"' in panel
    assert 'label: "Retro"' in panel
    # La mini silueta retro sigue casi cuadrada.
    assert 'shape === "retro" ? 1 : 3' in panel
    # El filo se elige con el interruptor aparte, no con la forma.
    assert "ShellLayout.setShellBorder(!ShellLayout.shellBorder)" in panel
    assert '"Filo de énfasis"' in panel


def test_the_music_widget_cover_stays_circular_in_retro() -> None:
    """La forma Retro no convierte en cuadrado el cover del widget."""
    widget = contents(REPOSITORY_ROOT / "modules" / "dock" / "MusicWidget.qml")

    assert "radius: width / 2" in widget
    assert "radius: ShellLayout.retroRadius(width / 2)" not in widget
    # El cristal de la tarjeta sí sigue la forma de la shell.
    assert "radius: ShellLayout.retroRadius(12)" in widget


def test_liquid_glass_forbids_the_accent_border() -> None:
    """En Liquid Glass el filo de énfasis no se pinta ni se puede encender:
    el cristal ya trae su bisel y el trazo encima se ve mal.
    """
    layout = contents(LAYOUT)
    panel = contents(PANEL)

    assert 'ThemeStyle.style !== "liquid-glass"' in layout
    assert "shellAccentBorder: root.shellBorder" in layout
    assert "if (wanted && !root.shellBorderAllowed)" in layout
    assert "available: ShellLayout.shellBorderAllowed" in panel
    assert "value: ShellLayout.shellAccentBorder" in panel
