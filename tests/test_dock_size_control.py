"""El tamaño del dock tiene su propio deslizador en la tarjeta «Dock».

El control debe estar siempre visible en la tarjeta Dock (no depende del
selector Barra/Dock) y ser el único deslizador de tamaño del dock: la tarjeta
Disposición conserva sólo el ancho de la barra. La preferencia sigue viviendo
en dock.json mediante root.setDockScale.
"""

from __future__ import annotations

import re
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "BarDockPanel.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"


def panel_contents() -> str:
    return PANEL.read_text(encoding="utf-8")


def matching_brace(contents: str, start: int) -> int:
    """Índice justo después de la llave que cierra la abierta en `start`."""
    depth = 0
    index = start
    quote: str | None = None
    while index < len(contents):
        char = contents[index]
        if quote is not None:
            if char == "\\":
                index += 2
                continue
            if char == quote:
                quote = None
        elif char in ('"', "'"):
            quote = char
        elif contents.startswith("//", index):
            newline = contents.find("\n", index)
            index = len(contents) if newline < 0 else newline + 1
            continue
        elif char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                return index + 1
        index += 1
    raise AssertionError("bloque sin cerrar en BarDockPanel.qml")


def card(contents: str, title: str) -> str:
    """El bloque completo de la ConfigCard con ese título."""
    marker = f'title: "{title}"'
    title_at = contents.index(marker)
    start = contents.rfind("ConfigCard {", 0, title_at)
    assert start >= 0, f"no se encuentra la tarjeta {title}"
    end = matching_brace(contents, contents.index("{", start))
    return contents[start:end]


def setting_sliders(contents: str) -> list[str]:
    """Todos los bloques SettingSlider de un fragmento QML."""
    blocks: list[str] = []
    cursor = 0
    while True:
        start = contents.find("SettingSlider {", cursor)
        if start < 0:
            return blocks
        end = matching_brace(contents, contents.index("{", start))
        blocks.append(contents[start:end])
        cursor = end


def test_the_dock_card_owns_the_only_dock_size_slider() -> None:
    contents = panel_contents()
    dock_card = card(contents, "Dock")
    sliders = setting_sliders(dock_card)

    # La tarjeta Dock tiene dos deslizadores: tamaño del dock y, desde el
    # recoloreado visible, intensidad del tinte. Sólo uno controla el tamaño.
    assert len(sliders) == 2
    size_sliders = [
        slider for slider in sliders if 'label: "Tamaño del dock"' in slider
    ]
    assert len(size_sliders) == 1
    slider = size_sliders[0]
    assert 'label: "Tamaño del dock"' in slider
    assert "labelWidth: 132" in slider
    assert "from: 80" in slider
    assert "to: 120" in slider
    assert "step: 5" in slider
    assert 'suffix: " %"' in slider
    assert "value: Math.round(root.dockScale * 100)" in slider
    assert "onCommitted: (value) => root.setDockScale(value / 100)" in slider
    # Siempre visible en la tarjeta Dock, sin depender del selector Barra/Dock.
    assert "visible:" not in slider

    subtitle = re.search(
        r'subtitle:\s*"Tamaño y orden de apps ancladas · "\s*'
        r"\+\s*Math\.round\(root\.dockScale \* 100\)\s*\+\s*\" %\"",
        dock_card,
    )
    assert subtitle is not None


def test_disposicion_keeps_only_the_bar_width_slider() -> None:
    contents = panel_contents()
    layout_card = card(contents, "Disposición")

    sliders = setting_sliders(layout_card)
    assert len(sliders) == 1
    assert 'label: "Ancho de la barra"' in sliders[0]
    assert 'visible: root.configuring === "bar"' in sliders[0]
    assert 'label: "Tamaño del dock"' not in layout_card

    assert contents.count('label: "Tamaño del dock"') == 1
    assert contents.count('label: "Intensidad del tinte"') == 1
    assert contents.count("SettingSlider {") == 3
    assert "QtQuick.Controls" not in contents


def test_the_dock_size_still_persists_in_dock_json() -> None:
    contents = panel_contents()

    assert 'readonly property string dockPath: ThemeStyle.configDir + "/dock.json"' in contents
    assert "function setDockScale(value)" in contents
    assert '"caparazon-state", "set", root.dockPath, "dockScale", String(wanted)' in contents
    assert "python3" not in contents


def test_the_dock_width_is_content_plus_compact_padding_not_form_dependent() -> None:
    """El ancho visible es contenido escalado + 8 px por lado (como la barra).

    El labio clásico añade el margen de sus esquinas (radiusTop) para que el
    contenido no se salga de la silueta. No lleva el antiguo +16 ni el aire de
    la sombra dentro del plástico, y no depende de la forma elegida.
    """
    contents = DOCK.read_text(encoding="utf-8")

    assert "readonly property int dockPad: 8" in contents
    assert "readonly property int dockLipClearance:" in contents
    assert "dock.dockHasLip ? Theme.radiusTop : 0" in contents
    assert "readonly property int dockEdgePad: dock.dockPad + dock.dockLipClearance" in contents
    # Sólo el labio clásico lleva el margen extra; flotante/integrado no.
    assert 'Theme.dockVariant === "default" && !Theme.cutCorners' in contents
    assert "dock.dockHasLip ? Theme.radiusTop : 0" in contents
    target = contents[
        contents.index("readonly property int targetWidth:")
        : contents.index("property int dockWidth:")
    ]
    assert "Math.round(dock.contentLength * dock.visualScale)" in target
    assert "+ 2 * dock.dockEdgePad" in target
    assert "+ 16" not in target
    assert "Theme.padH" not in target
    assert "Theme.shadowPad" not in target
    assert "dockVariant" not in target
