"""Hora discreta en el filo mientras la barra dinámica está oculta.

Es una opción apagada de fábrica: una muesca pequeña y translúcida en el
centro del borde donde vive la barra. No recibe el puntero, así que los clics
llegan a la ventana de debajo.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
LAYOUT = REPOSITORY_ROOT / "theme" / "ShellLayout.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
NOTCH = REPOSITORY_ROOT / "modules" / "bar" / "ClockNotch.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"


def read(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def notch_loader() -> str:
    contents = read(BAR)
    block = contents[contents.index("id: clockNotch") :]
    return block[: block.index("ClockNotch {") + 200]


def test_the_notch_is_off_by_default_and_is_saved() -> None:
    contents = read(LAYOUT)

    assert contents.count("property bool barClockNotch: false") == 2
    assert '\\"barClockNotch\\":" + (root.barClockNotch ? "true" : "false")' in contents
    assert "root.barClockNotch = adapter.barClockNotch === true;" in contents
    assert "onBarClockNotchChanged: if (!root.syncing) root.save()" in contents


def test_the_notch_only_exists_with_a_dynamic_bar() -> None:
    """Anclada, la barra ya muestra la hora. Apagada, no debe costar nada."""
    assert "active: ShellLayout.barClockNotch && !bar.anchored" in notch_loader()


def test_the_notch_gives_way_to_the_bar() -> None:
    assert "opacity: 1 - bar.reveal" in notch_loader()


def test_the_notch_never_takes_the_pointer() -> None:
    contents = read(NOTCH)

    for handler in ("MouseArea", "HoverHandler", "TapHandler"):
        assert handler not in contents


def test_the_notch_uses_the_same_hours_as_the_clock() -> None:
    contents = read(NOTCH)

    assert "clock.date.getHours() % 12" in contents
    assert "precision: SystemClock.Minutes" in contents


def test_the_panel_offers_the_switch_only_for_a_dynamic_bar() -> None:
    contents = read(PANEL)
    row = contents[contents.index('label: "Hora siempre visible"') - 200 :][:800]

    # Con el aviso del Modo Marea no queda sitio, y ahí la barra va anclada.
    assert (
        'visible: root.configuring === "bar" && !ShellLayout.mareaActive' in row
    )
    assert "available: !ShellLayout.effectiveBarAnchored" in row
    assert "ShellLayout.setBarClockNotch(!ShellLayout.barClockNotch)" in row
