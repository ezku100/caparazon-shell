from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "NiriConfigsPanel.qml"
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


def test_the_panel_leaves_the_whole_height_for_the_board() -> None:
    """Sin cabecera de categoría: el tablero empieza arriba y aprovecha el alto."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "id: header" not in contents
    assert 'text: "Niri configs"' not in contents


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


def test_the_panel_is_a_two_by_two_board_of_cards() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "MonitorsPanel {" in contents
    assert "KeyboardLayoutPanel {" in contents
    assert "WindowStylePanel {" in contents
    assert "WindowBehaviorPanel {" in contents
    assert "id: leftColumn" in contents
    assert "id: rightColumn" in contents
    assert "columns: 2" not in contents
    left = contents[contents.index("id: leftColumn"):contents.index("id: rightColumn")]
    right = contents[contents.index("id: rightColumn"):]
    assert left.index("MonitorsPanel {") < left.index("WindowStylePanel {")
    assert right.index("KeyboardLayoutPanel {") < right.index("WindowBehaviorPanel {")
    assert contents.index("MonitorsPanel {") < contents.index("KeyboardLayoutPanel {")
    assert "root.leftColumnWidth" in contents
    assert "root.rightColumnWidth" in contents
    assert "root.columnGap" in contents
    assert "root.cardWidth" not in contents


def test_the_panel_has_no_footer_text_eating_board_space() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "id: footer" not in contents
    assert "modifican el config" not in contents
    assert "se ven al instante" not in contents
    assert "verticalAlignment: Text.AlignVCenter" not in contents


def test_the_panel_leaves_no_separator_line_or_nested_scroll() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "Theme.m3OutlineVariant" not in contents
    assert contents.count("Flickable {") == 1
    assert "GridView" not in contents


def test_the_panels_use_cards_and_theme_tokens() -> None:
    for name in (
        "MonitorsPanel.qml",
        "KeyboardLayoutPanel.qml",
        "WindowStylePanel.qml",
        "WindowBehaviorPanel.qml",
    ):
        contents = (SECOND_MENU / name).read_text(encoding="utf-8")
        assert "ConfigCard {" in contents
        assert "QtQuick.Controls" not in contents
        assert "FloatingWindow" not in contents
        for hard_coded in ("#9333ea", "#a855f7", "#121214", "#1b1b1f"):
            assert hard_coded not in contents


def test_the_board_gives_the_previews_column_more_width() -> None:
    """Como en la referencia, la columna izquierda (Monitores y Ventanas)
    ocupa unas dos terceras partes y la derecha el resto."""
    contents = PANEL.read_text(encoding="utf-8")
    assert "readonly property real columnGap: 10" in contents
    assert "readonly property real leftColumnWidth: Math.max(260," in contents
    assert "Math.round((width - columnGap) * 0.66)" in contents
    assert "readonly property real rightColumnWidth: Math.max(180," in contents
    assert "width - columnGap - leftColumnWidth" in contents
    assert "width: root.leftColumnWidth" in contents
    assert "width: root.rightColumnWidth" in contents


def test_the_board_derives_its_card_heights_from_the_available_height() -> None:
    """Las tarjetas ocupan el alto visible del submenú, como en las demás
    categorías, en lugar de encoger o desbordar la columna."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "readonly property real rowGap: 8" in contents
    assert "readonly property real boardHeight: Math.max(455, root.height)" in contents
    assert "headerHeight" not in contents
    assert "footerHeight" not in contents
    assert "pageGap" not in contents
    assert "readonly property real topRowHeight: Math.round(" in contents
    assert "readonly property real bottomRowHeight:" in contents
    assert contents.count("height: root.topRowHeight") == 2
    assert contents.count("height: root.bottomRowHeight") == 2
    assert "height: root.boardHeight" in contents
