"""Panel de energía: cableado, textos y bloqueo automático de Plasma."""

from __future__ import annotations

import json
import os
import shutil
import stat
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]
CLI = ROOT / "integration" / "bin" / "caparazon-wm.py"
BAR = ROOT / "modules" / "bar"
MENU = ROOT / "modules" / "secondmenu"

FAKE_BUSCTL = "#!/bin/sh\necho 's \"DP-1\"'\n"
FAKE_FAIL = "#!/bin/sh\nexit 1\n"
# Guardan cada clave en un archivo de $FAKE_KDE, como kscreenlockerrc.
FAKE_READ = """#!/bin/sh
if [ -f "$FAKE_KDE/$6" ]; then cat "$FAKE_KDE/$6"; else echo "$8"; fi
"""
FAKE_WRITE = '#!/bin/sh\nprintf "%s\\n" "$7" > "$FAKE_KDE/$6"\n'
FAKE_QDBUS = '#!/bin/sh\necho "$*" >> "$FAKE_KDE/qdbus"\n'


class Plasma:
    """Sesión de Plasma falsa con su configuración del bloqueador."""

    def __init__(self, folder: Path) -> None:
        self.store = folder / "kde"
        self.store.mkdir()
        self.bin = folder / "bin"
        self.bin.mkdir()
        self.add("busctl", FAKE_BUSCTL)
        self.add("niri", FAKE_FAIL)
        self.add("kreadconfig6", FAKE_READ)
        self.add("kwriteconfig6", FAKE_WRITE)
        self.add("qdbus6", FAKE_QDBUS)

    def add(self, name: str, body: str) -> None:
        path = self.bin / name
        path.write_text(body, encoding="utf-8")
        path.chmod(path.stat().st_mode | stat.S_IXUSR)

    def run(self, *args: str, **extra: str) -> subprocess.CompletedProcess[str]:
        env = os.environ | {
            "PATH": f"{self.bin}{os.pathsep}{os.environ['PATH']}",
            "FAKE_KDE": str(self.store),
        }
        env.pop("NIRI_SOCKET", None)
        return subprocess.run(  # noqa: S603
            ["python3", str(CLI), "screen-lock", *args],  # noqa: S607
            capture_output=True,
            text=True,
            env=env | extra,
            timeout=30,
            check=False,
        )

    def state(self) -> dict[str, object]:
        result = self.run()
        assert result.returncode == 0, result.stderr
        return json.loads(result.stdout)


@pytest.fixture
def plasma(tmp_path: Path) -> Plasma:
    return Plasma(tmp_path)


def test_an_untouched_plasma_reports_its_factory_values(plasma: Plasma) -> None:
    assert plasma.state() == {"available": True, "autolock": True, "timeout": 5}


def test_turning_it_off_is_saved_and_applied_live(plasma: Plasma) -> None:
    result = plasma.run("--set", "off")

    assert result.returncode == 0, result.stderr
    assert plasma.state()["autolock"] is False
    assert "org.kde.screensaver.configure" in (plasma.store / "qdbus").read_text()


def test_the_timeout_is_saved_in_minutes(plasma: Plasma) -> None:
    assert plasma.run("--timeout", "15").returncode == 0
    assert plasma.state() == {"available": True, "autolock": True, "timeout": 15}


def test_turning_it_on_with_zero_minutes_restores_a_delay(plasma: Plasma) -> None:
    (plasma.store / "Timeout").write_text("0\n")
    assert plasma.state()["autolock"] is False

    assert plasma.run("--set", "on").returncode == 0
    assert plasma.state() == {"available": True, "autolock": True, "timeout": 5}


@pytest.mark.parametrize(
    "args", [("--set", "tal vez"), ("--timeout", "0"), ("--timeout", "x"), ("--set",)]
)
def test_bad_arguments_write_nothing(plasma: Plasma, args: tuple[str, ...]) -> None:
    assert plasma.run(*args).returncode == 2
    assert list(plasma.store.iterdir()) == []


def test_a_locker_that_does_not_answer_is_reported(plasma: Plasma) -> None:
    plasma.add("qdbus6", FAKE_FAIL)

    result = plasma.run("--set", "off")

    assert result.returncode == 1
    assert "reiniciar la sesión" in result.stderr


def test_it_is_unavailable_in_niri(plasma: Plasma) -> None:
    result = plasma.run(NIRI_SOCKET="/tmp/niri.sock")  # noqa: S108
    assert json.loads(result.stdout)["available"] is False

    result = plasma.run("--set", "off", NIRI_SOCKET="/tmp/niri.sock")  # noqa: S108
    assert result.returncode == 1
    assert list(plasma.store.iterdir()) == []


def test_the_battery_texts() -> None:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    script = (MENU / "BatteryInfo.js").read_text(encoding="utf-8") + """
    process.stdout.write(JSON.stringify([
        duration(0), duration(2700), duration(7200), duration(7500),
        stateText(1, 0, 3600), stateText(2, 7500, 0), stateText(2, 0, 0),
        stateText(5, 0, 0),
        profileOptions(["balanced", "raro"]).map((o) => o.label),
        lockOptions(5).map((o) => o.key), lockOptions(7).map((o) => o.key)
    ]));
    """
    result = subprocess.run(  # noqa: S603
        [node, "-e", script], capture_output=True, text=True, timeout=30, check=False
    )

    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout) == [
        "", "45 min", "2 h", "2 h 5 min",
        "Cargando · 1 h para completarse", "En uso · quedan 2 h 5 min", "En uso",
        "Conectada, sin cargar",
        ["Equilibrado", "raro"],
        ["1", "5", "10", "15", "30"], ["1", "5", "7", "10", "15", "30"],
    ]


def test_every_bar_opens_the_panel() -> None:
    """Batería y perfil, en horizontal y vertical, y las dos barras dock."""
    bar = (BAR / "Bar.qml").read_text(encoding="utf-8")
    icons = (BAR / "BarDockStatusIcons.qml").read_text(encoding="utf-8")

    assert bar.count('openSecondMenu("energia")') == 4
    assert icons.count("onActivated: root.energyRequested()") == 2
    for name in ("BarDockHorizontal.qml", "BarDockVertical.qml"):
        dock = (BAR / name).read_text(encoding="utf-8")
        assert 'openSecondMenu("energia")' in dock


def test_the_second_menu_loads_the_panel() -> None:
    menu = (MENU / "SecondMenu.qml").read_text(encoding="utf-8")

    assert 'key: "energia"' in menu
    assert 'root.displayedCategory === "energia"' in menu
    assert "EnergyPanel {" in menu
