"""Funciones inspiradas en Ryoku portadas a Caparazón Shell.

Por ahora cubre la acción «Suspender» del menú de sesión y su icono, además de
comprobar que el levantamiento de Ryoku queda documentado.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
POWER_MENU = REPOSITORY_ROOT / "modules" / "bar" / "PowerMenu.qml"
BAR_ICONS = REPOSITORY_ROOT / "modules" / "icons" / "BarIcons.js"
SURVEY = REPOSITORY_ROOT / "docs" / "ryoku-survey.md"


def test_power_menu_offers_suspend() -> None:
    contents = POWER_MENU.read_text(encoding="utf-8")

    assert 'key: "suspend"' in contents
    assert '"suspend": "おやすみ"' in contents
    assert 'key === "suspend"' in contents
    assert '["systemctl", "suspend"]' in contents
    # Conserva las acciones existentes y el farewell.
    for key in ("lock", "logout", "shutdown", "reboot"):
        assert f'key: "{key}"' in contents
    assert "farewellMessages" in contents


def test_suspend_has_theme_icon_fallbacks() -> None:
    icons = BAR_ICONS.read_text(encoding="utf-8")

    assert '"suspend": ["system-suspend"' in icons
    assert "system-suspend-hibernate" in icons


def test_ryoku_survey_is_present() -> None:
    contents = SURVEY.read_text(encoding="utf-8")

    assert "Ryoku" in contents
    assert "Top 1" in contents
    assert "GPL-3.0" in contents
