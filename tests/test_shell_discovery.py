"""Tests del descubrimiento de la shell viva de Caparazón.

Desde que la shell arranca como servicio systemd, la fuente de verdad es la
unit ``caparazon-shell.service``. El``.desktop`` de autostart queda como
compatibilidad con instalaciones antiguas.
"""

from __future__ import annotations

import os
import subprocess
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
HELPER = REPOSITORY_ROOT / "integration" / "bin" / "caparazon-shell-path.sh"
IPC = REPOSITORY_ROOT / "integration" / "bin" / "caparazon-shell-ipc.sh"
GUARDIAN = REPOSITORY_ROOT / "integration" / "bin" / "caparazon-guardian.sh"
REPAIR = REPOSITORY_ROOT / "scripts" / "caparazon-repair"
INSTALLER = REPOSITORY_ROOT / "install.sh"


def _make_shell(root: Path) -> Path:
    """Crea una carpeta de shell mínima con su lanzador."""
    shell_dir = root / "Projects" / "caparazon-shell"
    (shell_dir / "scripts").mkdir(parents=True)
    _ = (shell_dir / "shell.qml").write_text("// shell\n", encoding="utf-8")
    launcher = shell_dir / "scripts" / "caparazon-shell"
    _ = launcher.write_text("#!/bin/bash\nexit 0\n", encoding="utf-8")
    launcher.chmod(0o755)
    return shell_dir.resolve()


def _fake_systemctl(root: Path) -> Path:
    """Crea un ``systemctl`` que siempre falla, para aislar el sistema real."""
    fake_bin = root / "fakebin"
    fake_bin.mkdir(parents=True, exist_ok=True)
    fake = fake_bin / "systemctl"
    _ = fake.write_text("#!/bin/bash\nexit 1\n", encoding="utf-8")
    fake.chmod(0o755)
    return fake_bin


def _run_helper(config_home: Path, fake_bin: Path) -> subprocess.CompletedProcess[str]:
    """Ejecuta el helper con un ``XDG_CONFIG_HOME`` aislado."""
    env = dict(os.environ)
    env["XDG_CONFIG_HOME"] = str(config_home)
    env["HOME"] = str(config_home.parent)
    env["PATH"] = f"{fake_bin}{os.pathsep}{env.get('PATH', '')}"
    return subprocess.run(  # noqa: S603
        [str(HELPER)], env=env, capture_output=True, text=True, check=False
    )


def test_the_helper_is_executable() -> None:
    """El helper se invoca desde el IPC y el guardián, sin ``bash`` explícito."""
    assert os.access(HELPER, os.X_OK)


def test_the_helper_finds_the_shell_from_the_systemd_unit(tmp_path: Path) -> None:
    """La unit ``caparazon-shell.service`` es la fuente de verdad."""
    config_home = tmp_path / "config"
    shell_dir = _make_shell(tmp_path)
    unit_dir = config_home / "systemd" / "user"
    unit_dir.mkdir(parents=True)
    unit_text = f"[Service]\nExecStart={shell_dir}/scripts/caparazon-shell\n"
    _ = (unit_dir / "caparazon-shell.service").write_text(unit_text, encoding="utf-8")

    result = _run_helper(config_home, _fake_systemctl(tmp_path))

    assert result.returncode == 0
    assert result.stdout.strip() == str(shell_dir)


def test_the_helper_falls_back_to_the_legacy_autostart(tmp_path: Path) -> None:
    """Una instalación vieja, sin unit, sigue funcionando."""
    config_home = tmp_path / "config"
    shell_dir = _make_shell(tmp_path)
    autostart_dir = config_home / "autostart"
    autostart_dir.mkdir(parents=True)
    desktop_text = f"[Desktop Entry]\nExec={shell_dir}/scripts/caparazon-shell\n"
    _ = (autostart_dir / "caparazon.desktop").write_text(desktop_text, encoding="utf-8")

    result = _run_helper(config_home, _fake_systemctl(tmp_path))

    assert result.returncode == 0
    assert result.stdout.strip() == str(shell_dir)


def test_the_helper_fails_when_there_is_no_shell(tmp_path: Path) -> None:
    """Sin unit ni autostart, el helper lo dice y no inventa una ruta."""
    config_home = tmp_path / "config"
    config_home.mkdir(parents=True)

    result = _run_helper(config_home, _fake_systemctl(tmp_path))

    assert result.returncode == 1
    assert result.stdout.strip() == ""


def test_the_ipc_asks_the_helper_for_the_shell() -> None:
    """El IPC no puede quedarse sólo con el ``.desktop`` de autostart."""
    contents = IPC.read_text(encoding="utf-8")

    assert "caparazon-shell-path.sh" in contents


def test_the_guardian_watches_the_systemd_service() -> None:
    """El guardián reinicia la unit nueva, no la de autostart."""
    contents = GUARDIAN.read_text(encoding="utf-8")

    assert "caparazon-shell.service" in contents
    assert "caparazon-shell-path.sh" in contents
    assert "app-caparazon@autostart.service" not in contents


def test_the_repair_script_fixes_the_systemd_service() -> None:
    """``caparazon-repair`` repara la unit, no el ``.desktop``."""
    contents = REPAIR.read_text(encoding="utf-8")

    assert "caparazon-shell.service" in contents
    assert "caparazon-shell-path.sh" in contents
    assert "app-caparazon@autostart.service" not in contents


def test_the_installer_installs_the_helper() -> None:
    """El helper se instala junto al IPC para que lo encuentre."""
    contents = INSTALLER.read_text(encoding="utf-8")

    assert "caparazon-shell-path.sh" in contents
    assert '"$BIN_DIR/caparazon-shell-path"' in contents


def test_the_scale_dropin_targets_the_new_service() -> None:
    """El drop-in de escala debe seguir a la unit que arranca la shell."""
    contents = INSTALLER.read_text(encoding="utf-8")

    assert "caparazon-shell.service.d" in contents
    assert "app-caparazon@autostart.service.d" not in contents


def test_the_installer_cleans_stale_autostart_entries() -> None:
    """Un ``.desktop.bak`` en autostart lo图表 systemd como app y duplica la shell."""
    contents = INSTALLER.read_text(encoding="utf-8")

    assert 'rm -f "$AUTOSTART_DIR"/caparazon.desktop*' in contents
    assert "stop_stale_app_units" in contents


def test_the_launcher_waits_for_wayland() -> None:
    """Si el socket aún no está, Quickshell muere y systemd reinicia la unit."""
    launcher = REPOSITORY_ROOT / "scripts" / "caparazon-shell"
    contents = launcher.read_text(encoding="utf-8")

    assert "wait_for_wayland" in contents
    assert "WAYLAND_DISPLAY" in contents


def test_the_guardian_waits_and_never_duplicates_the_shell() -> None:
    """El guardián espera a la shell y, si hay servicio, no lanza una copia."""
    contents = GUARDIAN.read_text(encoding="utf-8")

    assert "wait_for_shell" in contents
    assert 'systemctl --user is-active "$SERVICE"' in contents
    assert 'systemctl --user cat "$SERVICE"' in contents


def _make_ipc_harness(root: Path) -> tuple[Path, Path, dict[str, str]]:
    """Wrapper aislado con helper falso y un quickshell que registra su argv."""
    wrapper_dir = root / "wrapper-bin"
    wrapper_dir.mkdir(parents=True)
    wrapper = wrapper_dir / "caparazon-shell-ipc"
    wrapper.write_text(IPC.read_text(encoding="utf-8"), encoding="utf-8")
    wrapper.chmod(0o755)
    helper = wrapper_dir / "caparazon-shell-path"
    helper.write_text('#!/bin/sh\nprintf "%s\\n" "$FAKE_SHELL_DIR"\n', encoding="utf-8")
    helper.chmod(0o755)
    log = root / "quickshell.log"
    quickshell = wrapper_dir / "quickshell"
    quickshell.write_text(
        '#!/bin/sh\nprintf "%s\\n" "$*" >> "$QUICKSHELL_LOG"\n',
        encoding="utf-8",
    )
    quickshell.chmod(0o755)
    env = dict(os.environ)
    env["HOME"] = str(root / "home")
    env["XDG_BIN_HOME"] = str(root / "home" / ".local" / "bin")
    env["FAKE_SHELL_DIR"] = str(root / "fake-shell")
    env["QUICKSHELL_LOG"] = str(log)
    env["PATH"] = f"{wrapper_dir}:/usr/bin:/bin"
    return wrapper, log, env


def _run_ipc(
    wrapper: Path, env: dict[str, str], *args: str
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(  # noqa: S603
        [str(wrapper), *args],
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )


def test_the_ipc_translates_spanish_and_accepts_english(tmp_path: Path) -> None:
    wrapper, log, env = _make_ipc_harness(tmp_path)
    cases = [
        (("menu", "abrir"), "menu open"),
        (("menu", "cerrar"), "menu close"),
        (("menu", "alternar"), "menu toggle"),
        (("menu", "open"), "menu open"),
        (("menu", "close"), "menu close"),
        (("menu", "toggle"), "menu toggle"),
        (("menu2", "ABRIR", "configs"), "menu2 open configs"),
        (("power", "cerrar"), "power close"),
        (("power", "open"), "power open"),
        (("overlays", "cerrar"), "overlays close"),
        (("overlays", "close"), "overlays close"),
    ]

    for args, expected in cases:
        result = _run_ipc(wrapper, env, *args)
        assert result.returncode == 0, (args, result.stderr)

    expected_prefix = f"-p {tmp_path / 'fake-shell'} ipc call "
    assert log.read_text(encoding="utf-8").splitlines() == [
        expected_prefix + expected for _args, expected in cases
    ]


def test_the_ipc_validates_targets_actions_and_arguments(tmp_path: Path) -> None:
    wrapper, log, env = _make_ipc_harness(tmp_path)
    invalid = [
        (),
        ("menu",),
        ("menu", "saltar"),
        ("desconocido", "open"),
        ("menu", "open", "extra"),
        ("menu2", "close", "configs"),
        ("menu2", "open", "a", "b"),
        ("overlays", "toggle"),
        ("overlays", "open"),
        ("overlays", "close", "extra"),
    ]

    for args in invalid:
        result = _run_ipc(wrapper, env, *args)
        assert result.returncode == 2, (args, result.stdout, result.stderr)
        assert "uso:" in result.stderr

    assert not log.exists()


def test_the_ipc_finds_quickshell_in_home_bin_without_path(tmp_path: Path) -> None:
    """La unidad transitoria de KGlobalAccel puede no traer ~/.local/bin."""
    wrapper, log, env = _make_ipc_harness(tmp_path)
    home = Path(env["HOME"])
    local_bin = home / ".local" / "bin"
    local_bin.mkdir(parents=True)
    quickshell = local_bin / "quickshell"
    quickshell.write_text(
        '#!/bin/sh\nprintf "%s\\n" "$*" >> "$QUICKSHELL_LOG"\n',
        encoding="utf-8",
    )
    quickshell.chmod(0o755)
    env["PATH"] = "/usr/bin:/bin"

    result = _run_ipc(wrapper, env, "menu", "toggle")

    assert result.returncode == 0, result.stderr
    assert log.read_text(encoding="utf-8").strip() == (
        f"-p {env['FAKE_SHELL_DIR']} ipc call menu toggle"
    )


def test_the_ipc_finds_the_path_helper_in_bin_dir_or_path(tmp_path: Path) -> None:
    root = tmp_path
    wrapper_dir = root / "standalone"
    wrapper_dir.mkdir()
    wrapper = wrapper_dir / "caparazon-shell-ipc"
    wrapper.write_text(IPC.read_text(encoding="utf-8"), encoding="utf-8")
    wrapper.chmod(0o755)
    fake_shell = root / "fake-shell"
    fake_shell.mkdir()
    log = root / "quickshell.log"
    path_bin = root / "plain-bin"
    path_bin.mkdir()
    quickshell = path_bin / "quickshell"
    quickshell.write_text(
        '#!/bin/sh\nprintf "%s\\n" "$*" >> "$QUICKSHELL_LOG"\n',
        encoding="utf-8",
    )
    quickshell.chmod(0o755)
    local_bin = root / "home" / ".local" / "bin"
    local_bin.mkdir(parents=True)
    helper = local_bin / "caparazon-shell-path"
    helper.write_text('#!/bin/sh\nprintf "%s\\n" "$FAKE_SHELL_DIR"\n', encoding="utf-8")
    helper.chmod(0o755)
    env = dict(os.environ)
    env["HOME"] = str(root / "home")
    env.pop("XDG_BIN_HOME", None)
    env["FAKE_SHELL_DIR"] = str(fake_shell)
    env["QUICKSHELL_LOG"] = str(log)
    env["PATH"] = f"{path_bin}:/usr/bin:/bin"

    # Sin helper junto al wrapper: lo encuentra en ~/.local/bin (BIN_DIR).
    result = _run_ipc(wrapper, env, "menu", "abrir")
    assert result.returncode == 0, result.stderr
    assert (
        log.read_text(encoding="utf-8").strip()
        == f"-p {fake_shell} ipc call menu open"
    )

    # Y si tampoco está en BIN_DIR, en el PATH como caparazon-shell-path.
    helper.unlink()
    helper = path_bin / "caparazon-shell-path"
    helper.write_text('#!/bin/sh\nprintf "%s\\n" "$FAKE_SHELL_DIR"\n', encoding="utf-8")
    helper.chmod(0o755)
    result = _run_ipc(wrapper, env, "menu2", "abrir", "fondos")
    assert result.returncode == 0, result.stderr
    assert log.read_text(encoding="utf-8").splitlines()[-1] == (
        f"-p {fake_shell} ipc call menu2 open fondos"
    )
