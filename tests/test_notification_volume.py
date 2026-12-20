"""El volumen de las notificaciones se elige en Calendario y persiste.

La categoría Calendario (notificaciones/eventos) esconde el volumen tras un
botón de altavoz en el título del historial: al pulsarlo se despliega un
deslizador compacto. La elección se guarda en ~/.config/caparazon/sound.json,
junto al interruptor de sonidos, y shell.qml la lee en cada notificación.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
CALENDAR = REPOSITORY_ROOT / "modules" / "secondmenu" / "CalendarPanel.qml"
HISTORY = REPOSITORY_ROOT / "modules" / "secondmenu" / "NotificationHistory.qml"
SETTINGS = (
    REPOSITORY_ROOT / "modules" / "secondmenu" / "NotificationSoundSettings.qml"
)
SHELL_QML = REPOSITORY_ROOT / "shell.qml"


def test_calendar_offers_a_hidden_notification_volume_slider() -> None:
    panel = CALENDAR.read_text(encoding="utf-8")
    history = HISTORY.read_text(encoding="utf-8")

    assert "NotificationSoundSettings" in panel
    assert "DropdownChoice" not in panel, "el volumen ya no es un desplegable"
    assert "showVolumeControl: true" in panel
    assert "volume: notificationSound.volume" in panel
    assert "notificationSound.setVolume(value)" in panel
    # El control vive escondido en el historial, no como fila fija del panel.
    assert "soundRow" not in panel
    assert "- switchRow.height\n                    - 2 * rightColumn.spacing" in panel

    assert "property bool volumeOpen: false" in history
    assert "id: volumeButton" in history
    assert "onClicked: root.volumeOpen = !root.volumeOpen" in history
    assert "id: volumeRow" in history
    assert "height: root.volumeOpen ? 28 : 0" in history
    assert "opacity: root.volumeOpen ? 1 : 0" in history
    assert "Behavior on height" in history
    assert "Behavior on opacity" in history
    assert "duration: 180" in history, "el desplegable se anima al aparecer"
    assert "SettingSlider" in history
    assert 'label: "Volumen"' in history
    assert "suffix: \" %\"" in history
    assert "onCommitted:" in history
    assert "anchors.top: volumeRow.bottom" in history, (
        "la lista debe dejar sitio al deslizador cuando se abre"
    )


def test_the_volume_lives_in_the_shared_sound_config() -> None:
    settings = SETTINGS.read_text(encoding="utf-8")

    assert 'ThemeStyle.configDir + "/sound.json"' in settings
    assert "notificationVolume" in settings
    assert "property int volume: 100" in settings
    assert "os.replace(tmp, path)" in settings, (
        "la escritura debe ser atómica como el resto de preferencias"
    )
    assert "data = loaded" in settings, (
        "el parche debe conservar enabled y claves futuras"
    )
    assert "watchChanges: true" in settings
    assert "Math.max(0, Math.min(100, number))" in settings, (
        "el volumen se limita a 0..100"
    )


def test_the_shell_plays_notifications_at_the_saved_volume() -> None:
    contents = SHELL_QML.read_text(encoding="utf-8")

    assert "property int notificationVolume: 100" in contents
    assert "soundPrefs.notificationVolume" in contents
    assert '"message-new-instant"' in contents
    assert '"dialog-warning"' in contents
    # Los demás sonidos siguen al 100 %: playEventSound no recibe volumen.
    assert '"audio-volume-change"' in contents
