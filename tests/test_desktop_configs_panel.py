from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "DesktopConfigsPanel.qml"
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu"


def test_the_panel_follows_the_category_pattern() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "Flickable {" in contents
    assert "clip: true" in contents
    assert "contentWidth: width" in contents
    assert "contentHeight: body.implicitHeight" in contents
    assert "boundsBehavior: Flickable.StopAtBounds" in contents
    assert "interactive: contentHeight > height" in contents
    assert "id: body" in contents


def test_the_panel_has_no_header_or_footer() -> None:
    """Sin cabecera de categoría: el tablero empieza arriba y aprovecha el alto."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "id: header" not in contents
    assert "id: footer" not in contents
    assert 'text: "Niri configs"' not in contents
    assert "niri" not in contents.lower()


def test_the_panel_has_no_theme_sections() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "readonly property var sections: [" not in contents
    assert '{ key: "iconos", label: "Iconos" }' not in contents
    assert '{ key: "cursor", label: "Cursor" }' not in contents
    assert "SegmentedChoice" not in contents
    assert "IconThemePanel" not in contents
    assert "CursorThemePanel" not in contents
    assert "AppThemePanel" not in contents


def test_the_wrapper_does_not_talk_to_the_system() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "Process" not in contents
    assert "caparazon-wm" not in contents
    assert "FileView" not in contents
    assert ".config/niri" not in contents
    assert "QtQuick.Controls" not in contents
    assert "FloatingWindow" not in contents


def test_the_panel_groups_kde_desktop_cards() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "MonitorsPanel {" in contents
    assert "KeyboardLayoutPanel {" in contents
    assert "WindowBehaviorPanel {" in contents
    assert "WindowStylePanel" not in contents
    assert "NiriConfigsPanel" not in contents
    assert "id: lowerRow" in contents
    assert contents.index("MonitorsPanel {") < contents.index("KeyboardLayoutPanel {")
    assert contents.index("KeyboardLayoutPanel {") < contents.index("WindowBehaviorPanel {")
    assert "root.columnGap" in contents
    assert "root.keyboardWidth" in contents
    assert "root.behaviorWidth" in contents


def test_the_board_gives_keyboard_more_width_than_behavior() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "readonly property real columnGap: 10" in contents
    assert "readonly property real keyboardWidth: Math.max(260," in contents
    assert "Math.round((width - columnGap) * 0.58)" in contents
    assert "readonly property real behaviorWidth: Math.max(180," in contents
    assert "width - columnGap - keyboardWidth" in contents
    assert "width: root.keyboardWidth" in contents
    assert "width: root.behaviorWidth" in contents


def test_the_board_derives_heights_from_content() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "height: Math.max(keyboardCard.height, behaviorCard.height)" in contents
    assert "boardHeight" not in contents
    assert "topRowHeight" not in contents
    assert "bottomRowHeight" not in contents
    assert "headerHeight" not in contents
    assert "footerHeight" not in contents
    assert "pageGap" not in contents


def test_the_panel_leaves_no_separator_line_or_nested_scroll() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "Theme.m3OutlineVariant" not in contents
    assert contents.count("Flickable {") == 1
    assert "GridView" not in contents


def test_the_panels_use_cards_and_theme_tokens() -> None:
    for name in (
        "MonitorsPanel.qml",
        "KeyboardLayoutPanel.qml",
        "WindowBehaviorPanel.qml",
    ):
        contents = (SECOND_MENU / name).read_text(encoding="utf-8")
        assert "ConfigCard {" in contents
        assert "QtQuick.Controls" not in contents
        assert "FloatingWindow" not in contents
        assert "niri" not in contents.lower()
        for hard_coded in ("#9333ea", "#a855f7", "#121214", "#1b1b1f"):
            assert hard_coded not in contents


def test_window_style_panel_stays_available_for_niri() -> None:
    """El panel de ventanas de niri sigue existiendo, fuera del tablero KDE."""
    contents = PANEL.read_text(encoding="utf-8")
    assert "WindowStylePanel" not in contents
    assert (SECOND_MENU / "WindowStylePanel.qml").is_file()
    assert (SECOND_MENU / "NiriConfigsPanel.qml").is_file()
