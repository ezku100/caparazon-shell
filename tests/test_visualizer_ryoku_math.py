"""Lógica pura del visualizador portado de Ryoku, ejecutada con node.

Cubre spectrum.js, place.js, aura.js (los tres adaptados de Ryoku, GPL-3.0) y
las utilidades propias de Caparazón color.js y viz.js (catálogo de 16 estilos,
límites, caja de colocación y bordes de aura).
"""

from __future__ import annotations

import functools
import json
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
LIB = REPOSITORY_ROOT / "modules" / "music" / "visualizer" / "lib"


def _node() -> str:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    return node


SCRIPT = r"""
"use strict";
const paths = JSON.parse(process.argv[1]);
const Spectrum = require(paths.spectrum);
const Place = require(paths.place);
const Aura = require(paths.aura);
const Color = require(paths.color);
const Viz = require(paths.viz);

const m90 = Place.boxMatrix(90, 0, 0, 100, 50);
const tilted = Place.boxMatrix(0, 35, -20, 200, 120);
const corners = [[0, 0], [200, 0], [0, 120], [200, 120]]
    .map(([x, y]) => Place.project(tilted, x, y));

const out = {
    spectrum: {
        srcIndexPlain: Spectrum.srcIndex(3, 8, false),
        srcMirror: [0, 1, 2, 3, 4, 5, 6, 7].map(i => Spectrum.srcIndex(i, 8, true)),
        easeUp: Spectrum.ease(0, 1, 0.1, 0.05, 0.5),
        easeDown: Spectrum.ease(1, 0, 0.1, 0.05, 0.5),
        spanCenter: Spectrum.spanBounds("center", 0.5),
        spanStart: Spectrum.spanBounds("start", 0.25),
        spanEnd: Spectrum.spanBounds("end", 0.25),
        resample: Spectrum.resample([0, 1], 3),
        downsample: Spectrum.resample([0, 1, 1, 0], 2),
        scopeMap: [Spectrum.scopeMap(-1), Spectrum.scopeMap(0), Spectrum.scopeMap(1)],
        bytes: Spectrum.levelsFromBytes([0, 255, 128]),
    },
    place: {
        flatLen: Place.flat(m90).length,
        center: Place.project(m90, 50, 25),
        rotated: Place.project(m90, 0, 0),
        tiltFinite: Place.flat(tilted).every(v => Number.isFinite(v)),
        tiltCorners: corners,
        wrap: [Place.wrap(-30), Place.wrap(390), Place.wrap(180)],
        shortest: Place.shortestTurn(350, 10),
    },
    aura: {
        bassLow: Aura.profileWeight("bass", 0.0),
        bassHigh: Aura.profileWeight("bass", 1.0),
        trebleLow: Aura.profileWeight("treble", 0.0),
        trebleHigh: Aura.profileWeight("treble", 1.0),
        vocalMid: Aura.profileWeight("vocal", 0.46),
        vocalEdge: Aura.profileWeight("vocal", 0.0),
        smileEdge: Aura.profileWeight("smile", 0.0),
        smileMid: Aura.profileWeight("smile", 0.5),
        flat: Aura.profileWeight("flat", 0.37),
        profileFlat: Aura.applyProfile([0.2, 0.8], "flat", 1),
        profileBass: Aura.applyProfile([0.5, 0.5], "bass", 1),
        sectors: Aura.sectors([1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0]),
        sectorsEmpty: Aura.sectors([]),
        frame: Aura.frame([0.1, 0.2, 0.5, 0.8, 0.9, 0.7, 0.6, 0.5, 0.4, 0.3, 0.2, 0.1]),
        followUp: Aura.follow(0, 1, 0.1, 20, 4),
        followDown: Aura.follow(1, 0, 0.1, 20, 4),
    },
    color: {
        three: Color.normalizeHex("#abc"),
        six: Color.normalizeHex("A1B2C3"),
        invalid: Color.normalizeHex("nope"),
        parsed: Color.parseHex("#ff8000"),
        mixed: Color.mix({ r: 0, g: 0, b: 0 }, { r: 1, g: 1, b: 1 }, 0.25),
        lighter: Color.lighter({ r: 0.4, g: 0.3, b: 0.2 }, 1.5),
        darker: Color.darker({ r: 0.4, g: 0.3, b: 0.2 }, 1.25),
        walk: Color.walk({ r: 0.3, g: 0.25, b: 0.2 }, 8, 0.36),
        ramp: Color.rampFromTwo({ r: 0, g: 0, b: 0 }, { r: 1, g: 0, b: 0 }, 8),
        triad: Color.triadFromBase({ r: 0.5, g: 0.4, b: 0.3 }),
        hex: Color.hexOf({ r: 1, g: 0, b: 0 }),
    },
    viz: {
        keys: Viz.knownStyles,
        labelsOk: Viz.styles.every(s => s.label && s.note && s.kind),
        aliases: [Viz.normalizeStyle("waves"), Viz.normalizeStyle("solid"),
                  Viz.normalizeStyle("circle"), Viz.normalizeStyle("nope")],
        polar: [Viz.isPolar("radial"), Viz.isPolar("bars"), Viz.isAura("aura")],
        shapeApplies: [Viz.shapeApplies("bars"), Viz.shapeApplies("orb"),
                       Viz.shapeApplies("aura")],
        growApplies: [Viz.growApplies("curtain"), Viz.growApplies("frame")],
        reflection: [Viz.reflectionApplies("bars", "up"),
                     Viz.reflectionApplies("bars", "down")],
        peaks: [Viz.peaksApply("bars"), Viz.peaksApply("wave")],
        mirror: [Viz.mirrorApplies("bars"), Viz.mirrorApplies("frame"),
                 Viz.mirrorApplies("orb")],
        barsClamp: [Viz.clampBars("petals", 1), Viz.clampBars("bars", 1),
                    Viz.clampBars("bars", 999)],
        clamps: [Viz.clampSegments(1), Viz.clampSegments(99),
                 Viz.clampGain(0.1), Viz.clampGain(9),
                 Viz.clampSmoothing(-1), Viz.clampSpin(-90),
                 Viz.clampTilt(60), Viz.clampAngle(-30),
                 Viz.clampDepth(1), Viz.clampDepth(999)],
        fitInside: Viz.fitBox(0.9, 0.9, 0.4, 0.2, 0, 16 / 9, 0),
        fitOverhang: Viz.fitBox(0.9, 0.9, 0.4, 0.2, 0, 1, 0.5),
        edgesParse: Viz.edgesFromString("left,top,bogus"),
        edgesString: Viz.edgesToString(["left", "right", "top"]),
        edgeToggleAdd: Viz.toggleEdge("left,right", "top"),
        edgeToggleLast: Viz.toggleEdge("left,right", "left"),
        edgeToggleReset: Viz.toggleEdge("right", "right"),
        fps: Viz.fpsValues,
        edgesOrder: Viz.EDGE_ORDER,
    },
};
process.stdout.write(JSON.stringify(out));
"""


@functools.lru_cache(maxsize=1)
def _payload() -> dict:
    paths = {
        "spectrum": str(LIB / "spectrum.js"),
        "place": str(LIB / "place.js"),
        "aura": str(LIB / "aura.js"),
        "color": str(LIB / "color.js"),
        "viz": str(LIB / "viz.js"),
    }
    result = subprocess.run(  # noqa: S603
        [_node(), "-e", SCRIPT, json.dumps(paths)],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def test_spectrum_math_matches_the_ported_contract() -> None:
    data = _payload()["spectrum"]
    assert data["srcIndexPlain"] == 3
    assert data["srcMirror"] == [4, 3, 2, 1, 0, 1, 2, 3]
    # Ataque más rápido que caída para el mismo dt.
    assert data["easeUp"] > 1 - data["easeDown"]
    assert data["spanStart"] == {"lo": 0.0, "hi": 0.25}
    assert data["spanEnd"] == {"lo": 0.75, "hi": 1.0}
    assert data["spanCenter"] == {"lo": 0.25, "hi": 0.75}
    assert data["resample"] == pytest.approx([0, 0.5, 1])
    assert data["downsample"] == pytest.approx([0.5, 0.5])
    assert data["scopeMap"] == [0, 0.5, 1]
    assert data["bytes"]["levels"] == pytest.approx([0, 1, 128 / 255])
    assert data["bytes"]["peak"] == pytest.approx(1)


def test_place_math_turns_and_fits_the_box() -> None:
    place = _payload()["place"]
    assert place["flatLen"] == 16
    assert place["center"] == pytest.approx({"x": 50, "y": 25}, abs=1e-6)
    # Giro de 90° en sentido horario en pantalla (y hacia abajo).
    assert place["rotated"] == pytest.approx({"x": 75, "y": -25}, abs=1e-6)
    assert place["tiltFinite"]
    for corner in place["tiltCorners"]:
        assert -0.5 <= corner["x"] <= 200.5
        assert -0.5 <= corner["y"] <= 120.5
    assert place["wrap"] == [330, 30, 180]
    assert place["shortest"] == 20


def test_aura_math_profiles_sectors_and_follow() -> None:
    aura = _payload()["aura"]
    assert aura["bassLow"] > aura["bassHigh"]
    assert aura["trebleHigh"] > aura["trebleLow"]
    assert aura["vocalMid"] > aura["vocalEdge"]
    assert aura["smileEdge"] > aura["smileMid"]
    assert aura["flat"] == 1
    assert aura["profileFlat"] == [0.2, 0.8]
    assert aura["profileBass"][0] > aura["profileBass"][1]
    sectors = aura["sectors"]
    assert len(sectors) == 12
    assert all(0 <= v <= 1 for v in sectors)
    assert aura["sectorsEmpty"] == [0] * 12
    frame = aura["frame"]
    assert len(frame["levels"]) == 12
    assert 0 <= frame["energy"] <= 1
    assert 0 <= frame["max"] <= 1
    assert aura["followUp"] > aura["followDown"]


def test_color_math_normalizes_mixes_and_walks() -> None:
    color = _payload()["color"]
    assert color["three"] == "#aabbcc"
    assert color["six"] == "#a1b2c3"
    assert color["invalid"] == ""
    assert color["parsed"] == pytest.approx(
        {"r": 1, "g": 128 / 255, "b": 0, "a": 1})
    assert color["mixed"] == pytest.approx(
        {"r": 0.25, "g": 0.25, "b": 0.25, "a": 1})
    assert color["lighter"] == pytest.approx(
        {"r": 0.6, "g": 0.45, "b": 0.3, "a": 1})
    assert color["darker"] == pytest.approx(
        {"r": 0.32, "g": 0.24, "b": 0.16, "a": 1})
    walk = color["walk"]
    assert len(walk) == 8
    assert sum(walk[0].values()) < sum(walk[-1].values())
    assert color["ramp"][0]["r"] == 0 and color["ramp"][-1]["r"] == 1
    assert len(color["triad"]) == 3
    assert sum(color["triad"][0].values()) < sum(color["triad"][2].values())
    assert color["hex"] == "#ff0000"


def test_viz_catalog_and_rules_cover_all_16_styles() -> None:
    viz = _payload()["viz"]
    expected = ["bars", "split", "dots", "segments", "wave", "ribbon",
                "curtain", "line", "helix", "sparks", "frame", "radial",
                "orb", "spiral", "petals", "aura"]
    assert viz["keys"] == expected
    assert viz["labelsOk"]
    assert viz["aliases"] == ["wave", "bars", "orb", "bars"]
    assert viz["polar"] == [True, False, True]
    assert viz["shapeApplies"] == [True, False, False]
    assert viz["growApplies"] == [True, False]
    assert viz["reflection"] == [True, False]
    assert viz["peaks"] == [True, False]
    assert viz["mirror"] == [True, False, False]
    assert viz["barsClamp"] == [4, 16, 128]
    assert viz["clamps"] == [3, 24, 0.5, 2, 0, -30, 35, 330, 24, 600]
    inside = viz["fitInside"]
    assert inside["w"] == pytest.approx(0.4)
    assert inside["h"] == pytest.approx(0.2)
    assert inside["x"] + inside["w"] <= 1.0 + 1e-9
    assert inside["y"] + inside["h"] <= 1.0 + 1e-9
    overhang = viz["fitOverhang"]
    assert overhang["x"] + overhang["w"] > 1.0  # permite asomar a propósito
    assert viz["edgesParse"] == ["top", "left"]
    assert viz["edgesString"] == "top,right,left"
    assert viz["edgeToggleAdd"] == "top,right,left"
    assert viz["edgeToggleLast"] == "right"
    assert viz["edgeToggleReset"] == "right,left"
    assert viz["fps"] == [30, 45, 60]
    assert viz["edgesOrder"] == ["top", "right", "bottom", "left"]
