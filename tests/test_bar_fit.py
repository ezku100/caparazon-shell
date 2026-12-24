"""La barra horizontal reparte su ancho midiendo lo que lleva dentro.

La barra se compactaba con un límite fijo (menos de 1400 px de pantalla). Un
monitor FHD al 125 % mide 1536 px lógicos: no llegaba al límite y los anillos
de recursos se dibujaban encima de la fecha. Ahora decide ``BarFit.js`` con
las medidas reales, así que sirve para cualquier escala y cantidad de iconos.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
HARNESS = REPOSITORY_ROOT / "tests" / "support" / "bar_fit_harness.js"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
TRAY = REPOSITORY_ROOT / "modules" / "bar" / "Tray.qml"
ACTIVE_WINDOW = REPOSITORY_ROOT / "modules" / "bar" / "ActiveWindow.qml"
GAP = 16

Cases = dict[str, dict[str, float]]


@pytest.fixture(scope="module")
def cases() -> Cases:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    result = subprocess.run(
        [node, str(HARNESS)], capture_output=True, text=True, timeout=60, check=False
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def test_a_wide_bar_keeps_the_clock_centered(cases: Cases) -> None:
    fit = cases["fhd"]

    assert (fit["compact"], fit["rings"], fit["offset"]) == (False, True, 0)


@pytest.mark.parametrize(
    "name",
    [
        "fhd",
        "fhd125",
        "fhd125Full",
        "fhd125Chips",
        "fhd150",
        "fhd150Folded",
        "narrow",
        "longLeft",
    ],
)
def test_nothing_overlaps(cases: Cases, name: str) -> None:
    fit = cases[name]

    assert fit["leftAir"] >= GAP
    assert fit["rightAir"] >= GAP


def test_at_125_the_clock_moves_and_nothing_disappears(cases: Cases) -> None:
    fit = cases["fhd125"]

    assert not fit["compact"]
    assert fit["rings"]
    assert fit["offset"] < 0


@pytest.mark.parametrize(
    ("name", "compact", "rings"),
    [
        ("fhd150Folded", False, True),
        # Entre medio se va sólo la fecha: los anillos siguen a la vista.
        ("narrow", True, True),
        ("fhd150", True, False),
    ],
)
def test_the_date_goes_before_the_rings(
    cases: Cases, name: str, *, compact: bool, rings: bool
) -> None:
    fit = cases[name]

    assert (fit["compact"], fit["rings"]) == (compact, rings)


def test_a_long_left_side_pushes_the_clock_to_the_right(cases: Cases) -> None:
    assert cases["longLeft"]["offset"] > 0


def test_a_bar_without_room_drops_everything_optional(cases: Cases) -> None:
    fit = cases["tooNarrow"]

    assert fit["compact"]
    assert not fit["rings"]


def test_the_bar_uses_the_measured_layout() -> None:
    contents = BAR.read_text(encoding="utf-8")

    assert 'import "BarFit.js" as BarFit' in contents
    assert "BarFit.layoutFor(" in contents
    assert "horizontalCenterOffset: horizontalRoot.fit.offset" in contents
    # Sin límites fijos de pantalla: es lo que fallaba al 125 %.
    assert "bar.screen.width < 1400" not in contents


def test_the_vertical_bar_shares_the_same_layout() -> None:
    """En los laterales la bandeja desplegada tapaba el reloj al 125 %."""
    contents = BAR.read_text(encoding="utf-8")
    start = contents.index("id: verticalCenter\n")
    block = contents[start : contents.index("UpdateChip {", start)]

    assert "verticalCenterOffset: BarFit.centerOffset(" in block


def test_folding_the_tray_does_not_shake_the_vertical_clock() -> None:
    """El reparto usa el alto final de la bandeja, no el de la animación.

    Al plegarla los anillos aparecen de inmediato, pero la bandeja tarda en
    encogerse: con las posiciones animadas el reloj saltaba y volvía.
    """
    contents = BAR.read_text(encoding="utf-8")
    start = contents.index("id: verticalCenter\n")
    block = contents[start : contents.index("UpdateChip {", start)]

    assert "trayV.settledHeight" in block
    assert "trayV.y" not in block
    assert "resourceMonitorV.y" not in block
    assert "Behavior on anchors.verticalCenterOffset" in block
    assert "height: root.settledHeight" in TRAY.read_text(encoding="utf-8")


def test_only_the_visible_window_name_takes_room() -> None:
    """Reservar siempre el nombre más largo quitaba la fecha sin necesidad."""
    contents = ACTIVE_WINDOW.read_text(encoding="utf-8")

    for mode in ("wide", "compact"):
        start = contents.index(f"readonly property real {mode}Width:")
        block = contents[start : contents.index("\n    readonly", start)]
        assert 'root.appId === ""' in block
        assert f"Math.min(root.{mode}NameWidth, nameText.implicitWidth)" in block
