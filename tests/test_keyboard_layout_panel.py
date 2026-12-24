import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "KeyboardLayoutPanel.qml"


def test_keyboard_panel_reads_and_applies_through_the_cli() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert '"caparazon-wm"' in contents
    assert '"keyboard-layout"' in contents
    assert '"--set"' in contents
    assert "root.pendingLayout" in contents
    assert "root.pendingVariant" in contents


def test_keyboard_panel_does_not_talk_to_the_system() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert ".config/niri" not in contents
    assert "niri msg" not in contents
    assert "FileView" not in contents
    assert "QtQuick.Controls" not in contents


def test_keyboard_panel_is_a_card_with_quick_chips_and_variant_dropdown() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "ConfigCard {" in contents
    assert 'title: "Teclado"' in contents
    assert 'iconKind: "keyboard"' in contents
    for label in (
        "Español",
        "Latinoamérica",
        "English (US)",
        "English (UK)",
        "Français",
        "Deutsch",
    ):
        assert f'label: "{label}"' in contents
    assert 'text: "Variante"' not in contents
    assert "subtitle:" not in contents
    assert "function subtitleText()" not in contents
    assert "Predeterminada" in contents
    assert "quickRows" in contents
    assert "ColumnLayout {" in contents
    assert "Repeater {" in contents
    assert "DropdownChoice {" in contents
    assert "root.variantOptions()" in contents
    assert "value: root.pendingVariant" in contents
    assert 'text: root.applying ? "Aplicando…" : "Aplicar"' in contents


def test_keyboard_panel_computes_variant_names_without_redundant_subtitle() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "function variantName(variant)" in contents
    assert 'return "Predeterminada";' in contents
    assert "currentOptionLabel" not in contents
    assert "subtitleText" not in contents
    assert "root.variantName(root.pendingVariant)" in contents


def test_keyboard_panel_applies_the_variant_only_when_present() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    start = contents.index("function applyKeyboard()")
    end = contents.index("ConfigCard {", start)
    block = contents[start:end]
    assert "root.pendingVariant.length > 0" in block
    assert "root.pendingLayout" in block
    assert "root.pendingVariant" in block
    assert "root.pendingVariant" in block


def test_keyboard_panel_has_no_nested_scroll() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "Flickable" not in contents
    assert "GridView" not in contents
    assert "QtQuick.Controls" not in contents


def test_keyboard_panel_compacts_its_controls_and_pins_apply_at_the_bottom() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "contentSpacing: 6" in contents
    assert "compact: true" in contents
    assert "Layout.fillHeight: true" in contents
    assert "elide: Text.ElideRight" in contents
    assert contents.index("Layout.fillHeight: true") < contents.index("id: applyButton")
    apply_id = contents.index("id: applyButton")
    start = contents.rfind("StyledSurface {", 0, apply_id)
    block = contents[start:contents.index("Text {", start)]
    assert "border.width" not in block
    assert "border.color" not in block
    assert "StyledSurface {" in block
    assert 'variant: applyButton.canApply ? "primary" : "chip"' in block
    assert "showBorder: false" in block


def test_keyboard_panel_uses_a_full_width_variant_dropdown() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    start = contents.index("DropdownChoice {")
    block = contents[start:contents.index("onPicked:", start)]
    assert "Layout.fillWidth: true" in block
    assert "compact: true" in block


def test_keyboard_panel_does_not_use_pure_black_surfaces() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert not re.search(
        r"Theme\.(?:m3Surface|m3SurfaceContainer|surface)\b", contents
    )


def test_keyboard_chips_are_centered_in_three_rows() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "readonly property var quickRows: [" in contents
    assert contents.count("Layout.alignment: Qt.AlignHCenter") >= 1
    assert "model: chipRow.modelData" in contents
    assert "delegate: Row {" in contents
    assert "width: chipText.implicitWidth + 16" in contents
    assert "height: 28" in contents
    assert "font.pixelSize: 11" in contents


def test_keyboard_block_spreads_controls_over_the_card_height() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    card = contents[contents.index("ConfigCard {"):contents.index("Process {")]
    assert "id: quickRows" in card
    quick = card[card.index("id: quickRows"):card.index("DropdownChoice {")]
    dropdown_start = card.index("id: variantDropdown")
    dropdown = card[dropdown_start:card.index("id: applyButton", dropdown_start)]
    apply_start = card.index("id: applyButton")
    apply = card[apply_start:card.index("Text {", apply_start)]
    assert "Layout.fillHeight: true" in quick
    assert "Layout.fillHeight: true" in dropdown
    assert "Layout.fillHeight: true" in apply
    assert "Layout.fillWidth: true\n            Layout.fillHeight: true\n            spacing: 5" in quick
    assert card.count("Layout.fillHeight: true") >= 4
    assert "Item {\n            Layout.fillWidth: true\n            Layout.fillHeight: true" not in card
