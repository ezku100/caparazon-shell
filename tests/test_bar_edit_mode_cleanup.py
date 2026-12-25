"""El modo edición de la barra se apaga al terminar de modificarla.

El panel Barra y dock enciende `BarLayout.editMode` para poder arrastrar los
módulos sobre la barra. Al cerrar el panel o cambiar a otra categoría, los
marcos redondeados de arrastre deben desaparecer de inmediato, no quedarse
hasta que termine la animación de cierre o se destruya el panel.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
SLOT = REPOSITORY_ROOT / "modules" / "bar" / "BarModuleSlot.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "BarDockPanel.qml"


def test_the_bar_ends_edit_mode_when_the_panel_closes_or_changes_category() -> None:
    contents = BAR.read_text(encoding="utf-8")

    assert "target: bar.secondMenuState" in contents
    assert "function onOpenedChanged()" in contents
    assert "function onCategoryChanged()" in contents
    assert "BarLayout.endEdit();" in contents
    assert 'bar.secondMenuState.category !== "barra-dock"' in contents


def test_bar_module_drag_frames_only_exist_while_editing() -> None:
    slot = SLOT.read_text(encoding="utf-8")
    bar = BAR.read_text(encoding="utf-8")

    assert "visible: root.editing" in slot
    assert "enabled: root.editing" in slot
    assert "onEditingChanged: {" in slot
    assert "root.dragging = false;" in slot
    assert "root.host.cancelModuleDrag" in slot
    assert "border.width: root.dragging ? 2 : 1" in slot
    # Al salir del modo edición también se limpia el fantasma de arrastre.
    assert "function onEditModeChanged()" in bar
    assert "horizontalBar.cancelModuleDrag();" in bar


def test_the_panel_still_brackets_the_edit_mode() -> None:
    panel = PANEL.read_text(encoding="utf-8")

    assert "Component.onCompleted: BarLayout.beginEdit()" in panel
    assert "Component.onDestruction: BarLayout.endEdit()" in panel
