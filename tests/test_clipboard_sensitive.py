"""El historial no guarda lo que un gestor de contraseñas marca como secreto.

wl-paste --watch exporta CLIPBOARD_STATE=sensitive cuando la oferta trae
x-kde-passwordManagerHint. Klipper respeta esa marca; el historial también.
"""

from __future__ import annotations

import json
import subprocess
import sys
from pathlib import Path

WATCHER = (
    Path(__file__).resolve().parents[1] / "modules" / "appmenu" / "clipboard-watch.py"
)


def copy(cache: Path, text: str, state: str) -> list[str]:
    subprocess.run(  # noqa: S603
        [sys.executable, str(WATCHER)],
        input=text.encode(),
        env={"XDG_CACHE_HOME": str(cache), "CLIPBOARD_STATE": state},
        check=True,
    )
    history = cache / "caparazon" / "clipboard-history.json"
    if not history.is_file():
        return []
    items = json.loads(history.read_text(encoding="utf-8"))["items"]
    return [item["text"] for item in items]


def test_a_sensitive_copy_is_not_stored(tmp_path: Path) -> None:
    assert copy(tmp_path, "texto normal", "data") == ["texto normal"]
    assert copy(tmp_path, "clave secreta", "sensitive") == ["texto normal"]
