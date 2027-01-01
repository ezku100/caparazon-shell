"""Reordenación de la categoría «Módulos»: botones ▲▼.

El orden se cambia con botones por fila (un salto por clic), se
persiste en modules.json y los bindings de las superficies se
reevalúan con la revisión del registro.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
MODULES = REPOSITORY_ROOT / "theme" / "Modules.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ModulesPanel.qml"


def test_modules_singleton_moves_to_an_exact_position() -> None:
    contents = MODULES.read_text(encoding="utf-8")

    assert "function moveTo(surface, id, index, persist = true)" in contents
    # El move ±1 viejo desapareció: el panel arrastra a posición
    # exacta y el registro sólo ofrece el salto directo.
    assert "function move(surface, id, delta)" not in contents
    # Cada salto reevalúa los bindings de las superficies; sólo se
    # guarda en disco con persist (durante el arrastre se muta en
    # memoria para que el vigilante no recargue a media maniobra).
    assert "root.revision++" in contents
    assert "if (persist)" in contents
    assert "root.save()" in contents
    # El guard de rango sigue mandando: fuera de rango, no hace nada.
    assert "index < 0 || index >= list.length" in contents
    # Escritura atómica: tmp y renombrar, como el resto de ajustes.
    assert "$3.tmp" in contents


def test_modules_panel_reorders_with_buttons() -> None:
    """El orden se mueve con los botones ▲▼ de cada fila: un salto por
    clic vía moveTo (que acota el rango y guarda una sola vez). El
    experimento de arrastre (fantasma, umbral y reacomodo en vivo) se
    retiró: los botones son el mecanismo probado."""
    contents = PANEL.read_text(encoding="utf-8")

    # Los botones volvieron y saltan con moveTo.
    assert "▲" in contents
    assert "▼" in contents
    assert "Modules.moveTo(surface, moduleId," in contents
    # El interruptor conserva su propio control.
    assert "Modules.setEnabled(" in contents
    # La mecánica del arrastre se fue: sin fantasma, sin estado de
    # arrastre y sin diagnósticos temporales.
    assert "id: ghost" not in contents
    assert "draggingId" not in contents
    assert "beginDrag" not in contents
    assert "DIAG" not in contents
