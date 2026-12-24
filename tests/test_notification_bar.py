"""La barra muestra las notificaciones (sin overlays aparte) sin desbordarse.

Cuando llega un aviso, la barra auto-oculta se revela para enseñar el chip.
El chip usa animaciones tipo Ambxst y limita su ancho al hueco libre antes de
los anillos/bandeja para que el texto no se desborde ni se solape.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
CHIP = REPOSITORY_ROOT / "modules" / "bar" / "NotificationChip.qml"
SHELL = REPOSITORY_ROOT / "shell.qml"


def test_the_bar_is_revealed_while_a_notification_is_active() -> None:
    contents = BAR.read_text(encoding="utf-8")

    assert "notificationVisible:" in contents
    assert "bar.notificationServer.trackedNotifications.values.length > 0" in contents
    assert '? "revealed"' in contents
    assert "BarSmartHide.smartStateFor(bar.anchored, bar.pointerOnBar, bar.windowNear)" in contents
    assert "doNotDisturb" in contents


def test_there_is_no_separate_notification_toast_overlay() -> None:
    shell = SHELL.read_text(encoding="utf-8")

    assert "NotificationToast" not in shell
    assert "NotificationToast" not in BAR.read_text(encoding="utf-8")
    assert not (REPOSITORY_ROOT / "modules" / "bar" / "NotificationToast.qml").exists()


def test_the_chip_animation_matches_the_ambxst_style() -> None:
    """El aviso entra en fundido y en su sitio, sin pop ni desliz vertical."""
    contents = CHIP.read_text(encoding="utf-8")

    assert "property real presence: active ? 1 : 0" in contents
    assert "opacity: presence" in contents
    assert "duration: root.active ? 280 : 150" in contents
    assert "easing.type: Easing.OutQuart" in contents
    assert "easing.overshoot" not in contents
    assert "scale:" not in contents
    assert "transform: Translate" not in contents
    assert "root.notification.expire()" in contents


def test_the_notification_text_is_clamped_to_the_available_space() -> None:
    bar = BAR.read_text(encoding="utf-8")
    chip = CHIP.read_text(encoding="utf-8")

    assert "notificationMaxWidth" in bar
    assert "notificationEdgeX" in bar
    assert "notificationOnRight" in bar
    assert "maxWidth: horizontalBar.notificationMaxWidth" in bar
    assert "function updateNotificationPlacement()" in bar
    assert "clockSlot" in bar
    assert "property int maxWidth: 260" in chip
    assert "readonly property int maxTextWidth" in chip
    assert "Math.min(root.maxWidth, content.implicitWidth + 16)" in chip
    assert "width: Math.min(root.maxTextWidth," in chip
    assert "function cleanText(value)" in chip
    assert "elide: Text.ElideRight" in chip
    assert "clip: true" in chip


def test_notifications_do_not_move_the_clock_or_cover_modules() -> None:
    bar = BAR.read_text(encoding="utf-8")

    center = bar[bar.index("id: centerCluster"):bar.index("id: rightCluster")]
    assert "NotificationChip" not in center, "el aviso no vive en la fila del reloj"
    assert "updateNotificationPlacement()" in bar
    assert "const leftSpace" in bar and "const rightSpace" in bar
    assert "notificationMaxWidth = Math.min(260" in bar
    assert "notificationOnRight = rightSpace >= leftSpace" in bar
