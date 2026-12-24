"""Contrato de la ocultación inteligente de barra y dock por ventanas."""

from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path

from tests.support.backend import backend_binary

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SERVICE = REPOSITORY_ROOT / "modules" / "bar" / "ActiveWindowService.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
DOCK = REPOSITORY_ROOT / "modules" / "dock" / "Dock.qml"
THEME = REPOSITORY_ROOT / "theme" / "Theme.qml"
SHELL = REPOSITORY_ROOT / "shell.qml"
BRIDGE = (
    REPOSITORY_ROOT
    / "integration"
    / "kwin"
    / "ezkudesktops"
    / "contents"
    / "code"
    / "main.js"
)
CLI = backend_binary("caparazon-wm")


def _windows(home: Path) -> dict[str, object]:
    env = os.environ.copy()
    env["HOME"] = str(home)
    result = subprocess.run(
        [str(CLI), "windows"],
        capture_output=True,
        text=True,
        env=env,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def _boot_id() -> str:
    try:
        return Path("/proc/sys/kernel/random/boot_id").read_text(
            encoding="utf-8"
        ).strip()
    except OSError:
        return ""


def test_theme_declares_the_smart_hide_margin() -> None:
    contents = THEME.read_text(encoding="utf-8")
    assert "smartHideMargin: 24" in contents


def test_active_window_service_publishes_window_geometry() -> None:
    contents = SERVICE.read_text(encoding="utf-8")
    assert "property var windows" in contents
    assert "root.windows = Array.isArray(doc.windows) ? doc.windows : []" in contents


def test_shell_passes_windows_to_bar_and_dock() -> None:
    contents = SHELL.read_text(encoding="utf-8")
    # Barra, dock y capa de esquinas de pantalla (que las usa para ocultarse
    # en fullscreen) reciben la misma lista de ventanas.
    assert contents.count("windows: activeWindowService.windows") == 3
    assert "ScreenCorners {" in contents


def test_bar_and_dock_use_the_proximity_calculation() -> None:
    bar = BAR.read_text(encoding="utf-8")
    assert (
        "BarSmartHide.anyWindowNear(bar.proximityMetrics, bar.windows, "
        "Theme.smartHideMargin)"
    ) in bar
    assert (
        "BarSmartHide.smartStateFor(bar.anchored, bar.pointerOnBar, bar.windowNear)"
    ) in bar
    assert "barWidthFrac: ShellLayout.effectiveBarWidth" in bar

    dock = DOCK.read_text(encoding="utf-8")
    assert (
        "DockSmartHide.anyWindowNear(dock.proximityMetrics, dock.windows, "
        "Theme.smartHideMargin)"
    ) in dock
    assert (
        "DockSmartHide.smartStateFor(dock.dockPinned, dock.pointerOnDock, "
        "dock.windowNear)"
    ) in dock


def test_kwin_bridge_publishes_window_records_while_moving() -> None:
    contents = BRIDGE.read_text(encoding="utf-8")
    assert "frameGeometry" in contents
    assert "function windowRecords" in contents
    assert "windows: windowRecords()" in contents
    assert '"frameGeometryChanged"' in contents
    assert '"moveResizedChanged"' in contents
    assert "scheduleGeometryPush" in contents
    assert "covering" not in contents


def test_cli_exposes_the_window_records_for_smart_hide(tmp_path: Path) -> None:
    cache = tmp_path / ".cache" / "ezku-desktops.json"
    cache.parent.mkdir(parents=True)
    cache.write_text(
        json.dumps(
            {
                "bootId": _boot_id(),
                "active": {"class": "kitty", "caption": "Terminal"},
                "windows": [
                    {
                        "class": "kitty",
                        "title": "Terminal",
                        "x": 100,
                        "y": 20,
                        "width": 800,
                        "height": 500,
                        "output": "DP-2",
                        "minimized": False,
                        "visible": True,
                        "active": True,
                    },
                    {"class": "legacy", "title": "Sin geometría"},
                ],
            }
        ),
        encoding="utf-8",
    )
    state = _windows(tmp_path)

    assert state["appIds"] == ["kitty", "legacy"]
    assert state["windows"] == [
        {
            "appId": "kitty",
            "title": "Terminal",
            "x": 100,
            "y": 20,
            "width": 800,
            "height": 500,
            "output": "DP-2",
            "minimized": False,
            "visible": True,
            "active": True,
        }
    ]
