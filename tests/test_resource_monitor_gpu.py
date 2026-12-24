"""El medidor de GPU lee amdgpu por sysfs y NVIDIA por nvidia-smi."""

from __future__ import annotations

import os
import shutil
import subprocess
from pathlib import Path

import pytest

SCRIPT = (
    Path(__file__).resolve().parents[1] / "modules" / "bar" / "resource-monitor.sh"
)


def gpu_samples(
    tmp_path: Path, sysfs: Path, seconds: int = 1, body: str = "echo 37"
) -> tuple[list[str], list[str]]:
    """El campo de GPU de cada segundo y las llamadas a nvidia-smi."""
    bash = shutil.which("bash")
    if bash is None:
        pytest.skip("bash no disponible")
    tools = tmp_path / "bin"
    tools.mkdir()
    calls = tmp_path / "calls"
    calls.touch()
    ticks = tmp_path / "ticks"
    # Un sleep que no espera y que para el monitor al cabo de `seconds` vueltas.
    # `kill 0` sólo alcanza al grupo de la prueba. Con "$PPID", si el monitor ya
    # había muerto, la señal cerraba la sesión: systemd --user adopta huérfanos.
    for name, content in (
        ("nvidia-smi", f'echo "$*" >> "{calls}"\n{body}'),
        (
            "sleep",
            f'echo >> "{ticks}"\n'
            f'[ "$(wc -l < "{ticks}")" -lt {seconds} ] || kill 0',
        ),
    ):
        stub = tools / name
        stub.write_text(f"#!/bin/bash\n{content}\n", encoding="utf-8")
        stub.chmod(0o755)
    environ = os.environ | {
        "PATH": f"{tools}:{os.environ['PATH']}",
        "CAPARAZON_SYSFS": str(sysfs),
    }
    with subprocess.Popen(  # noqa: S603
        [bash, str(SCRIPT)],
        stdout=subprocess.PIPE,
        text=True,
        env=environ,
        start_new_session=True,
    ) as process:
        assert process.stdout is not None
        samples = [process.stdout.readline().split()[2] for _ in range(seconds)]
        process.kill()
    return samples, calls.read_text(encoding="utf-8").splitlines()


def nvidia_card(
    sysfs: Path, status: str, slot: str = "0000:01:00.0", primary: bool = True
) -> None:
    device = sysfs / "bus" / "pci" / "drivers" / "nvidia" / slot
    (device / "power").mkdir(parents=True)
    (device / "power" / "runtime_status").write_text(f"{status}\n", encoding="utf-8")
    (device / "boot_vga").write_text(f"{int(primary)}\n", encoding="utf-8")


def test_an_nvidia_card_reports_its_load(tmp_path: Path) -> None:
    nvidia_card(tmp_path / "sys", "active")

    samples, calls = gpu_samples(tmp_path, tmp_path / "sys")

    assert samples == ["37"]
    assert calls


def test_a_sleeping_nvidia_card_is_not_woken_up(tmp_path: Path) -> None:
    """En portátiles híbridos nvidia-smi despierta la gráfica y gasta batería."""
    nvidia_card(tmp_path / "sys", "suspended")

    assert gpu_samples(tmp_path, tmp_path / "sys") == (["0"], [])


def test_amdgpu_keeps_using_sysfs(tmp_path: Path) -> None:
    device = tmp_path / "sys" / "class" / "drm" / "card1" / "device"
    device.mkdir(parents=True)
    (device / "gpu_busy_percent").write_text("12\n", encoding="utf-8")

    assert gpu_samples(tmp_path, tmp_path / "sys") == (["12"], [])


def test_an_idle_secondary_card_gets_time_to_fall_asleep(tmp_path: Path) -> None:
    """El driver necesita unos 10 s sin consultas para apagarla."""
    nvidia_card(tmp_path / "sys", "active", primary=False)

    _, calls = gpu_samples(tmp_path, tmp_path / "sys", seconds=15, body="echo 0")

    assert len(calls) == 1


@pytest.mark.parametrize(("primary", "load"), [(True, 0), (False, 40)])
def test_a_card_in_use_is_read_every_three_seconds(
    tmp_path: Path, primary: bool, load: int
) -> None:
    nvidia_card(tmp_path / "sys", "active", primary=primary)

    _, calls = gpu_samples(tmp_path, tmp_path / "sys", seconds=15, body=f"echo {load}")

    assert len(calls) >= 5


def test_with_two_cards_the_busiest_one_counts(tmp_path: Path) -> None:
    nvidia_card(tmp_path / "sys", "active", "0000:01:00.0")
    nvidia_card(tmp_path / "sys", "active", "0000:02:00.0", primary=False)
    body = 'case "$*" in *02:00*) echo 88 ;; *) echo 5 ;; esac'

    samples, _ = gpu_samples(tmp_path, tmp_path / "sys", body=body)

    assert samples == ["88"]


def test_only_the_awake_card_is_asked(tmp_path: Path) -> None:
    nvidia_card(tmp_path / "sys", "active", "0000:01:00.0")
    nvidia_card(tmp_path / "sys", "suspended", "0000:02:00.0", primary=False)

    _, calls = gpu_samples(tmp_path, tmp_path / "sys")

    assert len(calls) == 1
    assert "-i 0000:01:00.0" in calls[0]
