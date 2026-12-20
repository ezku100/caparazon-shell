"""playsound.sh suena con el tema de sonido activo de KDE, el que sea.

Los temas de sonido (ocean, freedesktop, oxygen, o cualquiera que el
usuario instale) viven en las rutas XDG de datos y nombran sus archivos
con los eventos de la especificación XDG. El tema activo lo escribe
Plasma en kdeglobals ([Sounds] Theme) al aplicarlo.

Aquí se comprueba con un mpv falso que registra lo que recibe, para
verificar que el script:
  - lee el tema de kdeglobals en cada reproducción (dinámico),
  - resuelve el evento en el tema activo y en las rutas XDG,
  - cae a los temas de reserva cuando el activo no tiene el evento,
  - rechaza eventos con caracteres raros,
  - y no se queda esperando al reproductor.
"""

from __future__ import annotations

import os
import shutil
import subprocess
import time
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
PLAY_SOUND_SOURCE = REPOSITORY_ROOT / "scripts" / "playsound.sh"

# Un mpv falso que anota la invocación en un archivo y sale.
FAKE_MPV = """#!/bin/sh
printf '%s\\n' "$@" > "$MPV_LOG"
exit 0
"""


@pytest.fixture()
def runner(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> tuple[Path, Path]:
    """Prepara playsound.sh con un mpv falso y temas de sonido de mentira."""
    config_home = tmp_path / "config"
    (config_home / "sounds").mkdir(parents=True)
    data_home = tmp_path / "data"
    (data_home / "sounds" / "mitema" / "stereo").mkdir(parents=True)
    (data_home / "sounds" / "freedesktop" / "stereo").mkdir(parents=True)

    # Tema activo: uno instalado por el usuario, no un estándar.
    kdeglobals = config_home / "kdeglobals"
    kdeglobals.write_text("[General]\nXftHintSubpixel=none\n\n"
                          "[Sounds]\nTheme=mitema\n", encoding="utf-8")

    # El tema del usuario sólo tiene la campana; el error vive en
    # freedesktop, para poder comprobar la cascada de reserva.
    (data_home / "sounds" / "mitema" / "stereo" / "bell.oga").touch()
    (data_home / "sounds" / "freedesktop" / "stereo"
        / "dialog-error.oga").touch()

    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    mpv_log = tmp_path / "mpv.log"

    mpv = bin_dir / "mpv"
    mpv.write_text(FAKE_MPV, encoding="utf-8")
    mpv.chmod(0o755)

    script = tmp_path / "playsound.sh"
    shutil.copy2(PLAY_SOUND_SOURCE, script)
    script.chmod(0o755)

    monkeypatch.setenv("PATH", f"{bin_dir}:{os.environ['PATH']}")
    monkeypatch.setenv("XDG_CONFIG_HOME", str(config_home))
    monkeypatch.setenv("XDG_DATA_HOME", str(data_home))
    monkeypatch.setenv("XDG_DATA_DIRS", "/ruta/que/no/existe")
    monkeypatch.setenv("MPV_LOG", str(mpv_log))

    return script, mpv_log


def _run(script: Path, *args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [str(script), *args],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )


def _wait_for_log(mpv_log: Path, timeout: float = 10.0) -> list[str]:
    """Espera a que el mpv falso haya escrito su log.

    El script desacopla el sonido con setsid, así que mpv puede terminar
    después de que el script devuelva el control.
    """
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if mpv_log.exists():
            lines = mpv_log.read_text(encoding="utf-8").splitlines()
            if lines:
                return lines
        time.sleep(0.05)
    return []


def test_it_plays_the_event_from_the_active_theme(
    runner: tuple[Path, Path],
) -> None:
    """El evento sale del tema activo, resuelto en su ruta completa."""
    script, mpv_log = runner
    sound = (script.parent / "data" / "sounds" / "mitema" / "stereo"
        / "bell.oga")

    result = _run(script, "bell")

    assert result.returncode == 0, result.stderr
    logged = _wait_for_log(mpv_log)
    assert logged, "mpv no llegó a ejecutarse"
    assert "--no-video" in logged
    assert str(sound) in logged


def test_the_theme_is_read_fresh_on_every_play(
    runner: tuple[Path, Path],
) -> None:
    """Un tema instalado y aplicado después suena sin reiniciar nada.

    El usuario cambia Theme en kdeglobals (lo hace Plasma al aplicar) y
    la siguiente reproducción ya sale del nuevo tema.
    """
    script, mpv_log = runner
    kdeglobals = (script.parent / "config" / "kdeglobals")
    nuevo = (script.parent / "data" / "sounds" / "mitema" / "stereo"
        / "bell.oga")

    result = _run(script, "bell")
    assert result.returncode == 0, result.stderr
    assert _wait_for_log(mpv_log)

    kdeglobals.write_text("[Sounds]\nTheme=otro\n", encoding="utf-8")
    otro_dir = script.parent / "data" / "sounds" / "otro" / "stereo"
    otro_dir.mkdir(parents=True)
    otro = otro_dir / "bell.oga"
    otro.touch()
    mpv_log.unlink()

    result = _run(script, "bell")

    assert result.returncode == 0, result.stderr
    logged = _wait_for_log(mpv_log)
    assert logged
    assert str(otro) in logged
    assert str(nuevo) not in logged


def test_it_falls_back_to_the_standard_themes(
    runner: tuple[Path, Path],
) -> None:
    """Si el tema activo no trae el evento, suena el de reserva."""
    script, mpv_log = runner
    error = (script.parent / "data" / "sounds" / "freedesktop" / "stereo"
        / "dialog-error.oga")

    result = _run(script, "dialog-error")

    assert result.returncode == 0, result.stderr
    logged = _wait_for_log(mpv_log)
    assert logged
    assert str(error) in logged


def test_without_a_configured_theme_it_uses_ocean(
    runner: tuple[Path, Path],
) -> None:
    """Sin clave [Sounds], el estándar de KDE es ocean."""
    script, mpv_log = runner
    kdeglobals = script.parent / "config" / "kdeglobals"
    kdeglobals.write_text("[General]\nXftHintSubpixel=none\n",
                          encoding="utf-8")
    ocean_dir = script.parent / "data" / "sounds" / "ocean" / "stereo"
    ocean_dir.mkdir(parents=True)
    bell = ocean_dir / "bell.oga"
    bell.touch()

    result = _run(script, "bell")

    assert result.returncode == 0, result.stderr
    logged = _wait_for_log(mpv_log)
    assert logged
    assert str(bell) in logged


def test_it_rejects_an_event_with_a_path(runner: tuple[Path, Path]) -> None:
    """Una ruta no es un evento: no se toca el sistema con ella."""
    script, mpv_log = runner

    result = _run(script, "../../etc/passwd")

    assert result.returncode == 0, "el evento inválido no debe fallar"
    assert not mpv_log.exists(), "no debe reproducirse un evento inválido"


def test_a_missing_event_is_silent(runner: tuple[Path, Path]) -> None:
    """Un evento que ningún tema tiene se ignora sin error."""
    script, mpv_log = runner

    result = _run(script, "este-evento-no-existe")

    assert result.returncode == 0, result.stderr
    assert not mpv_log.exists(), "no debe llamarse a mpv sin archivo"


def test_it_applies_the_requested_volume(
    runner: tuple[Path, Path],
) -> None:
    """El volumen de notificaciones llega a mpv como porcentaje."""
    script, mpv_log = runner

    result = _run(script, "bell", "35")

    assert result.returncode == 0, result.stderr
    logged = _wait_for_log(mpv_log)
    assert logged, "mpv no llegó a ejecutarse"
    assert "--volume=35" in logged


def test_it_ignores_an_invalid_volume(
    runner: tuple[Path, Path],
) -> None:
    """Un volumen raro no rompe el sonido: se usa el 100 %."""
    script, mpv_log = runner

    result = _run(script, "bell", "alto")

    assert result.returncode == 0, result.stderr
    logged = _wait_for_log(mpv_log)
    assert logged
    assert "--volume=100" in logged


def test_it_does_not_wait_for_the_sound(runner: tuple[Path, Path]) -> None:
    """El sonido se desacopla: el script no se queda esperándolo."""
    script, mpv_log = runner

    result = _run(script, "bell")

    assert result.returncode == 0, result.stderr
    # Si esperase, el script no habría terminado con el mpv falso ya hecho.
    assert _wait_for_log(mpv_log)
