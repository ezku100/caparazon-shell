"""Contrato: ActiveWindowService habla con caparazon-wm (windows/watch-windows)."""

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SERVICE = REPOSITORY_ROOT / "modules" / "bar" / "ActiveWindowService.qml"
CLI = REPOSITORY_ROOT / "backend" / "cmd" / "caparazon-wm"


def test_active_window_service_uses_cli() -> None:
    contents = SERVICE.read_text(encoding="utf-8")
    assert '"caparazon-wm"' in contents
    assert '"watch-windows"' in contents


def test_active_window_service_has_no_kwin_journal() -> None:
    contents = SERVICE.read_text(encoding="utf-8")
    assert "journalctl" not in contents
    assert "KWinActiveTitle" not in contents
    assert "_COMM=kwin_wayland" not in contents


def test_active_window_service_keeps_public_api() -> None:
    contents = SERVICE.read_text(encoding="utf-8")
    assert "property string appId" in contents
    assert "property string title" in contents
    assert "property var windowAppIds" in contents


def test_watcher_restarts_with_backoff_after_exit() -> None:
    contents = SERVICE.read_text(encoding="utf-8")
    watcher = contents[contents.index("id: watcher\n"):]

    assert "id: watcherRestart" in contents
    assert "property int watcherRetryDelay: 1000" in contents
    assert "repeat: false" in contents
    assert "onExited:" in watcher
    assert "watcherRestart.restart()" in watcher
    assert "Math.min(root.watcherRetryDelay * 2, 30000)" in watcher
    assert "watcher.running = true" in contents


def test_cli_has_windows_subcommands() -> None:
    contents = "\n".join(
        path.read_text(encoding="utf-8")
        for path in sorted(CLI.glob("*.go"))
    )
    assert 'case "windows":' in contents
    assert 'case "watch-windows":' in contents
    assert "func windowsState" in contents
