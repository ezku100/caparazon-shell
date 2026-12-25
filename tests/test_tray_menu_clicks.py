"""Contrato de clics en los menús de la bandeja (Steam/Vesktop/etc.).

El menú de bandeja es una tarjeta overlay de la pantalla: captura los clics
fuera de la tarjeta con su propio fondo y deja libre la franja de la barra
para cambiar de icono. La barra no lleva una capa modal propia que pudiera
quedar por encima de la tarjeta y bloquear el hover o los clics de sus filas.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
TRAY = REPOSITORY_ROOT / "modules" / "bar" / "Tray.qml"
TRAY_MENU = REPOSITORY_ROOT / "modules" / "bar" / "TrayMenu.qml"


def test_the_bar_does_not_cover_the_tray_popup_with_a_click_catcher() -> None:
    contents = BAR.read_text(encoding="utf-8")

    assert "menuClickCatcher" not in contents
    assert "active: bar.activeTrayMenu !== null" not in contents
    # Las barreras laterales de la propia barra se quedan para cerrar al
    # pulsar otro icono de la barra.
    assert contents.count("onClicked: bar.closeTrayMenu()") >= 2


def test_the_tray_menu_rows_handle_pointer_clicks() -> None:
    contents = TRAY_MENU.read_text(encoding="utf-8")

    assert "acceptedButtons: Qt.LeftButton" in contents
    assert "root.activateEntry(entry.modelData)" in contents
    assert "root.submenuRequested(entry.modelData, entry)" in contents
    assert "onHoveredChanged" in contents
    # El fondo de la tarjeta cierra al pulsar fuera; la máscara deja libre la
    # franja de la barra y la sombra no captura eventos.
    assert "onPressed: root.close()" in contents
    assert "intersection: Intersection.Subtract" in contents
    assert "mouse.accepted = true" in contents


def test_the_tray_opens_and_keeps_the_menu_alive_while_hovered() -> None:
    contents = TRAY.read_text(encoding="utf-8")

    assert "menuState: root.trayMenuState" in contents
    assert "hoverCloseTimer.stop()" in contents
    assert "if (trayHover.hovered || trayMenu.menuHovered" in contents
    assert "onPressAndHold:" in contents
