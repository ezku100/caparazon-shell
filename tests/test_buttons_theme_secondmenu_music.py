"""Contrato de theming de botones, controles y visuales del submenú y Música.

Todo el chrome (fondos, hover, activo, bordes, textos e iconos) de
``modules/secondmenu``, ``modules/music``, ``modules/notifications``,
``modules/wallpaper`` y ``shell.qml`` debe salir de tokens ``Theme.*`` y de
las superficies de perfil de ``StyledSurface`` para reaccionar en caliente al
cambio de paleta o perfil. Los únicos colores hexadecimales admitidos son los
datos de identidad de Google que el diálogo de calendarios envía a
``gcal.py`` como color del calendario.
"""

from __future__ import annotations

import re
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu"
MUSIC = REPOSITORY_ROOT / "modules" / "music"
NOTIFICATIONS = REPOSITORY_ROOT / "modules" / "notifications"
WALLPAPER = REPOSITORY_ROOT / "modules" / "wallpaper"
SHELL = REPOSITORY_ROOT / "shell.qml"

# Paneles en edición por otro agente: fuera de este ámbito.
EXCLUDED_QML = {"AppearancePanel.qml"}

GOOGLE_CALENDAR_COLORS = {
    "#4285F4", "#EA4335", "#FBBC05", "#34A853",
    "#A142F4", "#24C1E0", "#FF6D01", "#E91E63",
}

HEX_COLOR = re.compile(r"#[0-9a-fA-F]{3,8}\b")
NAMED_UI_COLOR = re.compile(
    r'(?<![A-Za-z])(?:color|shadowColor)\s*:\s*"'
    r'(?:white|black|red|green|blue|gray|grey|yellow|orange|purple|pink|'
    r'brown|cyan|magenta|lime|navy|teal|silver|maroon|olive|aqua|fuchsia)"',
    re.IGNORECASE,
)
QT_RGBA_CONSTANT = re.compile(r"Qt\.rgba\(\s*[\d.]")
CSS_COLOR_STRING = re.compile(r'["\']rgba?\([^"\']*["\']')
ICON_TINT_EXPR = re.compile(
    r"colorizationColor:\s*(.+?)(?=\n\s*(?:[A-Za-z_][A-Za-z0-9_.]*\s*:|}))",
    re.DOTALL,
)
ALLOWED_ICON_TOKENS = re.compile(
    r"Theme\.(?:iconTint|iconTintMuted|iconTintHover|m3Primary|m3OnPrimary|"
    r"m3Error|surfaceItemColor)\b"
)
FORBIDDEN_ICON_TOKENS = re.compile(
    r"\bTheme\.(?:text|textDim|m3OnSurfaceVariant)\b"
)


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def scope_qml() -> list[Path]:
    files = [SHELL]
    for folder in (SECOND_MENU, MUSIC, NOTIFICATIONS, WALLPAPER):
        files.extend(sorted(folder.rglob("*.qml")))
    return [path for path in files if path.name not in EXCLUDED_QML]


def calendar_palette(dialog: str) -> set[str]:
    match = re.search(r"readonly property var palette:\s*\[(.*?)\]", dialog, re.S)
    assert match is not None, "CalendarLinkDialog debe declarar su paleta de datos"
    return set(HEX_COLOR.findall(match.group(1)))


def test_no_hardcoded_colors_in_the_themed_scope() -> None:
    dialog = (SECOND_MENU / "CalendarLinkDialog.qml").read_text(encoding="utf-8")
    dialog_without_palette = re.sub(
        r"readonly property var palette:.*?\]", "", dialog, flags=re.S)

    for path in scope_qml():
        text = contents(path)
        if path.name == "CalendarLinkDialog.qml":
            text = dialog_without_palette

        assert not HEX_COLOR.search(text), f"{path.name}: hex fijo fuera del tema"
        assert not NAMED_UI_COLOR.search(text), (
            f"{path.name}: color con nombre fijo en la UI"
        )
        assert not QT_RGBA_CONSTANT.search(text), (
            f"{path.name}: Qt.rgba con componentes constantes"
        )
        assert not CSS_COLOR_STRING.search(text), (
            f"{path.name}: cadena CSS rgba() en un color"
        )


def test_calendar_link_dialog_keeps_google_swatches_only_as_data() -> None:
    dialog = (SECOND_MENU / "CalendarLinkDialog.qml").read_text(encoding="utf-8")

    assert calendar_palette(dialog) == GOOGLE_CALENDAR_COLORS
    # El modal, el velo y los botones salen del tema y del perfil activo.
    assert "property string pendingColor: root.palette[0]" in dialog
    assert "Qt.alpha(Theme.shadowColor, 0.66)" in dialog
    assert "StyledSurface {" in dialog
    assert 'variant: "popup"' in dialog
    assert "showBorder: true" in dialog
    assert 'variant: saveHover.hovered ? "primaryFocus" : "primary"' in dialog
    assert 'Theme.surfaceItemColor("primary")' in dialog
    assert "Theme.m3Error" in dialog
    assert "#66000000" not in dialog


def test_calendar_panel_uses_theme_for_badge_and_weather_icon() -> None:
    panel = (SECOND_MENU / "CalendarPanel.qml").read_text(encoding="utf-8")

    assert "#4285F4" not in panel
    assert "StyledSurface {" in panel
    assert 'variant: calendar.linked ? "primary" : "chip"' in panel
    assert 'variant: "primary"' in panel
    # El clima es un icono: se tiñe con tokens de icono, no con Theme.text.
    assert 'Theme.surfaceItemColor("primary")' in panel
    assert "Theme.iconTint" in panel
    assert "Theme.iconTintMuted" in panel
    assert "Theme.m3OnPrimary" in panel
    assert "border.color: Theme.m3Primary" in panel


def test_cassette_cover_uses_theme_tokens() -> None:
    cover = (MUSIC / "CassetteCover.qml").read_text(encoding="utf-8")

    assert 'import "../../theme"' in cover
    assert "property color fallbackColor: Theme.m3Primary" in cover
    assert "readonly property color tapeColor: Theme.m3SurfaceContainerLowest" in cover
    assert "readonly property color edgeColor: Qt.alpha(Theme.m3OnSurface, 0.18)" in cover
    assert "border.color: root.edgeColor" in cover
    assert "onFallbackColorChanged" in cover
    for old in ("#c4167a", "#17110e", "Qt.rgba(1, 1, 1"):
        assert old not in cover


def test_vinyl_disc_uses_theme_tokens_and_repaints_on_theme_change() -> None:
    disc = (MUSIC / "VinylDisc.qml").read_text(encoding="utf-8")

    assert 'import "../../theme"' in disc
    assert "Theme.m3SurfaceContainerLowest" in disc
    assert "Theme.m3OutlineVariant" in disc
    assert "Theme.m3OnSurface" in disc
    assert "Theme.m3Primary" in disc
    assert "function onDiscColorChanged() { vinylBody.requestPaint() }" in disc
    assert "function onRimColorChanged() { vinylBody.requestPaint() }" in disc
    assert "function onSheenColorChanged() { vinylBody.requestPaint() }" in disc
    assert "ctx.fillStyle = disc.discColor" in disc
    assert "ctx.strokeStyle = disc.rimColor" in disc
    for old in ("#141414", "#2e2e2e", "rgba(255"):
        assert old not in disc


def test_other_music_visualizers_use_theme_tokens() -> None:
    spectrum = (MUSIC / "Spectrum.qml").read_text(encoding="utf-8")
    marea = (MUSIC / "MareaVisualizer.qml").read_text(encoding="utf-8")
    album = (MUSIC / "AlbumCover.qml").read_text(encoding="utf-8")

    assert "Theme.m3Primary" in spectrum
    assert "Theme.m3Tertiary" in spectrum
    assert "Theme.m3Surface" in spectrum
    assert "Theme.m3Primary" in marea
    assert "Theme.m3Surface" in marea
    assert "Theme.m3SurfaceContainerLow" in album
    assert "Theme.m3OutlineVariant" in album
    assert "Theme.m3Primary" not in album  # la carátula no tiñe el arte


def test_config_icon_default_and_shadow_use_theme() -> None:
    icon = (SECOND_MENU / "ConfigIcon.qml").read_text(encoding="utf-8")
    menu = (SECOND_MENU / "SecondMenu.qml").read_text(encoding="utf-8")

    assert 'import "../../theme"' in icon
    assert "property color color: Theme.iconTint" in icon
    assert "#ffffff" not in icon
    assert "shadowColor: Theme.shadowColor" in menu
    assert 'shadowColor: "black"' not in menu


def test_quick_tile_subtitle_icon_uses_icon_tokens() -> None:
    tile = (SECOND_MENU / "QuickTile.qml").read_text(encoding="utf-8")

    assert "property color subtitleIconColor:" in tile
    assert "Theme.iconTintMuted" in tile
    assert "colorizationColor: root.subtitleIconColor" in tile
    assert "Behavior on subtitleIconColor" in tile


# Cada control principal usa StyledSurface con variantes del perfil y la
# tinta resuelta para la superficie de acento.
SURFACE_CONTROLS = {
    "CompactToggle.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: "chip"',
        'variant: root.value ? "primary" : "internalbg"',
        'Theme.surfaceItemColor("primary")',
        "radius: 12",
        "showBorder: false",
        "implicitHeight: 28",
        "MouseArea {",
    ),
    "SettingSwitch.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: "internalbg"',
        'variant: root.value ? "primary" : "chip"',
        'Theme.surfaceItemColor("primary")',
        "showBorder: false",
        "right: track.left",
        "MouseArea {",
    ),
    "SegmentedChoice.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: segment.current ? "primary" : "internalbg"',
        'Theme.surfaceItemColor("primary")',
        "radius: control.compact ? 9 : 12",
        "showBorder: false",
        "optionDisabled",
    ),
    "QuickTile.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: root.accented',
        '? "primary"',
        'hover.hovered ? "focus" : "chip"',
        'Theme.surfaceItemColor("primary")',
        "radius: Theme.radius",
        "HoverHandler {",
        "onPressAndHold:",
    ),
    "QuickMiniTile.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: root.accented',
        '? "primary"',
        'hover.hovered ? "focus" : "chip"',
        'Theme.surfaceItemColor("primary")',
        "radius: Theme.radius",
        "implicitWidth: 128",
        "implicitHeight: 56",
    ),
    "PositionPicker.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: positionButton.current ? "primary" : "chip"',
        'Theme.surfaceItemColor("primary")',
        "showBorder: false",
        "optionDisabled",
    ),
    "ToggleRow.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: "internalbg"',
        'variant: root.value ? "primary" : "chip"',
        'Theme.surfaceItemColor("primary")',
        "showBorder: false",
    ),
    "DropdownChoice.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: root.open ? "focus" : "internalbg"',
        "showBorder: true",
        'variant: "popup"',
        "showBorder: true",
        'variant: optionRow.current ? "primary" : "focus"',
        'Theme.surfaceItemColor("primary")',
        "onClicked: root.toggleOpen()",
    ),
    "QuickSlider.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: "chip"',
        "showBorder: false",
        "Qt.darker(Theme.m3Primary, 1.6)",
        "Theme.iconTint",
        "preventStealing: true",
    ),
    "SettingSlider.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: "internalbg"',
        'variant: "primary"',
        "Theme.m3OutlineVariant",
        "preventStealing: true",
    ),
    "StepperInput.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: "internalbg"',
        'variant: "chip"',
        "TextInput {",
        "onEditingFinished: root.commitText()",
    ),
    "ShellConfigPanel.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: openBarDockHover.hovered',
        '"primaryFocus" : "primary"',
        'variant: warningChip.current',
        'variant: criticalChip.current',
        'variant: scaleChip.current',
        'variant: musicOption.current',
        'variant: UpdateStatus.pending',
        'Theme.surfaceItemColor("primary")',
        "root.scaleValue === scaleChip.modelData.key",
    ),
    "BarDockPanel.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: closePanelHover.hovered ? "focus" : "chip"',
        'variant: resetBarHover.hovered ? "focus" : "chip"',
        'variant: pinUpHover.hovered && pinnedRow.index > 0',
        'variant: pinDownHover.hovered',
        'variant: pinRemoveHover.hovered',
        'variant: "internalbg"',
        'Theme.surfaceItemColor("primary")',
        "SettingSlider {",
        "SettingSwitch {",
    ),
    "BarModuleList.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: "internalbg"',
        'variant: upHover.hovered && row.canMoveUp',
        'variant: downHover.hovered && row.canMoveDown',
        'variant: actionHover.hovered',
        'Theme.surfaceItemColor("primary")',
    ),
    "QuickSettingsPanel.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: btn.filled',
        'variant: "popup"',
        'variant: "card"',
        'Theme.surfaceItemColor("primary")',
        'Qt.alpha(Theme.chipHover, 0.94)',
        'Qt.alpha(Theme.chip, 0.86)',
    ),
    "WifiNetworkMenu.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: rowHover.hovered ? "focus" : "chip"',
        'variant: entry.confirmForget',
        'variant: "internalbg"',
        'variant: passwordInput.activeFocus ? "focus" : "chip"',
        'variant: cancelHover.hovered ? "focus" : "chip"',
        'variant: root.passwordText.length > 0',
        'Theme.surfaceItemColor("primary")',
    ),
    "BluetoothDeviceMenu.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: scanHover.hovered ? "focus" : "chip"',
        'variant: rowHover.hovered ? "focus" : "chip"',
        'variant: row.confirmForget',
        'Theme.surfaceItemColor("primary")',
        "height: 50",
        "radius: Theme.radius",
    ),
    "AudioDeviceMenu.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: hover.hovered ? "focus" : "chip"',
        'variant: muteHover.hovered ? "focus" : "chip"',
    ),
    "CalendarPanel.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: "card"',
        'variant: calendar.linked ? "primary" : "chip"',
        'variant: todayHover.hovered ? "focus" : "chip"',
        'variant: "primary"',
        'variant: viewButton.active',
        'Theme.surfaceItemColor("primary")',
        "border.color: Theme.m3Primary",
    ),
    "CalendarLinkDialog.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: "popup"',
        'variant: closeHover.hovered ? "focus" : "chip"',
        'variant: pasteHover.hovered ? "focus" : "chip"',
        'variant: saveHover.hovered ? "primaryFocus" : "primary"',
        'variant: settingsHover.hovered ? "focus" : "chip"',
        'Theme.surfaceItemColor("primary")',
    ),
    "NotificationHistory.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: "card"',
        'variant: root.volumeOpen ? "primary" : "focus"',
        'variant: root.doNotDisturb',
        'variant: clearHover.hovered ? "focus" : "chip"',
        'variant: liveActionHover.hovered ? "focus" : "chip"',
        'variant: expandHover.hovered ? "focus" : "chip"',
        'variant: entryHover.hovered',
        'Theme.surfaceItemColor("primary")',
    ),
    "SystemMonitorPanel.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: tab.selected',
        'variant: root.barMenuOpen',
        'variant: "popup"',
        'variant: meterToggleHover.hovered ? "focus" : "chip"',
        'Theme.surfaceItemColor("primary")',
        "color: Theme.chip",
    ),
    "MusicPanel.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: btn.filled',
        '"primaryFocus" : "primary"',
        'variant: compactHover.hovered ? "focus" : "chip"',
        'Theme.surfaceItemColor("primary")',
        "MediaButton {",
    ),
    "MonitorsPanel.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: thumbnail.selected ? "primary" : "chip"',
        'variant: applyButton.canApply ? "primary" : "chip"',
        'variant: selected ? "primary" : "chip"',
        'Theme.surfaceItemColor("primary")',
        "Qt.darker(Theme.chip, 1.45)",
    ),
    "KeyboardLayoutPanel.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: selected ? "primary" : "chip"',
        'variant: applyButton.canApply ? "primary" : "chip"',
        'Theme.surfaceItemColor("primary")',
    ),
    "WallpaperPanel.qml": (
        'import "../../components"',
        "StyledSurface {",
        'variant: kdeMouse.containsMouse ? "focus" : "chip"',
        'variant: refreshMouse.containsMouse ? "focus" : "chip"',
        'variant: extractButton.available ? "primary" : "chip"',
        'variant: filterChip.active ? "primary" : "chip"',
        'Theme.surfaceItemColor("primary")',
        "Theme.chip",
    ),
}


def panel_path(filename: str) -> Path:
    for folder in (SECOND_MENU, WALLPAPER):
        candidate = folder / filename
        if candidate.is_file():
            return candidate
    raise AssertionError(f"no se encontró {filename} en el ámbito del test")


@pytest.mark.parametrize("filename", sorted(SURFACE_CONTROLS))
def test_controls_use_profile_surfaces(filename: str) -> None:
    text = contents(panel_path(filename))

    assert "import QtQuick.Controls" not in text
    for snippet in SURFACE_CONTROLS[filename]:
        assert snippet in text, f"{filename}: falta {snippet!r}"
    assert "StyledSurface {" in text
    assert "variant:" in text


PRIMARY_SURFACE_PATTERNS = {
    "CompactToggle.qml": r'root\.value\s*\?\s*"primary"',
    "SettingSwitch.qml": r'root\.value\s*\?\s*"primary"',
    "SegmentedChoice.qml": r'segment\.current\s*\?\s*"primary"',
    "QuickTile.qml": r'root\.accented\s*\n\s*\?\s*"primary"',
    "QuickMiniTile.qml": r'root\.accented\s*\n\s*\?\s*"primary"',
    "ToggleRow.qml": r'root\.value\s*\?\s*"primary"',
    "PositionPicker.qml": r'positionButton\.current\s*\?\s*"primary"',
    "KeyboardLayoutPanel.qml": r'selected\s*\?\s*"primary"',
    "WallpaperPanel.qml": r'filterChip\.active\s*\?\s*"primary"',
    "MonitorsPanel.qml": r'applyButton\.canApply\s*\?\s*"primary"',
    "NotificationHistory.qml": r'root\.doNotDisturb\s*\n\s*\?\s*"primary"',
    "DropdownChoice.qml": r'optionRow\.current\s*\?\s*"primary"',
    "CalendarPanel.qml": r'viewButton\.active\s*\n\s*\?\s*"primary"',
    "SystemMonitorPanel.qml": r'tab\.selected\s*\n\s*\?\s*"primary"',
    "MusicPanel.qml": r'"primaryFocus" : "primary"',
    "CalendarLinkDialog.qml": r'"primaryFocus" : "primary"',
}


@pytest.mark.parametrize("filename", sorted(PRIMARY_SURFACE_PATTERNS))
def test_primary_actions_use_primary_profile_surface(filename: str) -> None:
    text = contents(panel_path(filename))

    pattern = PRIMARY_SURFACE_PATTERNS[filename]
    assert re.search(pattern, text), (
        f"{filename}: el estado activo debe usar StyledSurface primary"
    )
    assert 'Theme.surfaceItemColor("primary")' in text


def test_icon_tint_expressions_avoid_text_tokens() -> None:
    for path in scope_qml():
        text = contents(path)
        for match in ICON_TINT_EXPR.finditer(text):
            expression = match.group(1)
            assert not FORBIDDEN_ICON_TOKENS.search(expression), (
                f"{path.name}: icono teñido con token de texto: {expression!r}"
            )
            assert (
                ALLOWED_ICON_TOKENS.search(expression)
                or re.search(
                    r"\broot\.(?:iconColor|subtitleIconColor|chevronColor)\b",
                    expression,
                )
            ), f"{path.name}: tinte de icono sin token de icono: {expression!r}"


def test_derived_icon_colors_use_icon_tokens() -> None:
    for filename in ("QuickTile.qml", "QuickMiniTile.qml"):
        text = contents(SECOND_MENU / filename)
        assert "property color iconColor: root.accented" in text, filename
        assert 'Theme.surfaceItemColor("primary")' in text, filename
        assert "Theme.iconTint" in text, filename

    tile = contents(SECOND_MENU / "QuickTile.qml")
    assert "property color subtitleIconColor:" in tile
    assert "Theme.iconTintMuted" in tile


def test_config_and_line_icons_avoid_text_tokens() -> None:
    for path in scope_qml():
        text = contents(path)
        for match in re.finditer(r"(?:ConfigIcon|LineIcon)\s*\{([^{}]*)\}", text):
            block = match.group(1)
            assert not re.search(
                r"\bcolor:\s*Theme\.(?:text|textDim|m3OnSurfaceVariant)\b",
                block,
            ), f"{path.name}: ConfigIcon/LineIcon teñido con token de texto"


def test_qt_lighter_and_darker_only_touch_theme_tokens() -> None:
    for path in scope_qml():
        text = contents(path)
        for match in re.finditer(r"Qt\.(?:lighter|darker)\(([^)]*)", text):
            argument = match.group(1).strip()
            assert argument.startswith("Theme."), (
                f"{path.name}: Qt.lighter/darker sobre un color fijo: {argument}"
            )


def test_scope_stays_free_of_qtquick_controls() -> None:
    for path in scope_qml():
        assert "import QtQuick.Controls" not in contents(path), path.name
