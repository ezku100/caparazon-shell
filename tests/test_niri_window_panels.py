import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu"
WINDOWS = SECOND_MENU / "WindowStylePanel.qml"
BEHAVIOR = SECOND_MENU / "WindowBehaviorPanel.qml"


def test_window_style_panel_reads_and_applies_through_the_cli() -> None:
    contents = WINDOWS.read_text(encoding="utf-8")
    assert '"caparazon-wm"' in contents
    assert '"window-style"' in contents
    assert '"--set"' in contents
    assert "root.pendingAssignment" in contents


def test_window_style_panel_does_not_talk_to_the_system() -> None:
    contents = WINDOWS.read_text(encoding="utf-8")
    assert ".config/niri" not in contents
    assert "niri msg" not in contents
    assert "FileView" not in contents
    assert "QtQuick.Controls" not in contents
    assert "25-border-accent.kdl" not in contents


def test_window_preview_inner_cards_have_no_neutral_border() -> None:
    windows = WINDOWS.read_text(encoding="utf-8")
    start = windows.index("id: mockRow")
    block = windows[start:windows.index("ColumnLayout {", start)]
    assert "Math.max(1, Math.min(4, root.borderWidth))" in block
    assert "root.previewBorderColor" in block
    assert ": 0" in block
    assert '"transparent"' in block
    assert "Theme.m3OutlineVariant" not in block


def test_window_style_panel_exposes_sliders_preview_and_border_switch() -> None:
    contents = WINDOWS.read_text(encoding="utf-8")
    assert "ConfigCard {" in contents
    assert 'title: "Ventanas"' in contents
    assert 'iconKind: "window"' in contents
    assert "subtitle:" not in contents
    assert "function subtitleText()" not in contents
    assert '"Redondeo "' not in contents
    assert '" · Separación "' not in contents
    assert "SettingSlider {" in contents
    assert 'label: "Redondeo"' in contents
    assert 'label: "Separación"' in contents
    assert 'label: "Borde"' in contents
    for key in ("cornerRadius", "gaps", "borderWidth"):
        expected = (
            "onCommitted: (value) => root.sendStyle("
            f'"{key}=" + Math.round(value))'
        )
        assert expected in contents
    assert 'text: "Color del borde"' in contents
    assert "note:" not in contents
    assert "DropdownChoice {" in contents
    assert "id: borderColorDropdown" in contents
    assert "opensUpward: true" in contents
    assert "options: root.borderColorChoices()" in contents
    assert "value: root.borderColorValue()" in contents
    assert "onPicked: (key) => root.chooseBorderColor(key)" in contents
    assert 'root.sendStyle("borderColor=" + String(key))' in contents
    assert 'root.sendStyle("borderAuto=true")' in contents
    assert "root.toggleBorderAuto()" not in contents
    for choice in ("Automático", "Acento", "Secundario", "Terciario",
                   "Error", "Claro", "Personalizado"):
        assert f'label: "{choice}"' in contents
    assert 'text: "Aplicar"' not in contents
    assert "preview" in contents
    assert "mockWindow" in contents
    assert "root.cornerRadius" in contents
    assert "root.gaps" in contents
    assert "root.borderWidth" in contents


def test_window_style_panel_restores_state_after_an_apply_failure() -> None:
    contents = WINDOWS.read_text(encoding="utf-8")
    assert "root.keepErrorOnLoad = true" in contents
    assert "load.running = true" in contents
    assert "No se pudo aplicar el ajuste de ventanas" in contents
    assert 'root.pendingAssignment.indexOf("borderAuto=") === 0' in contents
    assert 'root.pendingAssignment.indexOf("borderColor=") === 0' in contents


def test_window_behavior_panel_reads_and_applies_through_the_cli() -> None:
    contents = BEHAVIOR.read_text(encoding="utf-8")
    assert '"caparazon-wm"' in contents
    assert '"window-behavior"' in contents
    assert '"--set"' in contents
    assert "root.pendingAssignment" in contents


def test_window_behavior_panel_does_not_talk_to_the_system() -> None:
    contents = BEHAVIOR.read_text(encoding="utf-8")
    assert ".config/niri" not in contents
    assert "niri msg" not in contents
    assert "FileView" not in contents
    assert "QtQuick.Controls" not in contents


def test_window_behavior_panel_has_the_two_instant_switches() -> None:
    contents = BEHAVIOR.read_text(encoding="utf-8")
    assert "ConfigCard {" in contents
    assert 'title: "Comportamiento"' in contents
    assert 'iconKind: "behavior"' in contents
    assert "subtitle:" not in contents
    assert "function subtitleText()" not in contents
    assert '"Enfoque auto: sí"' not in contents
    assert '"Centrar: sí"' not in contents
    assert 'label: "Enfoque automático"' in contents
    assert 'label: "Centrar ventanas"' in contents
    assert "note:" not in contents
    assert "root.toggleFocusFollowsMouse()" in contents
    assert "root.toggleCenterWindows()" in contents
    assert 'text: "Aplicar"' not in contents
    assert "focusFollowsMouse=" in contents
    assert "centerWindows=" in contents


def test_new_niri_components_are_reusable_and_token_driven() -> None:
    for name in (
        "DropdownChoice.qml",
        "SettingSwitch.qml",
        "SettingSlider.qml",
        "StepperInput.qml",
    ):
        path = SECOND_MENU / name
        assert path.is_file()
        assert path.stat().st_size < 12_000
        contents = path.read_text(encoding="utf-8")
        assert "Theme.m3Primary" in contents or "Theme.text" in contents
        assert "QtQuick.Controls" not in contents
        assert "Flickable" not in contents

    dropdown = (SECOND_MENU / "DropdownChoice.qml").read_text(encoding="utf-8")
    assert "property int visibleRows: 6" in dropdown
    assert "function scrollRows(delta)" in dropdown
    assert "onWheel:" in dropdown
    assert "onClicked: root.toggleOpen()" in dropdown

    slider = (SECOND_MENU / "SettingSlider.qml").read_text(encoding="utf-8")
    assert "signal moved(real value)" in slider
    assert "signal committed(real value)" in slider
    assert "onReleased:" in slider

    stepper = (SECOND_MENU / "StepperInput.qml").read_text(encoding="utf-8")
    assert "signal valueEdited(int value)" in stepper
    assert "onEditingFinished: root.commitText()" in stepper
    assert "root.stepBy(1)" in stepper
    assert "root.stepBy(-1)" in stepper


def test_shared_card_lets_the_content_size_the_card() -> None:
    card = (SECOND_MENU / "ConfigCard.qml").read_text(encoding="utf-8")
    assert "property int headerActionWidth: 200" in card
    assert "implicitHeight: 14 + header.height + 8" in card
    assert "contentLayout.implicitHeight" in card


def test_window_style_panel_uses_a_compact_side_by_side_layout() -> None:
    contents = WINDOWS.read_text(encoding="utf-8")
    assert "contentSpacing: 0" in contents
    assert "RowLayout {" in contents
    assert "Layout.preferredWidth: 132" in contents
    assert "Layout.fillHeight: true" in contents
    assert contents.count("compact: true") == 4
    assert "elide: Text.ElideRight" in contents


def test_window_behavior_panel_keeps_two_fixed_rows_with_air_below() -> None:
    contents = BEHAVIOR.read_text(encoding="utf-8")
    assert "contentSpacing: 6" in contents
    assert "Layout.fillHeight: true" not in contents
    assert "compact: true" not in contents
    assert "elide: Text.ElideRight" in contents


def test_dropdown_follows_the_quick_settings_floating_menu_style() -> None:
    dropdown = (SECOND_MENU / "DropdownChoice.qml").read_text(encoding="utf-8")
    assert "property bool compact: false" in dropdown
    assert "visible: opacity > 0" in dropdown
    assert "opacity: root.open ? 1 : 0" in dropdown
    assert "Behavior on opacity" in dropdown
    assert "easing.type: Easing.OutQuart" in dropdown
    assert "scale: root.open" not in dropdown
    assert "transform: Translate" not in dropdown
    assert "radius: Theme.radius + 4" in dropdown
    assert 'variant: "popup"' in dropdown
    assert "borderColor: Theme.m3Outline" in dropdown
    assert "radius: root.compact ? 8 : 10" in dropdown
    assert 'variant: root.open ? "focus" : "internalbg"' in dropdown
    assert "borderColor: root.open ? Theme.m3Primary : Theme.m3OutlineVariant" in dropdown
    assert 'variant: optionRow.current ? "primary" : "focus"' in dropdown


def test_shared_card_exposes_compact_content_spacing() -> None:
    card = (SECOND_MENU / "ConfigCard.qml").read_text(encoding="utf-8")
    assert "property int contentSpacing: 8" in card
    assert "spacing: root.contentSpacing" in card


def test_shared_components_expose_compact_variants() -> None:
    for name in (
        "SettingSwitch.qml",
        "SettingSlider.qml",
        "StepperInput.qml",
        "SegmentedChoice.qml",
    ):
        contents = (SECOND_MENU / name).read_text(encoding="utf-8")
        assert "property bool compact: false" in contents


def test_open_dropdowns_lift_their_card_above_the_neighbours() -> None:
    monitors = (SECOND_MENU / "MonitorsPanel.qml").read_text(encoding="utf-8")
    keyboard = (SECOND_MENU / "KeyboardLayoutPanel.qml").read_text(encoding="utf-8")
    assert "id: resolutionDropdown" in monitors
    assert "z: resolutionDropdown.open ? 30 : 0" in monitors
    assert "id: variantDropdown" in keyboard
    assert "z: variantDropdown.open ? 30 : 0" in keyboard
    windows = (SECOND_MENU / "WindowStylePanel.qml").read_text(encoding="utf-8")
    assert "id: borderColorDropdown" in windows
    assert "z: borderColorDropdown.open ? 30 : 0" in windows


def test_new_niri_cards_and_controls_avoid_pure_black_surfaces() -> None:
    for name in (
        "DropdownChoice.qml",
        "SettingSwitch.qml",
        "SettingSlider.qml",
        "StepperInput.qml",
        "MonitorsPanel.qml",
        "KeyboardLayoutPanel.qml",
        "WindowStylePanel.qml",
        "WindowBehaviorPanel.qml",
        "NiriConfigsPanel.qml",
    ):
        contents = (SECOND_MENU / name).read_text(encoding="utf-8")
        assert not re.search(
            r"Theme\.(?:m3Surface|m3SurfaceContainer|surface)\b", contents
        ), name


def test_dropdown_supports_swatch_options_and_upward_opening() -> None:
    dropdown = (SECOND_MENU / "DropdownChoice.qml").read_text(encoding="utf-8")
    assert "property bool opensUpward: false" in dropdown
    assert "function swatchFor(key)" in dropdown
    assert "id: currentSwatch" in dropdown
    assert "id: optionSwatch" in dropdown
    assert "top: root.opensUpward ? undefined : button.bottom" in dropdown
    assert "bottom: root.opensUpward ? button.top : undefined" in dropdown


def test_window_preview_is_a_theme_gradient_and_sliders_are_inline() -> None:
    windows = WINDOWS.read_text(encoding="utf-8")
    start = windows.index("id: preview")
    preview = windows[start:windows.index("ColumnLayout {", start)]
    assert "radius: 10" in preview
    assert "gradient: Gradient {" in preview
    assert "Theme.m3Primary" in preview
    assert "Theme.m3Secondary" in preview
    assert "m3SurfaceContainer" not in preview
    assert "#000000" not in preview
    assert 'color: "transparent"' not in preview

    slider = (SECOND_MENU / "SettingSlider.qml").read_text(encoding="utf-8")
    assert "verticalCenter: parent.verticalCenter" in slider
    assert "Theme.m3OutlineVariant" in slider
    assert "Theme.m3Outline" in slider


def test_window_style_panel_spreads_its_controls_over_the_card_height() -> None:
    contents = WINDOWS.read_text(encoding="utf-8")
    start = contents.index("ColumnLayout {")
    block = contents[start:contents.index("Process {", start)]
    assert block.count("Layout.fillHeight: true") >= 5
    assert block.count("compact: true") == 4


def test_setting_switch_keeps_the_off_track_visible_without_neutral_border() -> None:
    switch = (SECOND_MENU / "SettingSwitch.qml").read_text(encoding="utf-8")
    assert 'variant: root.value ? "primary" : "chip"' in switch
    assert "Theme.m3OutlineVariant" not in switch
    assert "right: swatchBox.visible ? swatchBox.left : track.left" in switch
    assert "Theme.surfaceItemColor(\"primary\")" in switch
    assert "showBorder: false" in switch

    slider = (SECOND_MENU / "SettingSlider.qml").read_text(encoding="utf-8")
    assert "implicitHeight: root.compact ? 23 : 34" in slider
    assert 'variant: "internalbg"' in slider
    assert 'variant: "primary"' in slider
    assert "Theme.m3OutlineVariant" in slider
    assert "border.color: Theme.m3Outline" not in slider


def test_stepper_and_apply_controls_have_no_neutral_border() -> None:
    stepper = (SECOND_MENU / "StepperInput.qml").read_text(encoding="utf-8")
    assert "Theme.m3OutlineVariant" not in stepper
    assert "border.width" not in stepper

    windows = WINDOWS.read_text(encoding="utf-8")
    assert "Theme.m3OutlineVariant" not in windows
    for name in ("KeyboardLayoutPanel.qml", "MonitorsPanel.qml"):
        contents = (SECOND_MENU / name).read_text(encoding="utf-8")
        assert "Theme.m3OutlineVariant" not in contents
