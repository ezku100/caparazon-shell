"""Las categorías del menú de aplicaciones se pueden ver al pasar el ratón.

Es una opción de Configs, apagada mientras nadie la encienda. El clic sigue
valiendo, y pasar por encima no debe estorbar a quien busca o usa el teclado.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path
from typing import TypedDict, cast

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
HARNESS = REPOSITORY_ROOT / "tests" / "support" / "rail_target_harness.js"
MENU = REPOSITORY_ROOT / "modules" / "appmenu" / "AppMenu.qml"
LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"
RAIL_BUTTON = REPOSITORY_ROOT / "modules" / "appmenu" / "RailButton.qml"


class RailCase(TypedDict):
    """Resultado de un escenario de la columna de categorías."""

    ok: bool
    expected: object
    value: object
    detail: str


def run_cases() -> dict[str, RailCase]:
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
    return cast("dict[str, RailCase]", json.loads(result.stdout))


def test_the_pointer_shows_a_category_without_getting_in_the_way() -> None:
    failures = [
        f"{case_id}: se esperaba {case['expected']!r} y se obtuvo {case['value']!r}"
        f" ({case['detail']})"
        for case_id, case in run_cases().items()
        if not case["ok"]
    ]
    assert not failures, "\n".join(failures)


def test_the_option_is_off_by_default_and_is_saved() -> None:
    contents = LAYOUT.read_text(encoding="utf-8")

    assert contents.count("property bool appMenuHover: false") == 2
    assert '\\"appMenuHover\\":" + (root.appMenuHover ? "true" : "false")' in contents
    assert "root.appMenuHover = adapter.appMenuHover === true;" in contents
    assert "onAppMenuHoverChanged: if (!root.syncing) root.save()" in contents
    # Con el menú cerrándose ya no se cambia de categoría.
    assert "enabled: ShellLayout.appMenuHover && root.active" in MENU.read_text(
        encoding="utf-8"
    )


def test_the_readme_documents_the_key() -> None:
    for name in ("README.md", "README.en.md"):
        assert "`appMenuHover`" in (REPOSITORY_ROOT / name).read_text(encoding="utf-8")


def test_the_panel_offers_the_switch_in_both_tabs() -> None:
    """El menú se abre desde la barra y desde el dock: no es de una pestaña."""
    contents = PANEL.read_text(encoding="utf-8")
    row = contents[contents.index('label: "Categorías sin clic"') - 120 :][:420]

    assert "visible:" not in row
    assert "ShellLayout.setAppMenuHover(!ShellLayout.appMenuHover)" in row


def test_the_rail_reports_the_pointer_to_the_menu() -> None:
    assert "readonly property bool hovered: hover.hovered" in RAIL_BUTTON.read_text(
        encoding="utf-8"
    )

    contents = MENU.read_text(encoding="utf-8")
    rail = contents[contents.index("id: categoryColumn") :][:1500]
    assert "onHoveredChanged:" in rail
    # El clic sigue funcionando.
    assert "onActivated: root.selectCategory(modelData.key)" in rail


def test_a_short_wait_avoids_changing_while_crossing_the_rail() -> None:
    contents = MENU.read_text(encoding="utf-8")
    timer = contents[contents.index("id: railTimer") :][:260]

    assert "interval: 120" in timer
    assert "root.selectCategory(root.railTarget)" in timer
    assert "onRailTargetChanged:" in contents
