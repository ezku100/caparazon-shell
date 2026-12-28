"""La hora de la columna vertical lleva dos dígitos siempre.

A las 9 la columna mostraba "9": al pasar a las 10 el ancho cambiaba y la
hora no quedaba alineada con los minutos.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
CLOCK = REPOSITORY_ROOT / "modules" / "bar" / "Clock.qml"


def test_the_vertical_hour_is_padded_to_two_digits() -> None:
    contents = CLOCK.read_text(encoding="utf-8")

    assert 'String(root.hour12).padStart(2, "0")' in contents


def test_the_horizontal_clock_keeps_its_single_digit_hour() -> None:
    """En la fila el formato "h:mm AP" no cambia."""
    contents = CLOCK.read_text(encoding="utf-8")

    assert '"h:mm AP"' in contents


def test_the_capture_pill_floats_in_a_bubble_in_the_vertical_bar_dock() -> None:
    """La cápsula de captura/grabación es más alta que la ranura del reloj
    y se encimaba sobre la columna; en la Barra dock vertical vive en una
    burbuja hacia el interior, como la bandeja, y el reloj se queda.
    """
    contents = CLOCK.read_text(encoding="utf-8")

    assert "readonly property bool capturePopupMode: root.vertical && root.barDock" in contents
    assert "parent: root.capturePopupMode ? capturePopupBody : root" in contents
    assert "visible: root.captureMode && root.capturePopupMode" in contents
    slot = (REPOSITORY_ROOT / "modules" / "bar"
            / "BarDockClockSlot.qml").read_text(encoding="utf-8")
    assert "barDock: true" in slot
    assert "captureOpen" in slot


def test_the_capture_bubble_stays_while_the_pointer_is_inside() -> None:
    """Dejar el ratón sobre el icono de captura no cierra la burbuja ni
    hace parpadear el globo al pasar de un icono a otro.
    """
    contents = CLOCK.read_text(encoding="utf-8")

    assert "autoExit.stop();" in contents
    assert "if (root.tipVisible)" in contents
