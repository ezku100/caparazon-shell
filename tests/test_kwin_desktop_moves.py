"""El puente de KWin avisa cuando una ventana cambia de escritorio.

En Plasma 6 la señal de la ventana es `desktopsChanged`; las antiguas
`desktopChanged` y `onAllDesktopsChanged` ya no existen.
"""

from __future__ import annotations

import json
import shutil
import subprocess
from pathlib import Path

import pytest

MAIN_JS = (
    Path(__file__).resolve().parents[1]
    / "integration/kwin/ezkudesktops/contents/code/main.js"
)

HARNESS = """
const fs = require("node:fs");
const vm = require("node:vm");
const signal = () => {
    const slots = [];
    return { connect: (f) => slots.push(f), emit: () => slots.forEach((f) => f()) };
};
const [one, two] = [{ id: "uno", name: "1" }, { id: "dos", name: "2" }];
const moved = { desktopsChanged: signal(), desktops: [one], caption: "fondo" };
let calls = 0;
const context = {
    workspace: {
        stackingOrder: [moved],
        desktops: [one, two],
        currentDesktop: one,
        activeWindow: null,
    },
    callDBus: () => { calls += 1; },
    print: () => {},
};
vm.runInNewContext(fs.readFileSync(process.argv[1], "utf8"), context);
const before = calls;
moved.desktops = [two];
moved.desktopsChanged.emit();
console.log(JSON.stringify({ before, after: calls }));
"""


def test_moving_a_background_window_publishes_the_new_state() -> None:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    result = subprocess.run(  # noqa: S603
        [node, "-e", HARNESS, str(MAIN_JS)],
        capture_output=True,
        text=True,
        check=True,
    )
    counts = json.loads(result.stdout)

    assert counts["after"] > counts["before"]
