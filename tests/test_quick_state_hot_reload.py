"""quick.json se recarga en caliente al aplicar un perfil/escena.

Los perfiles copian quick.json de forma atómica. Antes la shell sólo leía ese
archivo al arrancar; ahora un FileView con watchChanges sincroniza No molestar
y Mantener despierto sin reiniciar y sin devolver una escritura en bucle.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SHELL = REPOSITORY_ROOT / "shell.qml"


def test_shell_watches_quick_json_for_external_changes() -> None:
    contents = SHELL.read_text(encoding="utf-8")

    assert "id: quickStateFile" in contents
    assert "path: shellRoot.quickStatePath" in contents
    assert "watchChanges: true" in contents
    assert "onFileChanged: reload()" in contents
    assert "property bool quickStateSyncing: false" in contents
    assert "function setQuickStateValues(doNotDisturb, keepAwake)" in contents
    # Se conserva la firma que fija el contrato de persistencia.
    assert "function applyQuickState(raw)" in contents


def test_external_reload_does_not_write_back_in_a_loop() -> None:
    contents = SHELL.read_text(encoding="utf-8")

    assert "if (!shellRoot.quickStateSyncing)" in contents
    assert "shellRoot.setQuickStateValues(nextDnd, nextAwake)" in contents
    assert "quickStateAdapter.doNotDisturb === true" in contents
    assert "quickStateAdapter.keepAwake === true" in contents
    # Sigue usando el helper persistente y su carga inicial.
    assert '"load-quick"' in contents
    assert '"save-quick"' in contents
