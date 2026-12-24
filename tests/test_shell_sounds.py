"""La shell suena: notificaciones, volumen y actualización con temas KDE.

El sonido de eventos usa los temas de sonido estándar (ocean,
freedesktop, oxygen o el que el usuario instale): scripts/playsound.sh
resuelve el evento según kdeglobals en cada reproducción, así que el
tema es dinámico. Este archivo comprueba que los tres ganchos existen y
que el interruptor de Configs manda.
"""

from __future__ import annotations

import stat
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SHELL_QML = REPOSITORY_ROOT / "shell.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"
PLAY_SOUND = REPOSITORY_ROOT / "scripts" / "playsound.sh"


def test_the_player_script_is_executable() -> None:
    """playsound.sh se invoca desde execDetached: necesita ejecución."""
    assert PLAY_SOUND.exists(), "falta scripts/playsound.sh"
    assert PLAY_SOUND.stat().st_mode & stat.S_IXUSR, (
        "playsound.sh no es ejecutable"
    )


def test_the_shell_wires_the_player_script() -> None:
    """shell.qml resuelve la ruta del script al estilo de openapp.sh."""
    contents = SHELL_QML.read_text(encoding="utf-8")

    assert "scripts/playsound.sh" in contents
    # Qt.resolvedUrl devuelve file:///: hay que convertirlo a ruta real.
    assert 'replace(/^file:\\/\\//, "")' in contents

    assert "function playEventSound(event, volume)" in contents
    assert "soundPrefs.enabled" in contents, (
        "el interruptor de Configs debe poder silenciar los sonidos"
    )
    assert "sound.json" in contents
    assert "watchChanges: true" in contents, (
        "cambiar el interruptor no debe exigir reiniciar la shell"
    )
    assert "property int notificationVolume: 100" in contents, (
        "el volumen de notificaciones se guarda en sound.json"
    )
    assert "soundPrefs.notificationVolume" in contents, (
        "las notificaciones deben sonar al volumen elegido"
    )


def test_notifications_sound_by_urgency() -> None:
    """Las críticas avisan y el resto notifica; no molestar calla todo."""
    contents = SHELL_QML.read_text(encoding="utf-8")

    assert "NotificationUrgency.Critical" in contents
    assert '"dialog-warning"' in contents
    assert '"message-new-instant"' in contents
    assert "doNotDisturb" in contents, (
        "no molestar debe silenciar también el sonido"
    )


def test_the_volume_sounds_once_per_gesture() -> None:
    """El sink por defecto agrupa los pasos seguidos en un solo click."""
    contents = SHELL_QML.read_text(encoding="utf-8")

    assert "Quickshell.Services.Pipewire" in contents
    assert "Pipewire.defaultAudioSink" in contents
    assert "onVolumeChanged" in contents
    assert '"audio-volume-change"' in contents
    # El antirrebote: un temporizador reiniciable, no un sonido por paso.
    assert "interval: 200" in contents
    assert "volumeSoundTimer.restart()" in contents


def test_the_update_sounds_outside_the_panel() -> None:
    """Los paneles son Loaders perezosos: el gancho vive en shell.qml."""
    contents = SHELL_QML.read_text(encoding="utf-8")

    assert "target: UpdateStatus" in contents
    assert "onPendingChanged" in contents
    assert '"completion-success"' in contents
    assert "onStateChanged" in contents
    assert '"dialog-error"' in contents


def test_the_panel_offers_the_sound_switch() -> None:
    """La tarjeta Shell de Configs apaga los sonidos y enseña el tema."""
    contents = PANEL.read_text(encoding="utf-8")

    assert 'label: "Sonidos de eventos"' in contents
    assert '"Tema: " + root.soundTheme' in contents
    assert "parseSoundTheme" in contents
    assert "[Sounds]" in contents
    # El tema se lee de kdeglobals con vigilancia: cambiarlo en Plasma se
    # refleja sin reiniciar.
    assert "kdeglobals" in contents
    assert "setSoundsEnabled" in contents
    assert '"caparazon-state", "set"' in contents
    assert '"/sound.json"' in contents
    assert "python3" not in contents
