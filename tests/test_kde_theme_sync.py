"""Pruebas de la sincronización de los temas de KDE con GTK."""

from __future__ import annotations

import os
import subprocess
from pathlib import Path

from tests.support.backend import backend_binary

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
CLI = backend_binary("caparazon-wm")


def _run_sync(config_home: Path) -> subprocess.CompletedProcess[str]:
    env = os.environ.copy()
    env["XDG_CONFIG_HOME"] = str(config_home)
    return subprocess.run(
        [str(CLI), "kde-theme-sync"],
        capture_output=True,
        text=True,
        env=env,
        timeout=30,
        check=False,
    )


def test_kde_theme_sync_pushes_icons_and_cursor_to_gtk(tmp_path: Path) -> None:
    config_home = tmp_path / "config"
    config_home.mkdir()
    (config_home / "kdeglobals").write_text(
        "[Icons]\nTheme=Tela-dark\n\n[Cursor]\ntheme=Breeze_Cursor\n",
        encoding="utf-8",
    )

    result = _run_sync(config_home)

    assert result.returncode == 0, result.stderr
    for version in ("gtk-3.0", "gtk-4.0"):
        contents = (config_home / version / "settings.ini").read_text(
            encoding="utf-8"
        )
        assert "gtk-icon-theme-name=Tela-dark" in contents
        assert "gtk-cursor-theme-name=Breeze_Cursor" in contents


def test_kde_theme_sync_keeps_other_gtk_settings(tmp_path: Path) -> None:
    config_home = tmp_path / "config"
    gtk3 = config_home / "gtk-3.0"
    gtk3.mkdir(parents=True)
    (config_home / "kdeglobals").write_text(
        "[Icons]\nTheme=Tela-dark\n", encoding="utf-8"
    )
    (gtk3 / "settings.ini").write_text(
        "[Settings]\ngtk-theme-name=Adwaita\ngtk-icon-theme-name=Old\n",
        encoding="utf-8",
    )

    result = _run_sync(config_home)

    assert result.returncode == 0, result.stderr
    contents = (gtk3 / "settings.ini").read_text(encoding="utf-8")
    assert "gtk-theme-name=Adwaita" in contents
    assert "gtk-icon-theme-name=Tela-dark" in contents
    assert "gtk-icon-theme-name=Old" not in contents


def test_kde_theme_sync_without_kdeglobals_is_a_noop(tmp_path: Path) -> None:
    config_home = tmp_path / "config"
    config_home.mkdir()

    result = _run_sync(config_home)

    assert result.returncode == 0, result.stderr
    assert not (config_home / "gtk-3.0" / "settings.ini").exists()
