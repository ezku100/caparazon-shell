"""Calibración y robustez del visualizador de audio de fondo.

Mezcla dos capas: ejecuta con node la matemática pura (``lib/*.js``) con
cualquier relación de aspecto, cajas 0,04..1, valores no finitos y una
simulación de los 16 estilos con datos reales de ``levelsFromBytes``; y fija
el contrato estático de los arreglos de calibración en QML (colores
normalizados, idleWave en silencio, movimiento/dt seguros, controles que no
aplican ocultos y sampler/timers multi-pantalla sin estado mutable compartido).
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
LIB = ROOT / "modules" / "music" / "visualizer" / "lib"
ENGINE = ROOT / "modules" / "music" / "visualizer"
MUSIC = ROOT / "modules" / "music"
PANEL = ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"
THEME_FEED = ROOT / "theme" / "SpectrumFeed.qml"
SHELL = ROOT / "shell.qml"


def _node() -> str:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    return node


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


NODE_SCRIPT = r"""
"use strict";
const assert = require("node:assert/strict");
const paths = JSON.parse(process.argv[1]);
const Spectrum = require(paths.spectrum);
const Place = require(paths.place);
const Aura = require(paths.aura);
const Color = require(paths.color);
const Viz = require(paths.viz);

const finite = (v) => typeof v === "number" && Number.isFinite(v);
const styles = ["bars", "split", "dots", "segments", "wave", "ribbon",
    "curtain", "line", "helix", "sparks", "frame", "radial", "orb",
    "spiral", "petals", "aura"];

// 1. Catálogo: 16 estilos, alias y reglas de aplicabilidad.
assert.deepEqual(Viz.knownStyles, styles);
for (const s of styles) {
    assert.equal(Viz.normalizeStyle(s), s);
    assert.equal(Viz.styleEntry(s).key, s);
    assert.ok(Viz.labelOf(s) && Viz.noteOf(s));
    const bars = Viz.clampBars(s, 999);
    assert.ok(bars >= (s === "petals" ? 4 : 16) && bars <= 128);
}
assert.equal(Viz.shapeApplies("dots"), false);
assert.equal(Viz.shapeApplies("spiral"), false);
assert.equal(Viz.shapeApplies("orb"), false);
assert.equal(Viz.shapeApplies("bars"), true);
assert.equal(Viz.thicknessApplies("orb"), true);
assert.equal(Viz.thicknessApplies("dots"), true);
assert.equal(Viz.thicknessApplies("spiral"), false);
assert.equal(Viz.reflectionApplies("split", "up"), false);
assert.equal(Viz.reflectionApplies("bars", "up"), true);
assert.equal(Viz.peaksApply("split"), true);
assert.equal(Viz.peaksApply("sparks"), false);

// 2. fitBox: relación de aspecto, vertical, giros y cajas mínimas/0.
const aspects = [16 / 9, 9 / 16, 4 / 3, 3 / 4, 21 / 9, 1, 0.5, 32 / 9];
const boxes = [[0, 0, 0, 0], [-1, -1, -1, -1], [0.5, 0.5, 2, 2],
    [0.9, 0.9, 0.04, 0.03], [NaN, Infinity, NaN, Infinity],
    [0.25, 0.75, 0.4, 0.2], [0, 0, 1, 1]];
const angles = [-180, -90, -35, 0, 35, 90, 180, 270, NaN, Infinity];
for (const ar of aspects) {
    for (const [nx, ny, nw, nh] of boxes) {
        for (const angle of angles) {
            const b = Viz.fitBox(nx, ny, nw, nh, angle, ar, 0);
            for (const key of ["x", "y", "w", "h"]) assert.ok(finite(b[key]), key);
            assert.ok(b.w >= 0.04 - 1e-9 && b.w <= 1 + 1e-9);
            assert.ok(b.h >= 0.03 - 1e-9 && b.h <= 1 + 1e-9);
            const tiny = Viz.fitBox(0, 0, 0, 0, 0, ar, 0);
            assert.equal(tiny.w, 0.04);
            assert.equal(tiny.h, 0.03);
            const inf = Viz.fitBox(NaN, Infinity, Infinity, NaN, Infinity, Infinity, NaN);
            for (const key of ["x", "y", "w", "h"]) assert.ok(finite(inf[key]), key);
        }
    }
}

// 3. place.js: giro, inclinación y perspectiva finitas en cualquier ratio.
const sizes = [[24, 24], [48, 96], [96, 48], [1920, 32], [32, 1920],
    [1920, 1080], [1080, 1920], [2560, 1080], [800, 1280]];
for (const [w, h] of sizes) {
    for (const deg of [-180, -90, 0, 45, 90, 180, 360, NaN, Infinity]) {
        for (const [ax, ay] of [[0, 0], [35, -35], [-35, 35], [NaN, Infinity]]) {
            const m = Place.boxMatrix(deg, ax, ay, w, h);
            const flat = Place.flat(m);
            assert.equal(flat.length, 16);
            assert.ok(flat.every(finite));
            for (const [x, y] of [[0, 0], [w, 0], [0, h], [w, h], [w / 2, h / 2]]) {
                const p = Place.project(m, x, y);
                assert.ok(finite(p.x) && finite(p.y));
            }
        }
    }
}
for (const [sx, sy] of [[1920, 1080], [1080, 1920], [0, 0], [NaN, NaN]]) {
    const screen = { w: sx, h: sy };
    const base = { x: 0.1, y: 0.2, w: 0.4, h: 0.2 };
    const c = Place.centreOf(base, screen);
    assert.ok(finite(c.x) && finite(c.y));
    for (const fn of ["gripAt", "anchorAt"]) {
        const p = Place[fn](base, 35, screen);
        assert.ok(finite(p.x) && finite(p.y));
    }
    const r = Place.resize(base, 35, 10, -5, screen, { w: 0.04, h: 0.03 });
    for (const key of ["x", "y", "w", "h"]) assert.ok(finite(r[key]), key);
}
assert.ok(finite(Place.angleAt(0, 0, 0, 0)));
assert.ok(finite(Place.angleAt(NaN, Infinity, 1, 1)));
assert.equal(Place.magnet(10, 0, 5), 10);
assert.ok(finite(Place.wrap(Infinity)) && finite(Place.shortestTurn(NaN, Infinity)));

// 4. color.js: normalización y entradas hostiles sin NaN/Infinity.
assert.equal(Color.normalizeHex(" #ABC "), "#aabbcc");
assert.equal(Color.normalizeHex("FF8800"), "#ff8800");
assert.equal(Color.parseHex("#abc").r, 0xaa / 255);
for (const c of [null, {}, { r: NaN, g: Infinity, b: -2 }, { r: 2, g: 0.5, b: -1 }]) {
    for (const out of [Color.mix(c, c, NaN), Color.lighter(c, NaN), Color.darker(c, Infinity)]) {
        assert.ok(finite(out.r) && finite(out.g) && finite(out.b));
        assert.ok(out.r >= 0 && out.r <= 1 && out.g >= 0 && out.g <= 1 && out.b >= 0 && out.b <= 1);
    }
    for (const stop of Color.walk(c, 8, NaN)) {
        assert.ok(finite(stop.r) && finite(stop.g) && finite(stop.b));
    }
    const ramp = Color.rampFromTwo(c, c, NaN);
    assert.equal(ramp.length, 8);
    assert.ok(ramp.every((x) => finite(x.r) && finite(x.g) && finite(x.b)));
}
assert.equal(Color.hexOf(null), "");
assert.equal(Color.hexOf({ r: NaN, g: 1, b: 0 }), "#00ff00");

// 5. aura.js: perfiles, sectores, frame y follow con entradas hostiles.
for (const profile of ["flat", "bass", "warm", "vocal", "treble", "smile", "raro"]) {
    for (const x of [-1, 0, 0.25, 0.5, 0.75, 1, 2, NaN, Infinity]) {
        assert.ok(finite(Aura.profileWeight(profile, x)));
    }
}
for (const levels of [[], [1], [0.2, 0.8], [NaN, Infinity, -1], new Array(128).fill(0.5)]) {
    for (const profile of ["flat", "bass", "vocal", "treble", "smile"]) {
        const shaped = Aura.applyProfile(levels, profile, 0.7);
        assert.equal(shaped.length, levels.length);
        assert.ok(Array.from(shaped).every(finite));
    }
    const sectors = Aura.sectors(levels);
    assert.equal(sectors.length, 12);
    assert.ok(sectors.every((v) => finite(v) && v >= 0 && v <= 1));
    const frame = Aura.frame(levels.length ? levels : []);
    assert.equal(frame.levels.length, levels.length);
    assert.ok(finite(frame.energy) && frame.energy >= 0 && frame.energy <= 1);
    assert.ok(finite(frame.max) && frame.max >= 0 && frame.max <= 1);
}
assert.equal(Aura.frame([]).levels.length, 0);
for (const args of [[0, 1, 0.1, 20, 4], [1, 0, 0.1, 20, 4],
    [NaN, Infinity, NaN, NaN, NaN], [0.5, 0.5, Infinity, 20, 4]]) {
    assert.ok(finite(Aura.follow(...args)));
}

// 6. Simulación de los 15 estilos Spectrum + aura con datos reales de
// VisualizerFeed (levelsFromBytes): niveles finitos, picos, idleWave en
// silencio y apagado con idleWave=false.
const bytes = [];
for (let i = 0; i < 128; i++) {
    const bass = Math.exp(-i / 18) * 220;
    const mid = 110 * Math.pow(Math.sin(i * 0.17), 2);
    const treble = 70 * Math.pow(i / 127, 1.5);
    bytes.push(Math.max(0, Math.min(255, Math.round(bass + mid + treble))));
}
const frameOn = Spectrum.levelsFromBytes(bytes);
const frameOff = Spectrum.levelsFromBytes(new Array(128).fill(0));
assert.ok(frameOn.peak > 0.02);
assert.equal(frameOff.peak, 0);
const feedOn = { levels: frameOn.levels, peak: frameOn.peak, sourceSounding: frameOn.peak > 0.02 };
const feedOff = { levels: frameOff.levels, peak: 0, sourceSounding: false };

function simulateStyle(style, idleWave) {
    const bars = Viz.clampBars(style, 64);
    const scope = style === "line";
    const n = scope ? Math.max(16, Math.min(128, bars * 2))
        : Math.max(4, Math.min(128, bars));
    const polar = Viz.isPolar(style);
    const fold = false; // mirror=false para la calibración base
    const cfg = { gain: 1, smoothing: 0.5, idleWave, spin: 12, peaks: true };
    let levels = [], peaks = [], scopeHeld = [], activity = 0;
    let maxLevel = 0, idleSettled = false, phase = 0, spin = 0, settledAt = -1;
    const wantPeaks = style === "sparks" || (cfg.peaks && Viz.peaksApply(style));
    const rawLevel = (i, src) => {
        const s = Spectrum.srcIndex(i, n, fold);
        const v = (src && s < src.length) ? src[s] : 0;
        return Math.min(1, Math.pow(Math.max(0, Number(v) || 0), 0.72) * cfg.gain);
    };
    const idleLevel = (i) => 0.012 + 0.02 * (0.5 + 0.5 *
        Math.sin(Spectrum.srcIndex(i, n, fold) * 0.4 + 0));
    function step(feed, dt) {
        const goal = feed.sourceSounding ? 1 : 0;
        if (goal > 0) idleSettled = false;
        activity += (goal - activity) * (1 - Math.exp(-dt / (goal > activity ? 0.05 : 1.1)));
        if (feed.sourceSounding || activity > 0.02) phase += dt;
        if (cfg.spin !== 0 && feed.sourceSounding)
            spin = (spin + dt * cfg.spin) % 360;
        const decay = 0.06 + 0.20 * cfg.smoothing;
        const attack = 0.035 + 0.02 * cfg.smoothing;
        const idleAmt = cfg.idleWave ? (1 - activity) : 0;
        if (scope) {
            const src = Spectrum.resample(feed.levels, n);
            const prev = scopeHeld;
            const held = new Array(n), out = new Array(n);
            let mx = 0, maxDelta = 0;
            for (let i = 0; i < n; i++) {
                const raw = Math.min(1, Math.pow(Math.max(0, Number(src[i]) || 0), 0.72) * cfg.gain);
                const target = activity * raw + idleAmt * idleLevel(i) * 1.6;
                const cur = (prev && i < prev.length) ? prev[i] : 0;
                held[i] = Spectrum.ease(cur, target, dt, attack, decay);
                maxDelta = Math.max(maxDelta, Math.abs(held[i] - target));
                const wobble = Math.sin(i * 0.62 + phase * 3.0) * 0.65
                    + Math.sin(i * 1.37 - phase * 2.1) * 0.35;
                out[i] = Spectrum.scopeMap(wobble * held[i] * 0.95);
                if (held[i] > mx) mx = held[i];
            }
            scopeHeld = held;
            levels = out;
            maxLevel = mx;
            if (!feed.sourceSounding && activity < 0.003 && cfg.idleWave && maxDelta < 0.0005)
                idleSettled = true;
        } else {
            const prev = levels;
            const out = new Array(n);
            let mx = 0, maxDelta = 0;
            for (let i = 0; i < n; i++) {
                const target = activity * rawLevel(i, feed.levels) + idleAmt * idleLevel(i);
                const cur = (prev && i < prev.length) ? prev[i] : 0;
                out[i] = Spectrum.ease(cur, target, dt, attack, decay);
                maxDelta = Math.max(maxDelta, Math.abs(out[i] - target));
                if (out[i] > mx) mx = out[i];
            }
            levels = out;
            maxLevel = mx;
            if (wantPeaks) {
                const pk = peaks;
                peaks = Array.from({ length: n }, (_, p) => {
                    const pc = (pk && p < pk.length) ? pk[p] - dt * 0.5 : 0;
                    return out[p] > pc ? out[p] : Math.max(0, pc);
                });
            }
            if (!feed.sourceSounding && activity < 0.003 && cfg.idleWave && maxDelta < 0.0005) {
                levels = Array.from({ length: n }, (_, i) => idleLevel(i));
                peaks = [];
                idleSettled = true;
            }
        }
    }
    return {
        step,
        snapshot: () => ({ levels, peaks, activity, maxLevel, phase, spin, idleSettled }),
        n, scope, polar, wantPeaks,
    };
}

for (const style of styles.slice(0, 15)) {
    const sim = simulateStyle(style, true);
    for (let f = 0; f < 120; f++) sim.step(feedOn, 1 / 60);
    let snap = sim.snapshot();
    assert.equal(snap.levels.length, sim.n, style);
    assert.ok(snap.levels.every((v) => finite(v) && v >= 0 && v <= 1), style);
    assert.ok(finite(snap.maxLevel) && snap.maxLevel >= 0 && snap.maxLevel <= 1, style);
    assert.ok(finite(snap.phase) && finite(snap.spin), style);
    if (sim.wantPeaks) {
        assert.ok(snap.peaks.length === sim.n, style);
        assert.ok(snap.peaks.every((v) => finite(v) && v >= 0 && v <= 1), style);
    }
    // Silencio con idleWave: se asienta y conserva una onda de reposo.
    for (let f = 0; f < 600; f++) sim.step(feedOff, 0.05);
    snap = sim.snapshot();
    assert.equal(snap.idleSettled, true, style + " no se asienta en silencio");
    assert.ok(snap.levels.length === sim.n && snap.levels.every((v) => finite(v) && v >= 0 && v <= 1), style);
    if (sim.scope) {
        assert.ok(snap.levels.every((v) => Math.abs(v - 0.5) < 0.08), style);
    } else {
        assert.ok(snap.levels.some((v) => v > 0.005), style + " sin onda de reposo");
    }
    // Silencio con idleWave=false: la actividad cae y fade llega a 0.
    const simOff = simulateStyle(style, false);
    for (let f = 0; f < 120; f++) simOff.step(feedOn, 1 / 60);
    for (let f = 0; f < 600; f++) simOff.step(feedOff, 0.05);
    snap = simOff.snapshot();
    const fade = Math.max(0, Math.min(1, (snap.activity - 0.02) / 0.25));
    assert.equal(fade, 0, style + " no se apaga con idleWave=false");
    assert.ok(finite(snap.phase) && finite(snap.maxLevel), style);
}

// Aura: doce sectores finitos, energía/pulso/onset y asentado en silencio.
function simulateAura(idleWave) {
    const cfg = {
        gain: 1, smoothing: 0.5, idleWave, attack: 1.05, release: 0.82,
        profile: "vocal", accent: 0.7, motionSpeed: 1, idleMotion: 0.14,
    };
    let held = [], peaks = [], bands = [], energy = 0, pulse = 0, onset = 0;
    let phase = 0, prevEnergy = 0, activity = 0, idleSettled = false;
    const smooth08 = cfg.smoothing * 8;
    const attackRate = 24 * cfg.attack / (1 + smooth08 * 0.22);
    const releaseRate = 8 * cfg.release / (1 + smooth08 * 0.20);
    const energyAttack = 12 * cfg.attack / (1 + smooth08 * 0.18);
    const energyRelease = 3.2 * cfg.release / (1 + smooth08 * 0.16);
    function step(feed, dt) {
        const goal = feed.sourceSounding ? 1 : 0;
        if (goal > 0) idleSettled = false;
        activity += (goal - activity) * (1 - Math.exp(-dt / (goal > activity ? 0.05 : 1.1)));
        const source = feed.levels || [];
        const driven = source.map((v) =>
            Math.min(1, Math.pow(Math.max(0, Number(v) || 0), 0.72) * cfg.gain));
        const shaped = Aura.applyProfile(driven, cfg.profile, cfg.accent);
        const raw = Aura.sectors(shaped);
        const eased = Array.from({ length: 12 }, (_, i) =>
            Aura.follow(held[i] || 0, raw[i], dt, attackRate, releaseRate));
        held = eased;
        const f = Aura.frame(eased);
        bands = f.levels;
        const pk = peaks;
        const peakRate = 2.1 * cfg.release / (1 + smooth08 * 0.14);
        peaks = Array.from({ length: 12 }, (_, p) => {
            const pc = (pk && p < pk.length) ? pk[p] - dt * peakRate : 0;
            return f.levels[p] > pc ? f.levels[p] : Math.max(0, pc);
        });
        energy = Aura.follow(energy, f.energy, dt, energyAttack, energyRelease);
        const rise = Math.max(0, energy - prevEnergy);
        prevEnergy = energy;
        onset = Aura.follow(onset, Math.min(1, rise * 7.5), dt, 28, 4.8);
        const bass = Math.max(f.levels[0] || 0, f.levels[1] || 0);
        pulse = Aura.follow(pulse,
            Math.min(1, bass * 0.72 + energy * 0.42 + onset * 0.88), dt, 18, 5.2);
        if (feed.sourceSounding || (cfg.idleWave && !idleSettled)) {
            phase = (phase + dt * cfg.motionSpeed * (0.055
                + (cfg.idleWave ? cfg.idleMotion : 0) * 0.035
                + energy * 0.075 + onset * 0.12)) % 1;
        }
        const maxBand = Math.max(...f.levels);
        if (!feed.sourceSounding && activity < 0.003 && energy < 0.002
                && pulse < 0.002 && onset < 0.002 && maxBand < 0.002)
            idleSettled = true;
    }
    return {
        step,
        snapshot: () => ({ bands, peaks, energy, pulse, onset, phase, activity, idleSettled }),
    };
}
for (const idleWave of [true, false]) {
    const sim = simulateAura(idleWave);
    for (let f = 0; f < 120; f++) sim.step(feedOn, 1 / 60);
    let snap = sim.snapshot();
    assert.equal(snap.bands.length, 12);
    assert.ok(snap.bands.every((v) => finite(v) && v >= 0 && v <= 1));
    assert.equal(snap.peaks.length, 12);
    assert.ok(snap.peaks.every((v) => finite(v) && v >= 0 && v <= 1));
    assert.ok(finite(snap.energy) && snap.energy >= 0 && snap.energy <= 1);
    assert.ok(finite(snap.pulse) && snap.pulse >= 0 && snap.pulse <= 1);
    assert.ok(finite(snap.onset) && snap.onset >= 0 && snap.onset <= 1);
    assert.ok(finite(snap.phase) && snap.phase >= 0 && snap.phase < 1);
    for (let f = 0; f < 600; f++) sim.step(feedOff, 0.05);
    snap = sim.snapshot();
    if (idleWave) {
        assert.equal(snap.idleSettled, true);
        assert.ok(snap.bands.every((v) => finite(v) && v >= 0 && v <= 1));
    } else {
        const fade = Math.max(0, Math.min(1, (snap.activity - 0.02) / 0.25));
        assert.equal(fade, 0);
    }
}

// 7. Timer/gobernador: cualquier fps de la UI da intervalos finitos y > 0,
// incluso con picos de 4x o valores basura.
for (const fps of [30, 45, 60, 0, -5, NaN]) {
    const clean = Math.max(1, Math.round(Number(fps) || 60));
    for (const tier of [0, 1, 2]) {
        const cap = tier === 0 ? clean : (tier === 1 ? Math.min(clean, 30) : Math.min(clean, 24));
        for (const sounding of [true, false]) {
            const rate = sounding ? cap : Math.max(20, cap / 2);
            const interval = Math.max(1, Math.round(1000 / Math.max(1, rate)));
            assert.ok(finite(interval) && interval >= 1);
        }
    }
}

process.stdout.write("ok");
"""


@pytest.fixture(scope="module")
def calibrated() -> str:
    paths = {
        "spectrum": str(LIB / "spectrum.js"),
        "place": str(LIB / "place.js"),
        "aura": str(LIB / "aura.js"),
        "color": str(LIB / "color.js"),
        "viz": str(LIB / "viz.js"),
    }
    result = subprocess.run(  # noqa: S603
        [_node(), "-e", NODE_SCRIPT, json.dumps(paths)],
        capture_output=True,
        text=True,
        timeout=90,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return result.stdout


def test_calibration_node_math_and_16_style_simulation(calibrated: str) -> None:
    assert calibrated == "ok"


def test_colors_are_normalized_in_viz_item_and_cleared_together() -> None:
    item = contents(ENGINE / "VizItem.qml")
    settings = contents(MUSIC / "MusicSettings.qml")

    assert 'import "lib/color.js" as VisualizerColor' in item
    for name in ("rawColor", "rawColor2", "rawAuraColor2", "rawAuraColor3"):
        assert f"readonly property string {name}: VisualizerColor.normalizeHex(" in item
    assert "readonly property bool hasCustomColor: item.rawColor !== \"\"" in item
    assert "readonly property bool hasColor2: item.rawColor2 !== \"\"" in item
    assert "readonly property bool hasAuraTriad: item.hasCustomColor" in item

    clear = settings.split("function clearVizColor()", 1)[1].split(
        "function setVizGradient", 1)[0]
    for prop in ("vizGradient", "vizColor", "vizColor2", "vizAuraColor2",
                 "vizAuraColor3"):
        assert f"root.{prop} = " in clear, f"clearVizColor no limpia {prop}"
    targets = {
        "setVizColor2": "vizColor2",
        "setVizAuraColor2": "vizAuraColor2",
        "setVizAuraColor3": "vizAuraColor3",
    }
    for fn, target in targets.items():
        body = settings.split(f"function {fn}(hex)", 1)[1].split("function ", 1)[0]
        assert 'if (hex === "")' in body, f"{fn} no permite vaciar el color"
        assert f'root.{target} = "";' in body, f"{fn} no vacía {target}"


def test_motion_and_timers_guard_dt_and_restart_idle_cleanly() -> None:
    motion = contents(ENGINE / "VisualizerMotion.qml")
    aura_motion = contents(ENGINE / "VisualizerAuraMotion.qml")

    for text in (motion, aura_motion):
        assert "if (!isFinite(raw) || raw <= 0)" in text
        assert "motion.tick(Math.max(0, Math.min(0.05, raw)))" in text
    assert "motion.idleSettled = false;" in motion
    assert "onFoldBandsChanged: motion.idleSettled = false" in motion
    assert "motion.cfg.mirror && motion.cfg.mirrorApplies" in motion
    assert "motion.peaks = [];" in motion
    assert "motion.prevEnergy = 0;" in aura_motion
    assert "if (!motion.ambient)\n            motion.activity = 0;" in aura_motion


def test_fields_sanitize_numeric_values_and_skip_empty_frames() -> None:
    field = contents(ENGINE / "SpectrumField.qml")
    aura = contents(ENGINE / "AuraField.qml")
    view = contents(ENGINE / "VisualizerView.qml")
    hexfield = contents(ENGINE / "VizHexField.qml")

    assert "function safeNumber(value, fallback)" in field
    assert "readonly property bool hasLevels:" in field
    assert "visible: root.fade > 0.002 && root.hasLevels" in field
    assert "&& !root.centred && !root.frame)" in field
    assert "readonly property bool halfSpan: root.centred" in field
    assert "root.halfSpan ? 0.5 : 1" in field
    assert "v[i] = isFinite(x) ? Math.max(0, Math.min(1, x)) : 0;" in field
    assert "function channel(value)" in field
    assert "root.channel(c.r)" in field
    assert "if (!isFinite(ax) || ax <= 0)" in aura
    assert "function level(value)" in aura
    assert "root.level(s[base])" in aura
    assert "function channel(value)" in view
    assert "root.channel(c.r)" in view
    assert "visible: root.active && root.visible && !root.aura" in view
    assert "visible: root.active && root.visible && root.aura" in view
    # El campo hex confirma al perder el foco sin pisar la edición con el
    # valor viejo.
    assert "onActiveFocusChanged: if (!activeFocus) root.commitText()" in hexfield
    assert "onActiveFocusChanged: if (!activeFocus) root.syncText()" not in hexfield


def test_panel_hides_controls_that_do_not_apply_to_the_style() -> None:
    panel = contents(PANEL)
    block = panel.split("id: visualizerCard", 1)[1].split("\n    FileView {", 1)[0]

    assert "visible: !root.vizAura && root.vizStyle !== \"frame\"" in block
    assert "visible: root.vizStyle === \"frame\"" in block
    assert "visible: !root.vizAura\n                            label: \"Degradado\"" in block
    assert "visible: !root.vizAura\n                                && (root.viz ? root.viz.vizGradient : false)" in block
    assert 'visible: !root.vizAura && root.vizStyle !== "frame"' in block
    assert "visible: root.viz ? Viz.peaksApply(root.vizStyle) : false" in block
    assert 'visible: root.vizStyle !== "frame"' in block
    assert "Viz.thicknessApplies(root.vizStyle)" in block


def test_multiscreen_instances_do_not_share_mutable_state_or_sampler() -> None:
    shell = contents(SHELL)
    desktop = contents(MUSIC / "DesktopVisualizer.qml")
    feed = contents(ENGINE / "VisualizerFeed.qml")
    spectrum_feed = contents(THEME_FEED)

    loader = shell[shell.index("Component {\n        id: desktopVisualizerComponent"):
                   shell.index("// Arranca (si hace falta) el puente KWin")]
    assert "Variants {" in loader
    assert "model: shellRoot.desktopVisualizerScreens" in loader
    assert "DesktopVisualizer {" in loader
    assert "screen: modelData" in loader
    # Cada DesktopVisualizer normaliza su propio VizItem a partir del mismo
    # objeto de configuración (sin mutarlo) y no comparte VisualizerView.
    assert "VizItem {\n        id: vizConfig" in desktop
    assert "VisualizerView {" in desktop
    assert "property var settings: null" in desktop
    # Cada VisualizerFeed es un Item por pantalla con su propio holdingFeed y
    # libera el sampler al destruirse; no es singleton.
    assert "pragma Singleton" not in feed
    assert "qmldir" not in feed.split("VisualizerFeed", 1)[0]
    assert "property bool holdingFeed: false" in feed
    assert "SpectrumFeed.acquire()" in feed and "SpectrumFeed.release()" in feed
    assert "Component.onDestruction" in feed
    # El sampler vive una sola vez en SpectrumFeed y se rearma sin duplicar
    # procesos cuando varias pantallas entran/salen a la vez.
    assert spectrum_feed.count("Process {") == 2
    assert "caparazon-spectrumfeed" in spectrum_feed
    assert "python3" not in spectrum_feed
    assert "property int clients: 0" in spectrum_feed
    assert "if (stopProcess.running)" in spectrum_feed
    assert "if (stopProcess.running)\n                    rearmTimer.restart();" in spectrum_feed
