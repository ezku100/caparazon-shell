"""openapp.sh lanza la app找到 su .desktop, pase lo que pase.

Es el script que usan el dock y el menú central para abrir una aplicación.
El fallo que arregla: `gio launch <id>` trata el id como una RUTA, así que
buscaba "./app.desktop" en el directorio actual y la app no abría nunca.

Aquí se comprueba con un `gio` falso que registra lo que recibe, para
verificar que el script:
  - encuentra el .desktop en las rutas de aplicaciones (incluidas Flatpak),
  - le pasa a gio la RUTA completa, no el id pelado,
  - rechaza las entradas con caracteres raros,
  - y no se queda esperando a la app (AppImageincluded).
"""

from __future__ import annotations

import os
import shutil
import subprocess
import textwrap
import time
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
OPEN_APP_SOURCE = REPOSITORY_ROOT / "modules" / "secondmenu" / "openapp.sh"

# Un gio falso que anota la invocación en un archivo y sale. Si hay
# GIO_ENV_LOG, también registra el entorno X11 que hereda (XAUTHORITY y
# DISPLAY): es lo que el script reconstruye antes de lanzar.
FAKE_GIO = """#!/bin/sh
if [ -n "${GIO_ENV_LOG:-}" ]; then
    printf 'XAUTHORITY=%s\\nDISPLAY=%s\\n' "${XAUTHORITY:-}" "${DISPLAY:-}" \\
        > "$GIO_ENV_LOG"
fi
printf '%s\\n' "$@" > "$GIO_LOG"
exit 0
"""

# Un systemd-run falso: anota la invocación y ejecuta el comando real,
# igual que hace el de verdad con --scope.
FAKE_SYSTEMD_RUN = """#!/bin/sh
printf '%s\\n' "$@" > "$SYSTEMD_RUN_LOG"
for arg in "$@"; do
    case $arg in --*) shift ;; *) break ;; esac
done
exec "$@"
"""


@pytest.fixture()
def runner(tmp_path: Path, monkeypatch: pytest.MonkeyPatch) -> tuple[Path, Path]:
    """Prepara un openapp.sh con un gio falso delante en el PATH."""
    data_home = tmp_path / "data"
    apps = data_home / "applications"
    apps.mkdir(parents=True)

    bin_dir = tmp_path / "bin"
    bin_dir.mkdir()
    gio_log = tmp_path / "gio.log"

    gio = bin_dir / "gio"
    gio.write_text(FAKE_GIO, encoding="utf-8")
    gio.chmod(0o755)

    systemd_run = bin_dir / "systemd-run"
    systemd_run.write_text(FAKE_SYSTEMD_RUN, encoding="utf-8")
    systemd_run.chmod(0o755)

    script = tmp_path / "openapp.sh"
    shutil.copy2(OPEN_APP_SOURCE, script)
    script.chmod(0o755)

    monkeypatch.setenv("PATH", f"{bin_dir}:{os.environ['PATH']}")
    monkeypatch.setenv("XDG_DATA_HOME", str(data_home))
    monkeypatch.setenv("GIO_LOG", str(gio_log))
    monkeypatch.setenv("GIO_ENV_LOG", str(tmp_path / "gio-env.log"))
    monkeypatch.setenv("SYSTEMD_RUN_LOG", str(tmp_path / "systemd-run.log"))
    # Que no aparezca el /usr/share/applications real del sistema.
    monkeypatch.setenv("HOME", str(tmp_path / "home"))

    return script, gio_log


def _run(script: Path, *args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [str(script), *args],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )


def _wait_for_log(gio_log: Path, timeout: float = 10.0) -> list[str]:
    """Espera a que el gio falso haya escrito su log.

    El script desacopla la app con setsid, así que gio puede terminar
    después de que el script devuelva el control.
    """
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if gio_log.exists():
            lines = gio_log.read_text(encoding="utf-8").splitlines()
            if lines:
                return lines
        time.sleep(0.05)
    return []


def test_it_passes_the_full_path_to_gio(runner: tuple[Path, Path]) -> None:
    """gio recibe la ruta completa, que sí sabe resolver."""
    script, gio_log = runner
    app = script.parent / "data" / "applications" / "nuvio.desktop"
    app.write_text("[Desktop Entry]\nName=Nuvio\nExec=/opt/nuvio/bin/Nuvio\n", encoding="utf-8")

    result = _run(script, "nuvio.desktop")

    assert result.returncode == 0, result.stderr
    logged = _wait_for_log(gio_log)
    assert logged, "gio no llegó a ejecutarse"
    assert logged[0] == "launch"
    assert logged[1] == str(app), (
        f"gio necesita la ruta completa del .desktop, recibió {logged[1]!r}"
    )


def test_it_finds_the_entry_in_the_flatpak_exports(runner: tuple[Path, Path]) -> None:
    """Las entradas de Flatpak viven fuera de las rutas XDG estándar."""
    script, gio_log = runner
    exports = script.parent / "data" / "flatpak" / "exports" / "share" / "applications"
    exports.mkdir(parents=True)
    app = exports / "it.mijorus.gearlever.desktop"
    app.write_text("[Desktop Entry]\nName=Gear Lever\n", encoding="utf-8")

    result = _run(script, "it.mijorus.gearlever.desktop")

    assert result.returncode == 0, result.stderr
    logged = _wait_for_log(gio_log)
    assert logged[1] == str(app)


def test_it_accepts_the_id_without_the_extension(runner: tuple[Path, Path]) -> None:
    """El id de DesktopEntries no lleva extensión: también vale así."""
    script, gio_log = runner
    app = script.parent / "data" / "applications" / "heroic.desktop"
    app.write_text("[Desktop Entry]\nName=Heroic\n", encoding="utf-8")

    result = _run(script, "heroic")

    assert result.returncode == 0, result.stderr
    logged = _wait_for_log(gio_log)
    assert logged[1] == str(app)


def test_it_accepts_the_application_prefix(runner: tuple[Path, Path]) -> None:
    """El prefijo "application:" se quita antes de buscar."""
    script, gio_log = runner
    app = script.parent / "data" / "applications" / "heroic.desktop"
    app.write_text("[Desktop Entry]\nName=Heroic\n", encoding="utf-8")

    result = _run(script, "application:heroic.desktop")

    assert result.returncode == 0, result.stderr
    logged = _wait_for_log(gio_log)
    assert logged[1] == str(app)


def test_it_rejects_an_entry_with_a_path(runner: tuple[Path, Path]) -> None:
    """Una ruta no es un id: no se toca el sistema con ella."""
    script, gio_log = runner

    result = _run(script, "../../etc/passwd")

    assert result.returncode == 2, "la entrada inválida debe salir con error"
    assert not gio_log.exists(), "no debe llamarse a gio con una entrada inválida"


def test_it_falls_back_to_kstart_when_the_entry_is_not_on_disk(
    runner: tuple[Path, Path],
) -> None:
    """Si el archivo no está, se deja que lo resuelva el servicio de KDE.

    discover puede lanzar apps que no tienen un .desktop en el disco, así que
    el respaldo es kstart --application, que consulta la base de datos de
    aplicaciones de KDE.
    """
    script, gio_log = runner
    kstart_log = script.parent / "kstart.log"
    bin_dir = script.parent / "bin"
    kstart = bin_dir / "kstart"
    kstart.write_text(
        f"#!/bin/sh\nprintf '%s\\n' \"$@\" > '{kstart_log}'\nexit 0\n",
        encoding="utf-8",
    )
    kstart.chmod(0o755)

    result = _run(script, "no-existe-esta-app")

    assert result.returncode == 0, result.stderr
    assert not gio_log.exists(), "gio no debe recibir una entrada inexistente"
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline and not kstart_log.exists():
        time.sleep(0.05)
    assert kstart_log.exists(), "debería haberse pedido a kstart que la lanzara"
    assert "--application" in kstart_log.read_text(encoding="utf-8")


def test_it_does_not_wait_for_the_app(runner: tuple[Path, Path]) -> None:
    """La app se desacopla: el script no se queda esperándola."""
    script, gio_log = runner
    app = script.parent / "data" / "applications" / "lenta.desktop"
    app.write_text("[Desktop Entry]\nName=Lenta\n", encoding="utf-8")

    result = _run(script, "lenta.desktop")

    assert result.returncode == 0, result.stderr
    # Si esperase, el script no habría terminado con el gio falso ya hecho.
    assert _wait_for_log(gio_log)


def test_it_finds_entries_whose_id_ends_in_desktop(
    runner: tuple[Path, Path],
) -> None:
    """El id "org.telegram.desktop" vive en "org.telegram.desktop.desktop".

    Debian nombra así la entrada de Telegram: recortar el sufijo a ciegas
    dejaba la búsqueda en "org.telegram" y la app caía al kstart de
    reserva, que se quedaba colgado sin abrir nada.
    """
    script, gio_log = runner
    app = script.parent / "data" / "applications" / "org.telegram.desktop.desktop"
    app.write_text("[Desktop Entry]\nName=Telegram\n", encoding="utf-8")

    result = _run(script, "org.telegram.desktop")

    assert result.returncode == 0, result.stderr
    logged = _wait_for_log(gio_log)
    assert logged, "gio no llegó a ejecutarse"
    assert logged[1] == str(app)
    # El kstart de reserva no debe entrar en escena.
    assert not (script.parent / "kstart.log").exists()


def test_it_launches_outside_the_shell_service_cgroup(
    runner: tuple[Path, Path],
) -> None:
    """La app va en su propio scope de systemd, no en el cgroup de la shell.

    El servicio de la shell usa el KillMode por defecto (control-group):
    al reiniciar la shell, systemd mata todo el cgroup, y las apps lanzadas
    dentro se cerraban. "systemd-run --user --scope" las saca de ahí.
    """
    script, gio_log = runner
    app = script.parent / "data" / "applications" / "nuvio.desktop"
    app.write_text("[Desktop Entry]\nName=Nuvio\n", encoding="utf-8")

    result = _run(script, "nuvio")

    assert result.returncode == 0, result.stderr
    run_log = script.parent / "systemd-run.log"
    deadline = time.monotonic() + 10
    while time.monotonic() < deadline and not run_log.exists():
        time.sleep(0.05)
    logged = run_log.read_text(encoding="utf-8").splitlines()
    assert logged[:3] == ["--user", "--scope", "--collect"], (
        "la app debe ir en su propio scope para sobrevivir al reinicio"
    )
    assert logged[3] == "gio", "gio sigue siendo el que lanza la app"
    assert _wait_for_log(gio_log), "el scope debe ejecutar el comando real"


def test_it_uses_gapplication_for_dbus_activatable_entries(
    runner: tuple[Path, Path],
) -> None:
    """Una app DBusActivatable necesita esperar a la activación del bus.

    "gio launch" sale enseguida; si el servicio aún no ha tomado el nombre,
    el Activate pendiente se pierde y la app queda como servicio sin ventana.
    "gapplication launch" sí espera a que el bus complete la activación.
    """
    script, gio_log = runner
    app = script.parent / "data" / "applications" / "com.github.tchx84.Flatseal.desktop"
    app.write_text(
        "[Desktop Entry]\nName=Flatseal\nDBusActivatable=true\n",
        encoding="utf-8",
    )
    gapp_log = script.parent / "gapplication.log"
    gapp = script.parent / "bin" / "gapplication"
    gapp.write_text(
        f"#!/bin/sh\nprintf '%s\\n' \"$@\" > '{gapp_log}'\nexit 0\n",
        encoding="utf-8",
    )
    gapp.chmod(0o755)

    result = _run(script, "com.github.tchx84.Flatseal")

    assert result.returncode == 0, result.stderr
    deadline = time.monotonic() + 10
    logged: list[str] = []
    while time.monotonic() < deadline and not logged:
        if gapp_log.exists():
            logged = gapp_log.read_text(encoding="utf-8").splitlines()
        time.sleep(0.05)
    assert logged == ["launch", "com.github.tchx84.Flatseal"]
    assert not gio_log.exists(), "una app DBusActivatable no debe pasar por gio"


def real_xauthority() -> str | None:
    """La ruta del -auth del Xwayland real de la máquina, si hay."""
    for cl in Path("/proc").glob("[0-9]*/cmdline"):
        try:
            args = cl.read_bytes().decode("utf-8", "replace").split("\0")
        except OSError:
            continue
        if not any("Xwayland" in a for a in args):
            continue
        for i, a in enumerate(args):
            if a == "-auth" and i + 1 < len(args) and Path(args[i + 1]).is_file():
                return args[i + 1]
    return None


def _read_env_log(gio_log: Path) -> dict[str, str]:
    """El entorno X11 que recibió el gio falso (XAUTHORITY, DISPLAY)."""
    env_log = gio_log.parent / "gio-env.log"
    deadline = time.monotonic() + 10.0
    while time.monotonic() < deadline:
        if env_log.exists():
            text = env_log.read_text(encoding="utf-8")
            if text.strip():
                return dict(
                    line.split("=", 1) for line in text.splitlines() if "=" in line
                )
        time.sleep(0.05)
    return {}


def _write_nuvio(script: Path) -> None:
    app = script.parent / "data" / "applications" / "nuvio.desktop"
    app.write_text(
        "[Desktop Entry]\nName=Nuvio\nExec=/opt/nuvio/bin/Nuvio\n", encoding="utf-8"
    )


def test_it_exports_a_readable_xauthority_when_the_env_lacks_it(
    runner: tuple[Path, Path], tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    """Bajo systemd el servicio puede ncer sin XAUTHORITY: KWin genera la
    autoridad de Xwayland y no la exporta al gestor de usuario (en CachyOS
    nunca llega). openapp.sh la reconstruye antes de lanzar —el -auth del
    Xwayland real o el primer xauth* legible del runtime dir— o las apps
    X11 mueren con "Authorization required, but no authorization protocol
    specified"."""
    script, gio_log = runner
    _write_nuvio(script)
    runtime = tmp_path / "runtime-xauth"
    runtime.mkdir()
    fake_auth = runtime / "xauth_FAKE"
    fake_auth.write_text("cookie", encoding="utf-8")
    monkeypatch.delenv("XAUTHORITY", raising=False)
    monkeypatch.setenv("XDG_RUNTIME_DIR", str(runtime))

    result = _run(script, "nuvio")

    assert result.returncode == 0, result.stderr
    assert _wait_for_log(gio_log), "gio no llegó a ejecutarse"
    value = _read_env_log(gio_log).get("XAUTHORITY", "")
    real = real_xauthority()
    if real is not None:
        assert value == real, "debe ganar el -auth del Xwayland real"
    else:
        assert value == str(fake_auth), "sin Xwayland se usa el respaldo"
    assert os.access(value, os.R_OK)


def test_it_keeps_a_readable_xauthority(
    runner: tuple[Path, Path], tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    """Una autoridad ya presente y legible no se pisa."""
    script, gio_log = runner
    _write_nuvio(script)
    held = tmp_path / "xauth_HELD"
    held.write_text("cookie", encoding="utf-8")
    monkeypatch.setenv("XAUTHORITY", str(held))

    result = _run(script, "nuvio")

    assert result.returncode == 0, result.stderr
    assert _wait_for_log(gio_log), "gio no llegó a ejecutarse"
    assert _read_env_log(gio_log).get("XAUTHORITY") == str(held)


def test_it_rebuilds_a_gone_xauthority(
    runner: tuple[Path, Path], tmp_path: Path, monkeypatch: pytest.MonkeyPatch
) -> None:
    """Un Xwayland reiniciado deja la autoridad vieja atrás: si ya no se
    puede leer, se reconstruye en vez de lanzar con la muerta."""
    script, gio_log = runner
    _write_nuvio(script)
    runtime = tmp_path / "runtime-stale"
    runtime.mkdir()
    fake_auth = runtime / "xauth_FAKE"
    fake_auth.write_text("cookie", encoding="utf-8")
    monkeypatch.setenv("XAUTHORITY", str(tmp_path / "xauth_VIEJO"))
    monkeypatch.setenv("XDG_RUNTIME_DIR", str(runtime))

    result = _run(script, "nuvio")

    assert result.returncode == 0, result.stderr
    assert _wait_for_log(gio_log), "gio no llegó a ejecutarse"
    value = _read_env_log(gio_log).get("XAUTHORITY", "")
    real = real_xauthority()
    if real is not None:
        assert value == real
    else:
        assert value == str(fake_auth)


def test_it_exports_display_when_xwayland_has_a_socket(
    runner: tuple[Path, Path], monkeypatch: pytest.MonkeyPatch
) -> None:
    """Si Xwayland nació después del lanzador, DISPLAY puede faltar: con
    el socket X0 a la vista se exporta :0 —sin él las apps X11 salen con
    "Check your DISPLAY environment variable"."""
    script, gio_log = runner
    _write_nuvio(script)
    monkeypatch.delenv("DISPLAY", raising=False)

    result = _run(script, "nuvio")

    assert result.returncode == 0, result.stderr
    assert _wait_for_log(gio_log), "gio no llegó a ejecutarse"
    logged = _read_env_log(gio_log).get("DISPLAY", "")
    if Path("/tmp/.X11-unix/X0").exists():
        assert logged == ":0"
    else:
        assert logged == ""
