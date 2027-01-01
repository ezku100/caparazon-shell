"""Aislamiento común: ningún test habla con la sesión D-Bus del usuario."""

from __future__ import annotations

import pytest


@pytest.fixture(autouse=True)
def _no_session_bus(monkeypatch: pytest.MonkeyPatch) -> None:
    """Apunta el bus de sesión a un socket inexistente.

    Varios tests anteponen binarios falsos al PATH real. Si a uno le falta el
    qdbus falso, el CLI encontraría el del sistema y podría cerrar la sesión.
    """
    monkeypatch.setenv("DBUS_SESSION_BUS_ADDRESS", "unix:path=/nonexistent/bus")
