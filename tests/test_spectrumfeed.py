"""Contrato del sampler del espectro del modo compacto de Música.

``caparazon-spectrumfeed`` (backend Go) es una adaptación del ``wavefeed.py`` del
plugin de Noctalia: arranca cava con salida raw a un FIFO y publica 128
valores en ``waves.json``.
"""

from __future__ import annotations

import json
import subprocess
from pathlib import Path

import pytest

from tests.support.backend_helpers import build_backend


@pytest.fixture(scope="module")
def sampler(tmp_path_factory: pytest.TempPathFactory) -> Path:
    return build_backend(
        "caparazon-spectrumfeed", tmp_path_factory.mktemp("spectrumfeed-bin")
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


def _normalize(
    sampler: Path, frame: list[int], reference: float
) -> tuple[list[int], float]:
    result = _cli(
        sampler,
        "--normalize",
        input_bytes=json.dumps(
            {"frame": frame, "reference": reference}
        ).encode(),
    )
    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)
    return payload["frame"], payload["reference"]


def test_the_cava_config_asks_for_128_bars(sampler: Path) -> None:
    """Cava publica 128 bandas: una por barra sólida independiente."""
    result = _cli(sampler, "--cava-config", "/tmp/prueba.fifo")
    config = result.stdout.decode()

    assert result.returncode == 0
    assert "bars = 128" in config


def test_the_cava_config_writes_raw_8_bit_to_the_fifo(
    sampler: Path, tmp_path: Path
) -> None:
    """La salida es raw, 8 bits, mono, al FIFO indicado."""
    fifo = tmp_path / "prueba.fifo"
    result = _cli(sampler, "--cava-config", str(fifo))
    config = result.stdout.decode()

    assert "method = raw" in config
    assert f"raw_target = {fifo}" in config
    assert "bit_format = 8bit" in config
    assert "channels = mono" in config
    assert "mono_option = average" in config


def test_the_state_files_live_in_the_datadir(
    sampler: Path, tmp_path: Path
) -> None:
    """Config, FIFO y waves viven juntos en el datadir pedido."""
    result = _cli(sampler, "--paths", str(tmp_path))
    payload = json.loads(result.stdout)

    assert payload["conf"] == str(tmp_path / "cava.conf")
    assert payload["fifo"] == str(tmp_path / "cava.fifo")
    assert payload["waves"] == str(tmp_path / "waves.json")
    assert payload["wave"] == str(tmp_path / "wave.json")


def test_normalize_lifts_a_quiet_frame_to_full_scale(sampler: Path) -> None:
    """Con el volumen bajo el pico tiene que llegar arriba."""
    frame, reference = _normalize(sampler, [10, 20, 5], 0.0)

    assert max(frame) == 255
    assert reference == 20


def test_normalize_keeps_the_shape_of_the_frame(sampler: Path) -> None:
    frame, _ = _normalize(sampler, [10, 20, 5], 0.0)

    assert frame == [128, 255, 64]


def test_normalize_treats_silence_as_zero(sampler: Path) -> None:
    """Sin música no se amplifica el ruido de fondo."""
    frame, reference = _normalize(sampler, [3, 1, 0], 200.0)

    assert frame == [0, 0, 0]
    assert reference == 0.0


def test_normalize_holds_the_reference_across_frames(sampler: Path) -> None:
    """Un golpe fuerte mantiene la escala un momento: evita el bombeo."""
    _, reference = _normalize(sampler, [200, 100], 0.0)
    quiet, reference = _normalize(sampler, [40, 20], reference)

    assert reference > 40
    assert max(quiet) < 255


def test_normalize_raises_the_reference_gradually(sampler: Path) -> None:
    """Un golpe fuerte no debe cambiar la escala de golpe: da tirones."""
    _, reference = _normalize(sampler, [200] * 32, 100.0)

    assert 100 < reference < 200


def test_split_frames_takes_whole_frames_and_keeps_the_remainder(
    sampler: Path,
) -> None:
    """La lectura no bloqueante puede dejar medio frame: no se pierde."""
    result = _cli(
        sampler, "--split-frames", "128", input_bytes=bytes(range(140))
    )
    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)

    assert payload["frames"] == [list(range(128))]
    assert payload["rest"] == list(range(128, 140))
