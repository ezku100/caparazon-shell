"""Los globos y menús salen junto a su icono en todos los monitores.

Quickshell 0.3.2 escala el ancla de un ``PopupWindow`` desde el origen del
monitor, aunque va en coordenadas de la ventana. Con la shell a una escala
distinta del 100 %, en un monitor que no empieza en 0 el menú salía lejos del
icono: 480 px a la izquierda al 125 % en un segundo monitor FHD.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path
from typing import TypedDict, cast

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
HARNESS = REPOSITORY_ROOT / "tests" / "support" / "popup_offset_harness.js"
LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"


class OffsetCase(TypedDict):
    """Resultado de un escenario del corrimiento."""

    ok: bool
    expected: object
    value: object
    detail: str


def run_cases() -> dict[str, OffsetCase]:
    """Ejecuta los escenarios y devuelve sus resultados."""
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    result = subprocess.run(  # noqa: S603
        [node or "node", str(HARNESS)],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return cast("dict[str, OffsetCase]", json.loads(result.stdout))


def popup_files() -> list[Path]:
    """Archivos que abren ventanas ancladas a un elemento."""
    return [
        path
        for path in sorted((REPOSITORY_ROOT / "modules").rglob("*.qml"))
        if "PopupWindow {" in path.read_text(encoding="utf-8")
    ]


def test_the_popup_lands_on_its_icon_in_every_monitor() -> None:
    """Con la cuenta de Quickshell, el ancla cae donde está el icono."""
    failures = [
        f"{case_id}: se esperaba {case['expected']!r} y se obtuvo {case['value']!r}"
        f" ({case['detail']})"
        for case_id, case in run_cases().items()
        if not case["ok"]
    ]
    assert not failures, "\n".join(failures)


def test_the_layout_reads_the_scale_of_the_shell() -> None:
    contents = LAYOUT.read_text(encoding="utf-8")

    assert 'import "PopupOffset.js" as PopupOffset' in contents
    assert 'Number(Quickshell.env("QT_SCALE_FACTOR")) || 1' in contents
    for axis, origin in (("X", "virtualX"), ("Y", "virtualY")):
        body = contents[contents.index(f"function popupShift{axis}(item)") :][:160]
        # Los menús nacen sin icono: sin él no hay monitor del que partir.
        assert f"item ? PopupOffset.shift(item.Screen.{origin}, root.shellScale) : 0" in body


def test_every_popup_corrects_both_axes() -> None:
    """Uno sin corregir volvería a salir lejos del icono."""
    files = popup_files()
    assert files

    for path in files:
        contents = path.read_text(encoding="utf-8")
        popups = contents.count("PopupWindow {")
        for axis in ("x", "y"):
            corrected = f"anchor.rect.{axis}: ShellLayout.popupShift{axis.upper()}("
            assert contents.count(corrected) == popups, f"{path.name}: eje {axis}"
