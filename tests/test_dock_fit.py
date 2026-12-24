"""Ajuste automático del dock al monitor (lógica pura de DockFit.js)."""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
DOCK_FIT = REPOSITORY_ROOT / "modules" / "dock" / "DockFit.js"


def _node(script: str) -> dict[str, object]:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    result = subprocess.run(  # noqa: S603
        [node, "-e", script],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def test_dock_fit_keeps_tight_and_large_sizes_inside_the_screen() -> None:
    payload = _node(
        f"""
const D = require({json.dumps(str(DOCK_FIT))});
compact = D.visualScale(300, 1800, 0.85);
normal = D.visualScale(300, 1800, 1.0);
large = D.visualScale(300, 1800, 1.15);
crowded = D.visualScale(1200, 600, 1.0);
huge = D.visualScale(3000, 600, 1.15);
console.log(JSON.stringify({{
    compact, normal, large, crowded, huge,
    invalidLow: D.normalizeScale(0.2),
    invalidHigh: D.normalizeScale(9),
    invalidNaN: D.normalizeScale("x"),
    availableLandscape: D.availableLength(1920, 1080, false, 12),
    availablePortrait: D.availableLength(1080, 1920, true, 12),
    target: D.targetLength(1200, 600, 1,
        308),
    targetSmall: D.targetLength(200, 1800, 1, 308)
}}));
"""
    )
    assert abs(payload["compact"] - 0.85) < 1e-9  # type: ignore[arg-type]
    assert abs(payload["normal"] - 1.0) < 1e-9  # type: ignore[arg-type]
    assert abs(payload["large"] - 1.15) < 1e-9  # type: ignore[arg-type]
    assert payload["crowded"] <= 0.5  # type: ignore[operator]
    assert payload["huge"] <= 600 / 3000 + 1e-9  # type: ignore[operator]
    assert payload["invalidLow"] == 1.0
    assert payload["invalidHigh"] == 1.0
    assert payload["invalidNaN"] == 1.0
    assert payload["availableLandscape"] == 1872
    assert payload["availablePortrait"] == 1872
    assert payload["target"] <= 600  # type: ignore[operator]
    assert payload["targetSmall"] == 308
