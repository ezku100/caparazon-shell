"""Contrato: WorkspacesService habla con caparazon-wm, no con KWin."""

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SERVICE = REPOSITORY_ROOT / "modules" / "bar" / "WorkspacesService.qml"


def test_workspaces_service_uses_cli() -> None:
    contents = SERVICE.read_text(encoding="utf-8")
    assert '"caparazon-wm"' in contents
    assert '"workspaces"' in contents
    assert '"watch-workspaces"' in contents


def test_workspaces_service_has_no_kwin_direct() -> None:
    contents = SERVICE.read_text(encoding="utf-8")
    assert "org.kde.KWin" not in contents
    assert "dbus-monitor" not in contents
    assert "VirtualDesktopManager" not in contents


def test_the_service_only_falls_back_to_the_cache_when_the_cli_failed() -> None:
    """El caché local es para cuando el CLI falla, no para pisar su estado.

    Sin esta puerta, una sesión de niri cuyo CLI responde vacío pintaba los
    seis escritorios que el daemon de KDE dejó hace días en el caché.
    """
    contents = SERVICE.read_text(encoding="utf-8")

    assert "property bool queryOk: false" in contents
    assert "root.queryOk = true" in contents
    assert "(root.queryOk ? [] : stateAdapter.desktops)" in contents
    assert '(root.queryOk ? "" : stateAdapter.current)' in contents
    assert "if (root.queryOk)" in contents


def test_workspaces_service_keeps_public_api() -> None:
    contents = SERVICE.read_text(encoding="utf-8")
    assert "readonly property var desks" in contents
    assert "readonly property string currentId" in contents
    assert "function occupiedIds(" in contents
    assert "function screenCurrentId(" in contents
    assert "function refresh(" in contents


def test_workspaces_service_exposes_desktops_for_screen() -> None:
    contents = SERVICE.read_text(encoding="utf-8")
    assert "function desksForScreen(" in contents
    assert "perOutputDesktops" in contents


def test_workspaces_watcher_restarts_with_backoff_after_exit() -> None:
    contents = SERVICE.read_text(encoding="utf-8")
    watcher = contents[contents.index("id: watcher\n"):]

    assert "id: watcherRestart" in contents
    assert "property int watcherRetryDelay: 1000" in contents
    assert "repeat: false" in contents
    assert "onExited:" in watcher
    assert "watcherRestart.restart()" in watcher
    assert "Math.min(root.watcherRetryDelay * 2, 30000)" in watcher
    assert "watcher.running = true" in contents


def test_workspaces_pager_uses_screen_desktops() -> None:
    pager = (REPOSITORY_ROOT / "modules" / "bar" / "Workspaces.qml").read_text(
        encoding="utf-8"
    )
    assert "service.desksForScreen(root.screenName)" in pager
