"""Aritmética pura del reparto de espacio de la Barra dock.

``modules/bar/BarDockLayout.js`` decide cuántas apps caben en el centro y
qué piezas laterales se encogen con el orden de prioridad: tira de apps
fija, música completa -> mini -> oculta, bandeja plegada, iconos inactivos
ocultos y fecha compactada a hora. Se ejecuta el propio archivo con node o
gjs (el que esté disponible).
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
LAYOUT = REPOSITORY_ROOT / "modules" / "bar" / "BarDockLayout.js"

BASE = {
    "margin": 44,
    "clusterGap": 10,
    "itemGap": 14,
    "launcher": 28,
    "workspaces": 146,
    "clockFull": 120,
    "clockCompact": 48,
    "hasTrack": True,
    "musicFull": 256,
    "musicMini": 64,
    "trayCount": 2,
    "trayExpanded": 94,
    "trayCollapsed": 26,
    "trayGap": 16,
    "statusAll": 5,
    "statusActive": 3,
    "statusItemLen": 28,
    "statusSpacing": 4,
    "centerCount": 5,
    "itemSize": 36,
    "itemSpacing": 5,
    "overflowSize": 36,
}


def run_js(cases: dict[str, object]) -> dict[str, object]:
    engine = shutil.which("node") or shutil.which("gjs")
    if engine is None:
        pytest.skip("node/gjs no disponible")

    source = LAYOUT.read_text(encoding="utf-8")
    # `.pragma library` es una directiva de QML, no de node/gjs.
    if source.startswith(".pragma library"):
        source = source.split("\n", 1)[1]
    script = (
        source
        + "\nconst __cases = "
        + json.dumps(cases)
        + ";\nconst __out = {};\n"
        "for (const [name, input] of Object.entries(__cases)) {\n"
        "  const item = input && input.__call;\n"
        "  if (item === 'stripFull') __out[name] = stripFull(...input.args);\n"
        "  else if (item === 'stripPlan') __out[name] = stripPlan(...input.args);\n"
        "  else if (item === 'statusLength') __out[name] = statusLength(...input.args);\n"
        "  else __out[name] = plan(input);\n"
        "}\n"
        "print(JSON.stringify(__out));\n"
    )
    tmp = Path("/tmp/opencode_bar_dock_layout.js")
    tmp.write_text(script, encoding="utf-8")
    result = subprocess.run(  # noqa: S603
        [engine, str(tmp)],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def test_strip_and_status_measures() -> None:
    out = run_js({
        "full": {"__call": "stripFull", "args": [5, 36, 5]},
        "empty": {"__call": "stripFull", "args": [0, 36, 5]},
        "fits": {"__call": "stripPlan", "args": [5, 200, 36, 5, 36]},
        "overflow": {"__call": "stripPlan", "args": [5, 192, 36, 5, 36]},
        "tooNarrow": {"__call": "stripPlan", "args": [5, 72, 36, 5, 36]},
        "noRoom": {"__call": "stripPlan", "args": [5, 20, 36, 5, 36]},
        "status": {"__call": "statusLength", "args": [5, 28, 4]},
        "statusEmpty": {"__call": "statusLength", "args": [0, 28, 4]},
    })

    assert out["full"] == 200
    assert out["empty"] == 0
    assert out["fits"] == {
        "length": 200, "visibleCount": 5, "overflow": False,
    }
    assert out["overflow"] == {
        "length": 159, "visibleCount": 3, "overflow": True,
    }
    # El botón «⋯» también respeta el hueco disponible.
    assert out["tooNarrow"]["length"] <= 72
    assert out["tooNarrow"]["visibleCount"] == 0
    assert out["noRoom"] == {
        "length": 0, "visibleCount": 0, "overflow": False,
    }
    assert out["status"] == 156
    assert out["statusEmpty"] == 0


def test_priority_order_music_mini_then_hidden_then_tray_status_date() -> None:
    out = run_js({
        str(length): {**BASE, "length": length}
        for length in (1500, 1400, 1100, 950)
    })

    wide = out["1500"]
    assert wide["music"] == "complete"
    assert wide["visibleApps"] == 5
    assert not wide["overflow"]
    assert wide["trayCollapsed"] is False
    assert wide["hideInactiveStatus"] is False
    assert wide["dateCompact"] is False

    mini = out["1400"]
    assert mini["music"] == "mini"
    assert mini["visibleApps"] == 5
    assert mini["trayCollapsed"] is False
    assert mini["hideInactiveStatus"] is False
    assert mini["dateCompact"] is False

    hidden = out["1100"]
    assert hidden["music"] == "hidden"
    assert hidden["visibleApps"] == 5
    assert hidden["trayCollapsed"] is False
    assert hidden["hideInactiveStatus"] is False
    assert hidden["dateCompact"] is False

    tight = out["950"]
    assert tight["music"] == "hidden"
    assert tight["trayCollapsed"] is True
    assert tight["hideInactiveStatus"] is True
    assert tight["dateCompact"] is True
    # Aun así la tira de apps conserva su sitio entero.
    assert tight["centerLength"] == 200
    assert tight["visibleApps"] == 5
    assert not tight["overflow"]


def test_tray_collapses_before_hiding_status_icons() -> None:
    # Lado derecho: expandida 266, plegada 198, plegada+inactivos 134.
    # Con 220 de capacidad por lado, primero basta con plegar la bandeja.
    input_tray = {
        **BASE,
        "length": 748,
        "workspaces": 20,
        "clockFull": 60,
    }
    # Con 160 por lado, tras plegar la bandeja aún falta ocultar inactivos.
    input_status = {**input_tray, "length": 628}
    out = run_js({"tray": input_tray, "status": input_status})

    tray = out["tray"]
    assert tray["trayCollapsed"] is True
    assert tray["hideInactiveStatus"] is False
    assert tray["dateCompact"] is False
    assert tray["leftLength"] <= tray["sideCapacity"]
    assert tray["rightLength"] <= tray["sideCapacity"]

    status = out["status"]
    assert status["trayCollapsed"] is True
    assert status["hideInactiveStatus"] is True
    assert status["dateCompact"] is False
    assert status["rightLength"] <= status["sideCapacity"]


def test_center_strip_shrinks_icons_before_breaking_into_overflow() -> None:
    """Plan de contingencia: 36 -> 32 -> 28 antes de esconder apps; el
    «⋯» sólo aparece cuando ni al tamaño mínimo caben todas.
    """
    out = run_js({
        str(length): {**BASE, "length": length}
        for length in (800, 760, 700)
    })

    at800 = out["800"]
    assert at800["music"] == "hidden"
    assert at800["trayCollapsed"] is True
    assert at800["hideInactiveStatus"] is True
    assert at800["dateCompact"] is True
    # A 32 px las cinco apps caben enteras: sin desbordamiento.
    assert at800["overflow"] is False
    assert at800["visibleApps"] == 5
    assert at800["itemSize"] == 32
    assert at800["centerLength"] == 176
    assert at800["leftLength"] <= at800["sideCapacity"] + 0.5
    assert at800["rightLength"] <= at800["sideCapacity"] + 0.5

    at760 = out["760"]
    # A 28 px también caben las cinco, justo en el hueco.
    assert at760["overflow"] is False
    assert at760["visibleApps"] == 5
    assert at760["itemSize"] == 28
    assert at760["centerLength"] == 152

    at700 = out["700"]
    # Ni al mínimo: dos visibles y el resto al «⋯».
    assert at700["overflow"] is True
    assert at700["visibleApps"] == 2
    assert at700["hiddenApps"] == 3
    assert at700["itemSize"] == 28
    assert at700["centerLength"] == 90
    assert at700["leftLength"] <= at700["sideCapacity"] + 0.5


def test_max_visible_apps_caps_the_strip_even_when_more_would_fit() -> None:
    out = run_js({
        "capped": {**BASE, "length": 1500, "centerCount": 13,
                   "maxVisible": 8},
        "auto": {**BASE, "length": 1500, "centerCount": 13,
                 "maxVisible": 0},
    })

    capped = out["capped"]
    assert capped["visibleApps"] == 8
    assert capped["hiddenApps"] == 5
    assert capped["overflow"] is True
    # Con tope no hace falta encoger: se queda el tamaño completo.
    assert capped["itemSize"] == 36

    auto = out["auto"]
    assert auto["visibleApps"] == 13
    assert auto["overflow"] is False


def test_without_track_music_reserves_no_space() -> None:
    out = run_js({
        "noTrack": {**BASE, "length": 1500, "hasTrack": False},
        "noApps": {**BASE, "length": 1500, "centerCount": 0},
        "noTray": {**BASE, "length": 1500, "trayCount": 0},
    })

    no_track = out["noTrack"]
    assert no_track["music"] == "hidden"
    full_with_track = out["noTrack"]["leftLength"]
    ref = run_js({"ref": {**BASE, "length": 1500}})["ref"]
    assert ref["music"] == "complete"
    assert full_with_track < ref["leftLength"]

    no_apps = out["noApps"]
    assert no_apps["centerLength"] == 0
    assert no_apps["visibleApps"] == 0
    assert no_apps["overflow"] is False

    no_tray = out["noTray"]
    assert no_tray["trayCollapsed"] is False
    assert no_tray["rightLength"] == 156


def test_high_resolution_expands_the_strip_toward_the_emptier_side() -> None:
    """En pantallas grandes la tira crece más allá del centro geométrico
    aprovechando el lado que menos ocupa; en pequeñas, reparto simétrico.
    """
    out = run_js({
        "expanded": {**BASE, "length": 800, "centerCount": 13,
                     "expandCenter": True},
        "symmetric": {**BASE, "length": 800, "centerCount": 13,
                      "expandCenter": False},
    })

    expanded = out["expanded"]
    symmetric = out["symmetric"]
    assert expanded["visibleApps"] == 9
    assert symmetric["visibleApps"] == 5
    # La tira se desplaza hacia el lado con menos ocupación sin pisar
    # ningún grupo: cada lateral conserva su mínimo.
    assert expanded["centerOffset"] > 400
    assert expanded["leftLength"] <= expanded["leftCapacity"] + 0.5
    assert expanded["rightLength"] <= expanded["rightCapacity"] + 0.5
