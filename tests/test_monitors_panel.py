import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "MonitorsPanel.qml"


def test_monitors_panel_reads_and_applies_through_the_cli() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert '"caparazon-wm"' in contents
    assert '"monitors"' in contents
    assert '"--apply"' in contents
    assert "root.pendingJson" in contents
    assert "JSON.stringify" in contents


def test_monitors_panel_does_not_talk_to_the_system() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert ".config/niri" not in contents
    assert "niri msg" not in contents
    assert "FileView" not in contents
    assert "QtQuick.Controls" not in contents


def test_monitors_panel_exposes_the_new_card_controls() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "ConfigCard {" in contents
    assert 'title: "Monitores"' in contents
    assert 'iconKind: "monitor"' in contents
    assert "subtitle:" not in contents
    assert "function summaryText()" not in contents
    assert "function outputTitle" not in contents
    assert "headerAction: root.outputs.length > 0 ? monitorPill : null" in contents
    assert "monitorPill" in contents
    assert '"Monitor principal"' in contents
    assert "SettingSwitch {" in contents
    assert "DropdownChoice {" in contents
    assert "StepperInput {" in contents
    assert "SegmentedChoice {" in contents
    assert '"Normal"' in contents
    assert '"90°"' in contents
    assert 'text: root.applying ? "Aplicando…" : "Aplicar"' in contents
    assert "errorMessage" in contents
    assert "noticeMessage" in contents


def test_monitors_panel_previews_and_selects_outputs() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "previewBox" in contents
    assert "thumbnail" in contents
    assert "function selectOutput(name)" in contents
    assert "root.selectedName = name" in contents
    assert "String(thumbnail.index + 1)" in contents
    assert 'text: "★"' in contents
    assert "StyledSurface {" in contents
    assert 'variant: thumbnail.selected ? "primary" : "chip"' in contents
    assert 'variant: applyButton.canApply ? "primary" : "chip"' in contents
    assert 'Theme.surfaceItemColor("primary")' in contents
    assert "Qt.darker(Theme.chip, 1.45)" in contents


def test_monitors_panel_marks_selection_independently_from_primary() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    select_start = contents.index("function selectOutput(name)")
    select_end = contents.index("function patchSelected", select_start)
    block = contents[select_start:select_end]
    assert "root.primaryName" not in block
    assert "root.selectedName = name" in block

    preview_start = contents.index("id: thumbnail")
    preview_end = contents.index("SettingSwitch {", preview_start)
    preview = contents[preview_start:preview_end]
    assert "modelData.name === root.selectedName" in preview
    assert "modelData.name === root.primaryName" in preview


def test_monitors_panel_keeps_selected_monitor_after_state_reload() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    start = contents.index("function applyState(payload) {")
    end = contents.index("function selectedOutput()", start)
    block = contents[start:end]

    assert "const previousSelection = root.selectedName" in block
    expected = (
        "root.selectedName = next[previousSelection] ? previousSelection : "
        "root.primaryName"
    )
    assert expected in block


def test_monitors_primary_switch_marks_the_selected_output() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "function choosePrimary()" in contents
    assert "root.primaryName = root.selectedName" in contents
    assert "onToggled: root.choosePrimary()" in contents
    assert '"Principal marcado; aplica para guardarlo."' in contents


def test_monitors_resolution_uses_a_collapsed_dropdown() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "function selectedModeOptions()" in contents
    assert "key: mode.label" in contents
    assert "onPicked: (key) => root.patchSelected({ mode: key })" in contents
    assert "DropdownChoice {" in contents
    assert "resolutionsOpen" not in contents


def test_monitors_position_uses_steppers_bound_to_the_draft() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "StepperInput {" in contents
    assert "id: xInput" in contents
    assert "id: yInput" in contents
    assert "value: root.selectedDraft() ? root.selectedDraft().x : 0" in contents
    assert "value: root.selectedDraft() ? root.selectedDraft().y : 0" in contents
    assert "onValueEdited: (value) => root.patchSelected({ x: value })" in contents
    assert "onValueEdited: (value) => root.patchSelected({ y: value })" in contents


def test_monitors_panel_refreshes_the_shell_primary_after_apply() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    start = contents.index("if (exitCode === 0)")
    end = contents.index("} else if", start)
    block = contents[start:end]

    assert "load.running = true" in block
    assert "ShellLayout.refreshPrimary()" in block
    assert (
        block.index("load.running = true")
        < block.index("ShellLayout.refreshPrimary()")
    )


def test_monitors_panel_has_no_nested_scroll() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "Flickable" not in contents
    assert "GridView" not in contents
    assert "interactive" not in contents


def test_monitors_panel_compacts_its_controls_to_fit_the_fixed_card() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "contentSpacing: 3" in contents
    assert contents.count("compact: true") >= 5
    assert "Layout.fillHeight: true" in contents
    assert "Layout.preferredWidth: 132" in contents
    assert "elide: Text.ElideRight" in contents


def test_monitors_panel_places_the_preview_beside_the_controls() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "RowLayout {" in contents
    preview = contents.index("id: previewBox")
    controls = contents.index("id: resolutionDropdown")
    assert preview < controls
    block = contents[preview:controls]
    assert "Layout.fillHeight: true" in block
    assert "Layout.preferredWidth: 132" in block
    preview_container = contents[preview:contents.index("id: thumbnail")]
    assert "border.width" not in preview_container
    assert "border.color" not in preview_container
    assert "Theme.m3OutlineVariant" not in block
    assert "Theme.chip" in block


def test_monitors_panel_packs_position_and_apply_in_one_row() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    x_index = contents.index("id: xInput")
    y_index = contents.index("id: yInput")
    apply_index = contents.index("id: applyButton")
    assert x_index < y_index < apply_index
    block = contents[x_index:apply_index]
    assert "Layout.fillWidth: true" in block
    assert "compact: true" in block


def test_monitors_panel_does_not_use_pure_black_surfaces() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert not re.search(
        r"Theme\.(?:m3Surface|m3SurfaceContainer|surface)\b", contents
    )


def test_monitors_preview_uses_a_dark_derived_fill_not_pure_black() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    start = contents.index("id: previewBox")
    end = contents.index("id: thumbnail", start)
    block = contents[start:end]
    assert "Qt.darker(Theme.chip" in block
    assert "border.width" not in block
    assert "border.color" not in block
    assert "Theme.m3Surface" not in block
    assert "#000000" not in block


def test_monitors_thumbnail_reflects_draft_rotation() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    assert "function transformFor(name)" in contents
    assert "root.transformKey(draft.transform)" in contents
    start = contents.index("id: thumbnail")
    block = contents[start:contents.index("SettingSwitch {", start)]
    assert "root.transformFor(modelData.name)" in block
    assert 'rotation === "90" || rotation === "270"' in block
    assert "Layout.preferredWidth: portrait" in block
    assert "Layout.preferredHeight: portrait" in block
    assert "Layout.preferredWidth: portrait\n                                ? landscapeHeight" in block
    assert "Layout.preferredHeight: portrait\n                                ? landscapeWidth" in block


def test_monitors_apply_button_has_no_neutral_border() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    start = contents.index("id: applyButton")
    block = contents[start:contents.index("Text {", start)]
    assert "border.width" not in block
    assert "border.color" not in block
