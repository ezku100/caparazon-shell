"""Los botones y estados de appmenu, barra y dock salen del tema activo.

El objetivo es que cualquier paleta, estilo o perfil visual se aplique en
caliente a todos los botones de estos módulos, incluidos fondos, hover,
estados activos, bordes, textos e iconos. Por eso no puede quedar ningún
color hexadecimal fijo ni un ``Qt.rgba`` construido con constantes en su QML,
y los controles principales usan las superficies de control del perfil
(``primary``, ``focus``, ``primaryFocus``, ``chip``) con la tinta resuelta por
el tema (``Theme.surfaceItemColor``/``StyledSurface.itemColor``).
La lógica pura de recolor del dock (``modules/dock/DockRecolor.js``) queda
fuera de esta auditoría de QML: es aritmética de color sin Qt, no una
superficie ni un botón, y tiene sus propias pruebas en ``test_dock_recolor.py``.
"""

from __future__ import annotations

import re
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
MODULE_DIRS = ("appmenu", "bar", "dock")
QML_FILES = sorted(
    path
    for directory in MODULE_DIRS
    for path in (REPOSITORY_ROOT / "modules" / directory).rglob("*.qml")
)

HEX_COLOR = re.compile(r"#[0-9a-fA-F]{3,8}\b")
QT_RGBA_CONSTANT = re.compile(r"Qt\.rgba\(\s*(?:0\.|1(?:\.0*)?\s*,)")
NAMED_LITERAL_COLOR = re.compile(
    r'\b(?:color|Color|shadowColor|border\.color)\s*:\s*"(?:white|black)"'
)


def qml_text(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def strip_comments(source: str) -> str:
    """Elimina comentarios QML sin tocar el contenido de las cadenas."""
    result: list[str] = []
    index = 0
    length = len(source)
    while index < length:
        char = source[index]
        if char in ('"', "'"):
            quote = char
            result.append(char)
            index += 1
            while index < length:
                char = source[index]
                result.append(char)
                if char == "\\" and index + 1 < length:
                    index += 1
                    result.append(source[index])
                elif char == quote:
                    index += 1
                    break
                index += 1
            continue
        if source.startswith("//", index):
            newline = source.find("\n", index)
            if newline < 0:
                break
            result.append("\n")
            index = newline + 1
            continue
        if source.startswith("/*", index):
            end = source.find("*/", index + 2)
            if end < 0:
                break
            result.append("\n")
            index = end + 2
            continue
        result.append(char)
        index += 1
    return "".join(result)


def code(path: Path) -> str:
    return strip_comments(qml_text(path))


@pytest.mark.parametrize(
    "path", QML_FILES, ids=lambda path: f"{path.parent.name}/{path.name}"
)
def test_no_hardcoded_hex_colors_in_scoped_qml(path: Path) -> None:
    source = code(path)
    matches = HEX_COLOR.findall(source)

    assert matches == [], f"{path}: colores hexadecimales fijos: {matches}"


@pytest.mark.parametrize(
    "path", QML_FILES, ids=lambda path: f"{path.parent.name}/{path.name}"
)
def test_no_qt_rgba_with_constant_components(path: Path) -> None:
    source = code(path)
    matches = QT_RGBA_CONSTANT.findall(source)

    assert matches == [], f"{path}: Qt.rgba con constantes: {matches}"


@pytest.mark.parametrize(
    "path", QML_FILES, ids=lambda path: f"{path.parent.name}/{path.name}"
)
def test_no_named_white_or_black_literals(path: Path) -> None:
    source = code(path)
    matches = NAMED_LITERAL_COLOR.findall(source)

    assert matches == [], f"{path}: colores literales: {matches}"


@pytest.mark.parametrize(
    "path", QML_FILES, ids=lambda path: f"{path.parent.name}/{path.name}"
)
def test_no_qtquick_controls_in_scoped_qml(path: Path) -> None:
    assert "QtQuick.Controls" not in qml_text(path)


# Cada control declara los tokens/superficies con los que pinta sus estados.
KEY_BUTTON_TOKENS = {
    "modules/appmenu/PillButton.qml": (
        'Theme.surfaceItemColor("primary")',
        "Theme.iconTintMuted",
        "Theme.text",
        'variant: root.primary ? "primary" : "chip"',
        'variant: "focus"',
        "showBorder: false",
    ),
    "modules/appmenu/RailButton.qml": (
        "Theme.iconTintMuted",
        "Theme.iconTintHover",
        'variant: "primary"',
        'variant: "focus"',
        "radius: 11",
        "showBorder: false",
    ),
    "modules/appmenu/AppTile.qml": (
        "Theme.chipHover",
        "Theme.text",
        "Theme.textDim",
    ),
    "modules/appmenu/AppMenu.qml": (
        "Theme.shadowColor",
        'Theme.surfaceItemColor("primary")',
        "Theme.iconTint",
        "Theme.iconTintMuted",
        "StyledSurface {",
    ),
    "modules/bar/PowerButton.qml": (
        "StyledSurface {",
        'variant: powerHover.hovered ? "focus" : "chip"',
        "Theme.iconTint",
    ),
    "modules/bar/QuickSettingsButton.qml": (
        "StyledSurface {",
        'variant: gearHover.hovered ? "focus" : "chip"',
        "Theme.iconTint",
    ),
    "modules/bar/LauncherButton.qml": (
        "Theme.m3Primary",
        'hover.hovered ? Theme.chipHover : "transparent"',
    ),
    "modules/bar/PowerProfile.qml": (
        "StyledSurface {",
        'Theme.surfaceItemColor("primary")',
        "Theme.iconTint",
        '"primary"',
        '"primaryFocus"',
        '"focus"',
        '"chip"',
    ),
    "modules/bar/Workspaces.qml": (
        "StyledSurface {",
        'Theme.surfaceItemColor("primary")',
        "Theme.m3Outline",
        '"primary"',
        '"primaryFocus"',
        '"focus"',
        '"chip"',
    ),
    "modules/bar/VolumeChip.qml": (
        "StyledSurface {",
        'variant: input.containsMouse ? "focus" : "chip"',
        'color: "transparent"',
        "Theme.m3Primary",
        "Theme.hairline",
        "Theme.iconTint",
        "Theme.iconTintMuted",
    ),
    "modules/bar/Network.qml": (
        "StyledSurface {",
        'Theme.surfaceItemColor("primary")',
        "Theme.iconTintMuted",
        '"primary"',
        '"primaryFocus"',
        '"focus"',
        '"chip"',
    ),
    "modules/bar/BluetoothIndicator.qml": (
        "StyledSurface {",
        'Theme.surfaceItemColor("primary")',
        "Theme.iconTintMuted",
        '"primary"',
        '"primaryFocus"',
        '"focus"',
        '"chip"',
    ),
    "modules/bar/BatteryIndicator.qml": (
        "StyledSurface {",
        'variant: hover.hovered ? "focus" : "chip"',
        "Theme.m3Primary",
        "Theme.m3Error",
        "Theme.iconTint",
    ),
    "modules/bar/UpdateChip.qml": (
        "StyledSurface {",
        'Theme.surfaceItemColor("primary")',
        '"primary"',
        '"primaryFocus"',
        "Theme.m3Error",
    ),
    "modules/bar/Clock.qml": (
        "StyledSurface {",
        'Theme.surfaceItemColor("primary")',
        '"primary"',
        '"primaryFocus"',
        '"focus"',
        '"chip"',
    ),
    "modules/bar/PowerMenu.qml": (
        "Theme.m3Primary",
        "Theme.iconTintMuted",
    ),
    "modules/bar/TrayMenu.qml": (
        "StyledSurface {",
        'variant: "focus"',
        "hoverPill.itemColor",
        "Theme.m3OnSurface",
        "Theme.m3OnSurfaceVariant",
    ),
    "modules/bar/Bar.qml": (
        "Theme.m3Primary",
        "Theme.m3OnPrimary",
        "Theme.chipHover",
        "Theme.m3OnSurface",
        "Theme.m3Outline",
    ),
    "modules/dock/DockApp.qml": (
        "Theme.m3Primary",
        "Theme.m3OnPrimary",
        "Theme.iconTint",
        "Theme.iconTintMuted",
        "Theme.iconTintHover",
    ),
    "modules/dock/DockMenu.qml": (
        "StyledSurface {",
        'variant: "focus"',
        "hoverPill.itemColor",
        "Theme.m3OnSurface",
    ),
    "modules/dock/MusicButton.qml": (
        "StyledSurface {",
        'variant: "focus"',
        "Theme.iconTintHover",
        "Theme.iconTintMuted",
    ),
    "modules/dock/MusicWidget.qml": (
        "StyledSurface {",
        'variant: "chip"',
        "Theme.m3Primary",
        "Theme.hairline",
    ),
}


@pytest.mark.parametrize(
    ("relative_path", "tokens"),
    KEY_BUTTON_TOKENS.items(),
    ids=[Path(path).name for path in KEY_BUTTON_TOKENS],
)
def test_key_buttons_use_theme_tokens(relative_path: str, tokens: tuple[str, ...]) -> None:
    contents = qml_text(REPOSITORY_ROOT / relative_path)

    for token in tokens:
        assert token in contents, f"{relative_path}: falta {token}"


# Controles que deben usar las superficies de control del perfil para sus
# fondos activos/hover. Se excluyen a propósito los elementos diminutos no
# interactivos (indicador de ventana activa, etc.) y el botón «Listo» de la
# barra, que conserva su contrato de tokens en Bar.qml.
STYLED_CONTROL_VARIANTS = {
    "modules/appmenu/PillButton.qml": ("primary", "focus", "chip"),
    "modules/appmenu/RailButton.qml": ("primary", "focus"),
    "modules/appmenu/AppMenu.qml": ("primary", "primaryFocus", "focus", "chip"),
    "modules/bar/PowerButton.qml": ("focus", "chip"),
    "modules/bar/QuickSettingsButton.qml": ("focus", "chip"),
    "modules/bar/ActiveWindow.qml": ("chip",),
    "modules/bar/Network.qml": ("primary", "primaryFocus", "focus", "chip"),
    "modules/bar/NotificationChip.qml": ("chip",),
    "modules/bar/MediaChip.qml": ("chip",),
    "modules/bar/BluetoothIndicator.qml": (
        "primary", "primaryFocus", "focus", "chip"
    ),
    "modules/bar/BatteryIndicator.qml": ("focus", "chip"),
    "modules/bar/UpdateChip.qml": ("primary", "primaryFocus"),
    "modules/bar/PowerProfile.qml": ("primary", "primaryFocus", "focus", "chip"),
    "modules/bar/Workspaces.qml": ("primary", "primaryFocus", "focus", "chip"),
    "modules/bar/VolumeChip.qml": ("focus", "chip"),
    "modules/bar/Clock.qml": ("primary", "primaryFocus", "focus", "chip"),
    "modules/bar/TrayMenu.qml": ("focus",),
    "modules/dock/DockMenu.qml": ("focus",),
    "modules/dock/MusicButton.qml": ("focus",),
    "modules/dock/MusicWidget.qml": ("chip",),
}


@pytest.mark.parametrize(
    ("relative_path", "variants"),
    STYLED_CONTROL_VARIANTS.items(),
    ids=[Path(path).name for path in STYLED_CONTROL_VARIANTS],
)
def test_key_buttons_use_styled_control_surfaces(
    relative_path: str, variants: tuple[str, ...]
) -> None:
    contents = qml_text(REPOSITORY_ROOT / relative_path)

    assert "StyledSurface {" in contents, relative_path
    assert "showBorder: false" in contents, relative_path
    for variant in variants:
        assert f'"{variant}"' in contents, f"{relative_path}: falta variante {variant}"


PRIMARY_SURFACE_CONTROLS = (
    "modules/appmenu/PillButton.qml",
    "modules/appmenu/AppMenu.qml",
    "modules/bar/Network.qml",
    "modules/bar/BluetoothIndicator.qml",
    "modules/bar/UpdateChip.qml",
    "modules/bar/PowerProfile.qml",
    "modules/bar/Workspaces.qml",
    "modules/bar/Clock.qml",
)


@pytest.mark.parametrize("relative_path", PRIMARY_SURFACE_CONTROLS)
def test_primary_controls_use_the_profile_item_color(relative_path: str) -> None:
    contents = qml_text(REPOSITORY_ROOT / relative_path)

    assert 'Theme.surfaceItemColor("primary")' in contents, relative_path


def test_power_menu_has_no_hardcoded_scrim_or_farewell_white() -> None:
    contents = qml_text(REPOSITORY_ROOT / "modules" / "bar" / "PowerMenu.qml")

    for bad in ("#000000", "#FFFFFF", "#CCFFFFFF"):
        assert bad not in contents
    assert "Theme.m3Primary" in contents
    assert "Theme.iconTintMuted" in contents
    # El velo y la despedida se resuelven con tokens del tema (claro/oscuro).
    assert "readonly property color scrimColor: Theme.lightSurface" in contents
    assert "readonly property color farewellInk: Theme.lightSurface" in contents
    assert "color: root.scrimColor" in contents
    assert "Qt.alpha(root.farewellInk" in contents


def test_workspaces_and_power_profile_use_control_surfaces_without_derivation() -> None:
    workspaces = qml_text(REPOSITORY_ROOT / "modules" / "bar" / "Workspaces.qml")
    profile = qml_text(REPOSITORY_ROOT / "modules" / "bar" / "PowerProfile.qml")

    assert "Qt.darker" not in workspaces
    assert "Qt.lighter" not in workspaces
    assert "Qt.alpha(Theme.glowColor" in workspaces
    assert "Theme.m3Outline" in workspaces
    assert "StyledSurface {" in workspaces

    assert "Qt.rgba" not in profile
    assert "Qt.lighter" not in profile
    assert "Qt.darker" not in profile
    assert "StyledSurface {" in profile
    assert 'Theme.surfaceItemColor("primary")' in profile
    assert "Theme.iconTint" in profile


def test_launcher_and_edit_done_keep_their_token_control_contracts() -> None:
    launcher = qml_text(REPOSITORY_ROOT / "modules" / "bar" / "LauncherButton.qml")
    bar = qml_text(REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml")

    # Excepción documentada: son controles diminutos con contrato exacto de
    # tokens en sus tests de barra; no se convierten a StyledSurface.
    assert "Theme.m3Primary" in launcher
    assert 'hover.hovered ? Theme.chipHover : "transparent"' in launcher

    start = bar.index("component EditDoneButton: Rectangle {")
    end = bar.index("// Silueta de la barra:", start)
    done = bar[start:end]
    for token in (
        "Theme.m3Primary",
        "Theme.m3OnPrimary",
        "Theme.chipHover",
        "Theme.m3OnSurface",
        "Theme.m3Outline",
    ):
        assert token in done


def test_volume_overdrive_color_is_derived_from_the_theme() -> None:
    contents = qml_text(REPOSITORY_ROOT / "modules" / "bar" / "VolumeChip.qml")
    match = re.search(r"readonly property color overdriveColor:\s*(.+)", contents)

    assert match is not None
    assert "Theme." in match.group(1)


def test_dock_counter_badge_uses_on_primary_text() -> None:
    contents = qml_text(REPOSITORY_ROOT / "modules" / "dock" / "DockApp.qml")
    start = contents.index("visible: root.instanceCount > 1")
    badge = contents[start : contents.index("MouseArea {", start)]

    assert "color: Theme.m3Primary" in badge
    assert "color: Theme.m3OnPrimary" in badge


@pytest.mark.parametrize(
    "path", QML_FILES, ids=lambda path: f"{path.parent.name}/{path.name}"
)
def test_icon_tints_do_not_use_neutral_text_tokens(path: Path) -> None:
    source = code(path)
    for match in re.finditer(r"(?:colorizationColor|iconColor)\s*:", source):
        line_end = source.find("\n", match.start())
        window = source[match.start() : line_end + 120]
        assert "Theme.textDim" not in window, path
        assert "Theme.m3OnSurfaceVariant" not in window, path
        # Theme.text a secas no es tint de icono; Theme.text* tampoco.
        assert not re.search(r"Theme\.text\b", window), path
