"""Calibración del sampler de espectro con cava real y con el shim ASCII.

Cava real escribe 128 bytes 0..255 en el FIFO; el shim de SteamOS escribe
líneas ``v;v;...`` 0..100 por stdout. Ambos deben pasar por la misma
normalización y ocupar todo el ancho antes de llegar a ``waves.json``.
"""

from __future__ import annotations

import json
import os
import shutil
import signal
import subprocess
import time
from pathlib import Path

import pytest

from tests.support.backend_helpers import build_backend


@pytest.fixture(scope="module")
def sampler(tmp_path_factory: pytest.TempPathFactory) -> Path:
    return build_backend(
        "caparazon-spectrumfeed", tmp_path_factory.mktemp("cava-calibration-bin")
    )


def _cli(
    sampler: Path, *args: str, input_bytes: bytes = b""
) -> subprocess.CompletedProcess[bytes]:
    return subprocess.run(  # noqa: S603
        [str(sampler), *args],
        input=input_bytes,
        capture_output=True,
        check=False,
        timeout=10,
    )


def _decode(sampler: Path, line: str, bars: int) -> list[int]:
    result = _cli(sampler, "--decode-ascii", str(bars), line)
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def _normalize(
    sampler: Path, frame: list[int], reference: float = 0.0
) -> list[int]:
    result = _cli(
        sampler,
        "--normalize",
        input_bytes=json.dumps(
            {"frame": frame, "reference": reference}
        ).encode(),
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)["frame"]


def test_cava_config_is_calibrated_for_full_spectrum(sampler: Path) -> None:
    result = _cli(sampler, "--cava-config", "/tmp/prueba.fifo")
    config = result.stdout.decode()

    assert "framerate = 30" in config
    assert "autosens = 1" in config
    # Cava real necesita que la salida cruda esté en 0..255 y tenga cortes
    # pensados para música, no el rango por defecto 50..8000.
    assert "lower_cutoff_freq = 40" in config
    assert "higher_cutoff_freq = 16000" in config
    assert "data_format = binary" in config
    assert "[smoothing]" in config
    assert "noise_reduction = 40" in config


def test_decode_ascii_maps_0_100_to_the_same_0_255_scale(
    sampler: Path,
) -> None:
    assert _decode(sampler, "0;50;100", 3) == [0, 128, 255]


def test_decode_ascii_resamples_short_shim_lines_across_the_width(
    sampler: Path,
) -> None:
    assert _decode(sampler, "0;100", 5) == [0, 64, 128, 191, 255]


def test_decode_ascii_downsamples_extra_bands(sampler: Path) -> None:
    assert _decode(sampler, "0;100;0;100", 2) == [128, 128]


def test_decode_ascii_ignores_garbage_and_clamps(sampler: Path) -> None:
    assert _decode(sampler, "basura;nan;inf;-5;200", 5) == [
        0, 0, 0, 0, 255,
    ]
    assert _decode(sampler, "   ", 4) == []


def test_read_ascii_normalizes_frames_like_raw_cava(sampler: Path) -> None:
    values = [10 + (i % 40) for i in range(128)]
    line = ";".join(str(v) for v in values)
    decoded = _decode(sampler, line, 128)
    spec = _normalize(sampler, decoded)

    assert len(spec) == 128
    assert max(spec) == 255
    assert min(spec) > 0


def test_read_ascii_short_shim_line_fills_the_spectrum(sampler: Path) -> None:
    """Un shim viejo de 64 bandas no deja la otra mitad de barras a cero."""
    decoded = _decode(sampler, ";".join(["50"] * 64), 128)
    spec = _normalize(sampler, decoded)

    assert len(spec) == 128
    assert min(spec) > 200


FAKE_ASCII_CAVA = """#!/usr/bin/env python3
import sys, time
line = ";".join(str(20 + (i % 40)) for i in range(128))
while True:
    sys.stdout.write(line + "\\n")
    sys.stdout.flush()
    time.sleep(1 / 30)
"""


def _pids(pattern: str) -> list[int]:
    result = subprocess.run(
        ["pgrep", "-f", pattern], capture_output=True, text=True, check=False
    )
    return [int(line) for line in result.stdout.split() if line.isdigit()]


def _stop(pattern: str) -> None:
    for pid in _pids(pattern):
        try:
            os.kill(pid, signal.SIGKILL)
        except ProcessLookupError:
            pass


def _wait_for(predicate, timeout: float = 10.0, step: float = 0.1):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        value = predicate()
        if value:
            return value
        time.sleep(step)
    return None


@pytest.mark.skipif(shutil.which("pgrep") is None, reason="necesita pgrep")
def test_the_sampler_publishes_normalized_ascii_frames(
    sampler: Path, tmp_path: Path
) -> None:
    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    cava = bin_dir / "cava"
    cava.write_text(FAKE_ASCII_CAVA, encoding="utf-8")
    cava.chmod(0o755)

    data = tmp_path / "data"
    data.mkdir()
    waves = data / "waves.json"
    conf = data / "cava.conf"
    env = dict(os.environ, PATH=f"{bin_dir}:{os.environ['PATH']}")
    sampler_pattern = f"caparazon-spectrumfeed {data}"
    cava_pattern = f"cava -p {conf}"

    process = subprocess.Popen(  # noqa: S603
        [str(sampler), str(data)],
        env=env,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )
    try:
        assert _wait_for(lambda: waves.exists()), "no se publicó waves.json"

        def normalized() -> bool:
            try:
                spec = json.loads(waves.read_text(encoding="utf-8"))["spec"]
            except (OSError, ValueError, KeyError):
                return False
            return len(spec) == 128 and max(spec) == 255

        assert _wait_for(normalized), "el frame ASCII no se normalizó a 128 bandas"
    finally:
        process.kill()
        process.wait(timeout=5)
        _stop(sampler_pattern)
        _stop(cava_pattern)
