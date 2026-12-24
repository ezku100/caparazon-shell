"""El caché de ventanas no debe cruzar reinicios del equipo.

Al arrancar, ~/.cache/ezku-desktops.json todavía contiene las ventanas de la
sesión anterior. El dock las mostraba hasta que se abría una app nueva. El
caché lleva la marca del arranque (bootId) y el puente reintenta su primer
push por si KWin carga el script antes que el demonio.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
CLI = REPOSITORY_ROOT / "backend" / "cmd" / "caparazon-wm"
DAEMON = REPOSITORY_ROOT / "backend" / "cmd" / "ezku-desktops-daemon"
BRIDGE = (
    REPOSITORY_ROOT
    / "integration"
    / "kwin"
    / "ezkudesktops"
    / "contents"
    / "code"
    / "main.js"
)


def test_cli_has_boot_freshness_guard() -> None:
    contents = "\n".join(
        path.read_text(encoding="utf-8")
        for path in sorted(CLI.glob("*.go"))
    )
    assert "func windowsCacheIsCurrent" in contents
    assert "kdeutil.ReadBootID" in contents
    # windowsState corta antes de leer active/windows si el caché es viejo
    body = contents[contents.index("func windowsState") :]
    assert "windowsCacheIsCurrent(path, data)" in body
    assert '"appId":  ""' in body or '"appId": ""' in body


def test_daemon_stamps_boot_and_drops_old_windows() -> None:
    contents = DAEMON.joinpath("main.go").read_text(encoding="utf-8")
    assert '"bootId":            bootID()' in contents or '"bootId": bootID()' in contents
    assert 'delete(data, "windows")' in contents
    assert 'delete(data, "active")' in contents


def test_bridge_retries_the_initial_push() -> None:
    contents = BRIDGE.read_text(encoding="utf-8")
    assert "bootPushTimer" in contents
    assert "bootPushAttempts" in contents
    # deja de reintentar en algún momento; no es un bucle eterno
    assert "bootPushAttempts > 20" in contents
