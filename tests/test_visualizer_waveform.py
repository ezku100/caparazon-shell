"""Captura real de forma de onda para el estilo ``line`` y su contrato QML.

``caparazon-spectrumfeed --wave <datadir>`` graba el monitor del sink
predeterminado (pw-record/parec), recorta 220 muestras por frame y publica
``wave.json`` de forma atómica. El visualizador sólo enciende esa captura en el
estilo ``line``; si aún no hay onda fresca, ``VisualizerMotion`` conserva la
traza sintética de respaldo.
"""

from __future__ import annotations

import json
import os
import subprocess
import time
from pathlib import Path

import pytest

from tests.support.backend_helpers import build_backend

ROOT = Path(__file__).resolve().parents[1]
ENGINE = ROOT / "modules" / "music" / "visualizer"
FEED = ENGINE / "VisualizerFeed.qml"
MOTION = ENGINE / "VisualizerMotion.qml"
VIEW = ENGINE / "VisualizerView.qml"

FAKE_PACTL = """#!/bin/sh
case "$1" in
  get-default-sink)
    echo "fake_sink"
    ;;
  list)
    printf '1\\tfake_sink.monitor\\tPipeWire\\n'
    ;;
esac
"""

FAKE_PW_RECORD = """#!/usr/bin/env python3
import struct, sys, time
frame = b"".join(
    struct.pack("<h", 12000 if i % 2 == 0 else -12000)
    for i in range(1600)
)
while True:
    sys.stdout.buffer.write(frame)
    sys.stdout.buffer.flush()
    time.sleep(0.04)
"""


@pytest.fixture(scope="module")
def sampler(tmp_path_factory: pytest.TempPathFactory) -> Path:
    return build_backend(
        "caparazon-spectrumfeed", tmp_path_factory.mktemp("wavefeed-bin")
    )


def wait_for(predicate, timeout: float = 8.0, step: float = 0.05):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        value = predicate()
        if value:
            return value
        time.sleep(step)
    return None


def test_the_wave_backend_publishes_a_fresh_live_waveform(
    sampler: Path, tmp_path: Path
) -> None:
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    for name, text in (("pactl", FAKE_PACTL), ("pw-record", FAKE_PW_RECORD)):
        script = bin_dir / name
        script.write_text(text, encoding="utf-8")
        script.chmod(0o755)

    data = tmp_path / "data"
    data.mkdir()
    wave = data / "wave.json"
    env = dict(os.environ, PATH=f"{bin_dir}:{os.environ['PATH']}")
    process = subprocess.Popen(  # noqa: S603
        [str(sampler), "--wave", str(data)],
        env=env,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )

    def fresh_frame():
        try:
            payload = json.loads(wave.read_text(encoding="utf-8"))
        except (FileNotFoundError, json.JSONDecodeError):
            return None
        if not payload.get("samples") or payload.get("silent"):
            return None
        if time.time() - float(payload.get("ts", 0)) > 1.0:
            return None
        return payload

    try:
        payload = wait_for(fresh_frame)
        assert payload is not None, "la captura no publicó wave.json"
        samples = payload["samples"]
        assert len(samples) == 220
        assert all(-1.0 <= float(v) <= 1.0 for v in samples)
        assert max(abs(float(v)) for v in samples) > 0.2
        assert payload["silent"] is False
    finally:
        process.terminate()
        try:
            process.wait(timeout=5)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait(timeout=5)


def test_line_requests_the_wave_stream_only_while_it_is_drawn() -> None:
    feed = FEED.read_text(encoding="utf-8")
    view = VIEW.read_text(encoding="utf-8")
    motion = MOTION.read_text(encoding="utf-8")

    assert "property bool wantWaveform: false" in feed
    assert '"caparazon-spectrumfeed", "--wave"' in feed
    assert "running: root.active && root.wantWaveform" in feed
    assert 'Quickshell.env("HOME") + "/.cache/caparazon/wave.json"' in feed
    assert "property list<real> samples: []" in feed
    assert "property real ts: 0" in feed
    assert "root.waveSounding = waveAdapter.silent !== true" in feed
    assert "root.clearWave()" in feed

    assert 'wantWaveform: root.active && root.visible && root.style === "line"' in view
    assert "sourceWaveform: feed.waveSamples" in view
    assert "sourceWaveSounding: feed.waveSounding" in view
    assert "sourceWaveReady: feed.waveReady" in view
    assert "sourceSounding: feed.sourceSounding" in view
    assert '(root.style === "line" && feed.waveSounding)' in view

    assert "property var sourceWaveform: []" in motion
    assert "property bool sourceWaveSounding: false" in motion
    assert "property bool sourceWaveReady: false" in motion
    assert "if (motion.sourceWaveReady)" in motion
    assert "SpectrumMath.resample(wav, n)" in motion
    assert "Math.tanh(" in motion
    assert "motion.restScope()" in motion
    # El respaldo sintético sigue presente si la captura no está lista.
    assert "var src = SpectrumMath.resample(motion.sourceLevels, n)" in motion
