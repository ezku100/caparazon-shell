"""Silueta del labio en superficies glass/degradado/halftone.

La barra y el dock usan GlassPath (Shape) para el labio con superficies
sólidas, pero cuando el perfil pinta un cristal/degradado/halftone la
silueta la dibuja `StyledSurface.lipPath` en un Canvas. Este contrato fija
que ese trazado sea exactamente el labio clásico (cuñas cóncavas pegadas al
filo y esquinas interiores convexas) en los cuatro bordes, y que el relleno
y el borde se recorten a esa silueta.
"""

from __future__ import annotations

import json
import math
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
STYLED_SURFACE = REPOSITORY_ROOT / "components" / "StyledSurface.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
STYLE_PROFILES = REPOSITORY_ROOT / "theme" / "StyleProfiles.js"


def _node() -> str:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    return node


NODE_TRACE = r"""
"use strict";
const fs = require("fs");
const src = fs.readFileSync(__QML__, "utf8");
const start = src.indexOf("function lipPath(");
if (start < 0) throw new Error("lipPath no encontrado");
let i = src.indexOf("{", start);
let depth = 0;
let end = i;
for (; i < src.length; ++i) {
  if (src[i] === "{") depth++;
  else if (src[i] === "}") {
    depth--;
    if (depth === 0) { end = i + 1; break; }
  }
}
const fn = src.slice(start, end);
const cases = __CASES__;
function trace(c) {
  const points = [];
  const ctx = {
    beginPath() {},
    moveTo(x, y) { points.push([x, y]); },
    lineTo(x, y) { points.push([x, y]); },
    closePath() {}
  };
  const root = { lipSide: c.side };
  const args = [c.x, c.y, c.w, c.h, c.radius].join(",");
  new Function("ctx", "root", fn + "; lipPath(ctx," + args + ");")(ctx, root);
  return { ...c, points };
}
process.stdout.write(JSON.stringify(cases.map(trace)));
"""


def trace_lip(cases: list[dict]) -> list[dict]:
    script = (
        NODE_TRACE
        .replace("__QML__", json.dumps(str(STYLED_SURFACE)))
        .replace("__CASES__", json.dumps(cases))
    )
    result = subprocess.run(  # noqa: S603
        [_node(), "-e", script],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def _to_canonical(point: tuple[float, float], case: dict) -> tuple[float, float]:
    """Lleva un punto del Canvas al marco canónico (filo arriba, y=0)."""
    x, y = point
    left = case["x"]
    top = case["y"]
    w = case["w"]
    h = case["h"]
    side = case["side"]
    if side == "bottom":
        return x - left, h - (y - top)
    if side == "left":
        return h - (y - top), x - left
    if side == "right":
        return y - top, w - (x - left)
    return x - left, y - top


def _polygon_area(points: list[tuple[float, float]]) -> float:
    total = 0.0
    for index, (ux, vx) in enumerate(points):
        uy, vy = points[(index + 1) % len(points)]
        total += ux * vy - uy * vx
    return abs(total) / 2.0


def _analytic_lip_area(length: float, thick: float, rt: float, rb: float) -> float:
    """Área del labio canónico con cuñas cóncavas rt y esquinas convexas rb."""
    filo = length * rt - (math.pi / 2.0) * rt * rt
    body = max(0.0, thick - rb - rt) * max(0.0, length - 2.0 * rt)
    inner = (length * rb - 2.0 * rt * rb - 2.0 * rb * rb
             + (math.pi / 2.0) * rb * rb)
    return filo + body + inner


def test_lip_path_geometry_matches_classic_concave_labio() -> None:
    cases = [
        {"name": "bar-top", "side": "top", "x": 0, "y": 0, "w": 360, "h": 40, "radius": 16},
        {"name": "bar-bottom", "side": "bottom", "x": 0, "y": 0, "w": 360, "h": 40, "radius": 16},
        {"name": "bar-left", "side": "left", "x": 0, "y": 0, "w": 40, "h": 300, "radius": 16},
        {"name": "bar-right", "side": "right", "x": 0, "y": 0, "w": 40, "h": 300, "radius": 16},
        {"name": "dock-bottom", "side": "bottom", "x": 0, "y": 0, "w": 420, "h": 52, "radius": 16},
    ]
    traced = trace_lip(cases)

    for case in traced:
        side = case["side"]
        vertical = side in ("left", "right")
        length = case["h"] if vertical else case["w"]
        thick = case["w"] if vertical else case["h"]
        radius = case["radius"]
        rb = min(radius, thick / 2.0)
        rt = min(radius + 2.0, thick / 2.0)
        pts = [_to_canonical((p[0], p[1]), case) for p in case["points"]]
        # map() del lado izquierdo invierte u; la silueta es simétrica, pero
        # normalizamos cualquier punto fuera de rango sólo si hubiera error.
        assert all(math.isfinite(u) and math.isfinite(v) for u, v in pts)
        eps = 1e-6

        assert min(u for u, _ in pts) >= -eps
        assert max(u for u, _ in pts) <= length + eps
        assert min(v for _, v in pts) >= -eps
        assert max(v for _, v in pts) <= thick + eps
        # El borde pegado al filo (v=0) mide todo el largo.
        assert any(abs(v) <= eps and abs(u) <= eps for u, v in pts)
        assert any(abs(v) <= eps and abs(u - length) <= eps for u, v in pts)
        # Las paredes interiores quedan a rt del filo a cada lado.
        assert any(abs(u - rt) <= eps and abs(v - rt) <= eps for u, v in pts)
        assert any(abs(u - (length - rt)) <= eps and abs(v - rt) <= eps for u, v in pts)
        # El lado interior mide length - 2(rt + rb).
        assert any(abs(v - thick) <= eps and abs(u - (rt + rb)) <= eps for u, v in pts)
        assert any(
            abs(v - thick) <= eps
            and abs(u - (length - rt - rb)) <= eps
            for u, v in pts
        )

        # Cuña cóncava derecha: todos los puntos de esa zona están en la
        # circunferencia con centro en (length, rt), no en (length-rt, 0).
        right_corner = [
            (u, v) for u, v in pts
            if -eps <= v <= rt + eps and u >= length - rt - eps
        ]
        assert len(right_corner) >= 4
        assert all(
            abs(math.hypot(u - length, v - rt) - rt) <= 1e-4
            for u, v in right_corner
        )
        inside = [
            (u, v) for u, v in right_corner
            if 0.1 * rt < v < 0.9 * rt and u > length - rt
        ]
        assert inside
        assert max(u for u, _ in inside) <= length - 0.4 * rt

        left_corner = [
            (u, v) for u, v in pts
            if -eps <= v <= rt + eps and u <= rt + eps
        ]
        assert len(left_corner) >= 4
        assert all(
            abs(math.hypot(u, v - rt) - rt) <= 1e-4
            for u, v in left_corner
        )
        inside_left = [
            (u, v) for u, v in left_corner
            if 0.1 * rt < v < 0.9 * rt and u < rt
        ]
        assert inside_left
        assert min(u for u, _ in inside_left) >= 0.4 * rt

        # Esquinas interiores convexas: centro dentro del cuerpo.
        br_center = (length - rt - rb, thick - rb)
        br = [
            (u, v) for u, v in pts
            if v >= thick - rb - eps and u >= length - rt - rb - eps
        ]
        assert br
        assert all(
            abs(math.hypot(u - br_center[0], v - br_center[1]) - rb) <= 1e-4
            for u, v in br
        )
        bl_center = (rt + rb, thick - rb)
        bl = [
            (u, v) for u, v in pts
            if v >= thick - rb - eps and u <= rt + rb + eps
        ]
        assert bl
        assert all(
            abs(math.hypot(u - bl_center[0], v - bl_center[1]) - rb) <= 1e-4
            for u, v in bl
        )

        expected = _analytic_lip_area(length, thick, rt, rb)
        assert abs(_polygon_area(pts) - expected) <= max(3.0, 0.002 * expected)


def test_lip_path_handles_zero_and_clamped_radius() -> None:
    traced = trace_lip([
        {"name": "zero", "side": "top", "x": 0, "y": 0, "w": 120, "h": 40, "radius": 0},
        {"name": "clamped", "side": "top", "x": 0, "y": 0, "w": 200, "h": 40, "radius": 30},
    ])

    zero = [_to_canonical((p[0], p[1]), traced[0]) for p in traced[0]["points"]]
    # Radio 0 deja un rectángulo completo sin curvas.
    assert abs(_polygon_area(zero) - 120 * 40) <= 0.01
    assert min(u for u, _ in zero) == 0
    assert max(u for u, _ in zero) == 120
    assert min(v for _, v in zero) == 0
    assert max(v for _, v in zero) == 40

    clamped = [_to_canonical((p[0], p[1]), traced[1]) for p in traced[1]["points"]]
    assert all(0 <= u <= 200 for u, _ in clamped)
    assert all(0 <= v <= 40 for _, v in clamped)
    expected = _analytic_lip_area(200, 40, 20, 20)
    assert abs(_polygon_area(clamped) - expected) <= max(3.0, 0.002 * expected)


def test_lip_fill_and_border_use_the_silhouette() -> None:
    contents = STYLED_SURFACE.read_text(encoding="utf-8")

    # El relleno (sólido, degradados y halftone) se recorta con outlinePath
    # antes de pintar, así que no se sale de la silueta del labio.
    fill = contents[contents.index("function paintSurface()"):contents.index("Canvas {")]
    assert "root.outlinePath(ctx, 0, 0, w, h, root.resolvedRadius, root.chamferSize);" in fill
    assert fill.index("root.outlinePath(") < fill.index("ctx.clip()")
    assert fill.index("ctx.clip()") < fill.index("if (root.customColor)")
    assert fill.index("ctx.clip()") < fill.index('kind === "linear"')
    assert fill.index("ctx.clip()") < fill.index('kind === "radial"')
    assert fill.index("ctx.clip()") < fill.index('kind === "halftone"')
    # El borde del labio usa el mismo trazado y se recorta a la silueta.
    border = fill[fill.index("const border = surface.border"):]
    assert "root.lipPath(ctx, 0, 0, w, h, root.resolvedRadius)" in border
    assert "ctx.lineWidth = borderWidth * 2;" in border
    assert "ctx.clip();" in border
    assert "ctx.stroke();" in border
    # Las cuñas del filo usan el centro exterior (extremo del filo), que es
    # lo que las hace cóncavas como en GlassPath.
    assert "addArc(len, rt, rt, -Math.PI / 2, -Math.PI)" in contents
    assert "addArc(0, rt, rt, 0, -Math.PI / 2)" in contents


def test_bar_and_dock_wire_lip_glass_to_styled_surface() -> None:
    bar = BAR.read_text(encoding="utf-8")
    dock = DOCK.read_text(encoding="utf-8")

    # Barra: labio no sólido -> StyledSurface con la misma geometría del
    # cristal clásico; GlassPath queda oculto y el marco rectangular no se
    # superpone a la silueta cóncava.
    assert "Theme.barShape === \"lip\" && !bar.classicBar" in bar
    assert "lip: bar.lipSurface" in bar
    assert "lipSide: bar.position" in bar
    assert "&& !bar.lipSurface" in bar
    assert "borderWidth: bar.lipSurface" in bar
    assert "borderColor: bar.lipSurface ? bar.barBorderColor" in bar
    assert "source: bar.classicBar ? glass : barSurface" in bar
    assert "visible: bar.classicBar" in bar
    assert "x: glass.x" in bar
    assert "y: glass.y" in bar
    assert "width: glass.width" in bar
    assert "height: glass.height" in bar

    # Dock: default no sólido -> StyledSurface con labio; las formas
    # flotante/integrada no llevan labio, y el tamaño/posición son los mismos.
    assert "Theme.dockVariant === \"default\" && !dock.classicDock" in dock
    assert "lip: dock.dockLipSurface" in dock
    assert "lipSide: dock.position" in dock
    assert "borderWidth: dock.dockSurfaceBorderWidth" in dock
    assert "source: dock.classicDock ? glass : dockSurface" in dock
    assert "visible: dock.classicDock" in dock


NODE_PROFILES = r"""
"use strict";
const S = require(__MODULE__);
const palette = {
  surface: "#141218",
  surfaceContainerLowest: "#0f0d13",
  surfaceContainerLow: "#1d1b20",
  surfaceContainer: "#211f26",
  surfaceContainerHigh: "#2b2930",
  surfaceContainerHighest: "#36343b",
  fgSurface: "#e6e0e9",
  fgSurfaceVariant: "#cac4d0",
  outline: "#938f99",
  outlineVariant: "#49454f",
  primary: "#d0bcff",
  fgPrimary: "#381e72",
  secondary: "#ccc2dc",
  tertiary: "#efb8c8",
  error: "#f2b8b5",
  errorContainer: "#8c1d18",
  fgErrorContainer: "#f9dedc"
};
const ids = [
  "liquid-glass", "frutiger-aero", "frutiger-aqua",
  "manga", "dotsquared", "retro"
];
const out = {};
for (const id of ids) {
  const forced = S.applyShape(id, { bar: "lip" });
  const resolved = S.applyShape(id, { bar: "lip", dock: "default" });
  const barSurface = S.resolveSurface(forced, "bar", palette);
  const dockSurface = S.resolveSurface(resolved, "dock", palette);
  out[id] = {
    barShape: forced.bar.shape,
    barKind: barSurface.kind,
    classicBar: forced.bar.shape === "lip" && barSurface.kind === "solid",
    dockVariant: resolved.dock.variant,
    dockKind: dockSurface.kind,
    classicDock: resolved.dock.variant === "default"
      && dockSurface.kind === "solid"
  };
}
process.stdout.write(JSON.stringify(out));
"""


def test_glass_profiles_forced_to_labio_route_through_styled_surface() -> None:
    script = NODE_PROFILES.replace("__MODULE__", json.dumps(str(STYLE_PROFILES)))
    result = subprocess.run(  # noqa: S603
        [_node(), "-e", script],
        capture_output=True,
        text=True,
        timeout=60,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    data = json.loads(result.stdout)

    for profile_id, entry in data.items():
        assert entry["barShape"] == "lip", profile_id
        assert entry["barKind"] != "solid", profile_id
        assert entry["classicBar"] is False, profile_id
        assert entry["dockVariant"] == "default", profile_id
        assert entry["dockKind"] != "solid", profile_id
        assert entry["classicDock"] is False, profile_id
