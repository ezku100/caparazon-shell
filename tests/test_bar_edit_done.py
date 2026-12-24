"""El botón «Listo» de la barra termina el modo edición/arrastre.

El panel Barra y dock enciende `BarLayout.editMode` al montarse para poder
arrastrar los módulos. El usuario necesita una salida visible en la propia
barra: una píldora táctil «Listo» que cancele cualquier arrastre en curso,
apague los marcos y devuelva la barra a su estado normal sin tener que cerrar
el panel. Como el panel no vuelve a llamar a `beginEdit()` mientras siga
abierto, basta con que «Listo» ponga `editMode` en false.
"""

from __future__ import annotations

import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
SLOT = REPOSITORY_ROOT / "modules" / "bar" / "BarModuleSlot.qml"
BAR_LAYOUT = REPOSITORY_ROOT / "theme" / "BarLayout.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "BarDockPanel.qml"
HEX_COLOR = re.compile(r"#[0-9a-fA-F]{3,8}\b")


def _component(bar: str) -> str:
    start = bar.index("component EditDoneButton: Rectangle {")
    # El componente acaba justo antes de la silueta de la barra.
    end = bar.index("// Silueta de la barra:", start)
    return bar[start:end]


def test_bar_has_a_ready_button_with_accessible_done_text() -> None:
    bar = BAR.read_text(encoding="utf-8")
    component = _component(bar)

    assert 'text: "Listo"' in component
    assert "MouseArea {" in component
    assert "hoverEnabled: true" in component
    assert "preventStealing: true" in component
    assert "mouse.accepted = true" in component
    assert "cursorShape: Qt.PointingHandCursor" in component
    # Objetivo táctil cómodo (>= 34 px de alto) y dentro de la franja de 40 px.
    assert "Math.max(34, Math.min(36, Theme.barHeight - 4))" in component
    assert "Theme.roundness === 0 ? 0 : height / 2" in component


def test_ready_button_is_only_shown_while_editing_and_fits_both_orientations() -> None:
    bar = BAR.read_text(encoding="utf-8")
    component = _component(bar)

    assert component.count("visible: BarLayout.editMode") == 1
    # Horizontal: reserva hueco al final del carril derecho.
    right = bar[bar.index("id: rightCluster"):bar.index("id: notificationChip")]
    assert "EditDoneButton {" in right
    assert "visible: BarLayout.editMode" in right
    assert "onActivated: bar.finishBarEdit()" in right
    # Vertical: reserva hueco al pie, sin salirse del grosor de la barra.
    status = bar[
        bar.index("id: verticalStatusIcons"):
        bar.index("id: trayV")
    ]
    assert "EditDoneButton {" in status
    assert "visible: BarLayout.editMode && bar.vertical" in status
    assert "onActivated: bar.finishBarEdit()" in status
    assert "id: horizontalEditDone" in right
    assert "id: verticalEditDone" in status


def test_ready_button_cancels_drag_and_ends_edit_mode_immediately() -> None:
    bar = BAR.read_text(encoding="utf-8")
    slot = SLOT.read_text(encoding="utf-8")

    assert "function finishBarEdit()" in bar
    finish = bar[bar.index("function finishBarEdit()"):]
    finish = finish[:finish.index("\n    }") + len("\n    }")]
    assert "horizontalContent.item.cancelModuleDrag()" in finish
    assert "BarLayout.endEdit();" in finish

    assert "function cancelModuleDrag()" in bar
    cancel = bar[bar.index("function cancelModuleDrag()"):]
    cancel = cancel[:cancel.index("\n                        }")]
    for state in (
        'dragModuleId = "";',
        'dragTargetLane = "";',
        "dragTargetIndex = 0;",
        "dragPointerX = 0;",
        "dragPointerY = 0;",
        "slot.dragging = false;",
    ):
        assert state in cancel

    # Al apagar editMode, el slot suelta el arrastre y avisa al host.
    assert "onEditingChanged: {" in slot
    assert "root.dragging = false;" in slot
    assert "root.host.cancelModuleDrag" in slot
    assert "if (!BarLayout.editMode)" in bar
    assert "horizontalBar.cancelModuleDrag();" in bar


def test_ready_button_uses_theme_tokens_without_controls_or_hex_colors() -> None:
    bar = BAR.read_text(encoding="utf-8")
    component = _component(bar)

    for token in (
        "Theme.barHeight",
        "Theme.roundness",
        "Theme.m3Primary",
        "Theme.m3OnPrimary",
        "Theme.chipHover",
        "Theme.m3OnSurface",
        "Theme.m3Outline",
        "Theme.fontUI",
        "Theme.durFast",
    ):
        assert token in component
    assert "QtQuick.Controls" not in bar
    assert not HEX_COLOR.search(component)


def test_edit_mode_state_is_shared_and_not_forced_again_by_module_changes() -> None:
    layout = BAR_LAYOUT.read_text(encoding="utf-8")
    panel = PANEL.read_text(encoding="utf-8")

    assert "property bool editMode: false" in layout
    assert "function endEdit() {" in layout
    assert "root.editMode = false;" in layout

    # El panel sólo enciende la edición al montarse; no en cada cambio de
    # módulo. Pulsar «Listo» deja editMode en false aunque el panel siga
    # abierto, y se rearma únicamente al reabrir/montar el panel.
    assert panel.count("BarLayout.beginEdit()") == 1
    assert "Component.onCompleted: BarLayout.beginEdit()" in panel
    assert "Component.onDestruction: BarLayout.endEdit()" in panel
    module_change_hooks = panel[panel.index("BarModuleList {"):]
    assert "BarLayout.beginEdit()" not in module_change_hooks
