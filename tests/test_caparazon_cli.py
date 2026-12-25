"""Pruebas del CLI unificado `caparazon` (backend/cmd/caparazon).

Todas las pruebas usan HOME y directorios XDG temporales, y evitan ejecutar
systemctl/install.sh reales (se usa un systemctl falso en el PATH o
CAPARAZON_NO_SYSTEMCTL=1, y repositorios falsos para install/uninstall/update).
"""

from __future__ import annotations

import json
import os
import shutil
import stat
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import Any

import pytest

from tests.support.backend import backend_binary

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
CLI = backend_binary("caparazon")
WALLPAPER_BIN = backend_binary("caparazon-wallpaper")
_TOOL_DIR = Path(tempfile.mkdtemp(prefix="caparazon-cli-tools-"))
(_TOOL_DIR / "caparazon-wallpaper").symlink_to(WALLPAPER_BIN)
INSTALLER = REPOSITORY_ROOT / "install.sh"


def write_exec(path: Path, body: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(body, encoding="utf-8")
    path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def write_json(path: Path, payload: Any) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(
        json.dumps(payload, ensure_ascii=False, indent=2) + "\n",
        encoding="utf-8",
    )


def make_env(
    tmp_path: Path,
    *,
    extra: dict[str, str] | None = None,
    path: str | None = None,
) -> tuple[dict[str, str], Path, Path, Path]:
    home = tmp_path / "home"
    config_home = tmp_path / "xdg-config"
    cache_home = tmp_path / "xdg-cache"
    data_home = tmp_path / "xdg-data"
    state_home = tmp_path / "xdg-state"
    for folder in (home, config_home, cache_home, data_home, state_home):
        folder.mkdir(parents=True, exist_ok=True)
    env = os.environ.copy()
    for key in (
        "CAPARAZON_REPO",
        "CAPARAZON_REPO",
        "CAPARAZON_NO_SYSTEMCTL",
        "FAKE_INSTALL_LOG",
        "SYSTEMCTL_LOG",
        "SYSTEMCTL_FAIL",
        "JOURNAL_LOG",
        "IPC_LOG",
        "WM_LOG",
        "QUICKSHELL_LOG",
        "REPAIR_LOG",
    ):
        env.pop(key, None)
    env.update(
        {
            "HOME": str(home),
            "XDG_CONFIG_HOME": str(config_home),
            "XDG_CACHE_HOME": str(cache_home),
            "XDG_DATA_HOME": str(data_home),
            "XDG_STATE_HOME": str(state_home),
            "LANG": "C.UTF-8",
            "LC_ALL": "C.UTF-8",
            "PYTHONIOENCODING": "utf-8",
            "CAPARAZON_NO_SYSTEMCTL": "1",
            "GIT_TERMINAL_PROMPT": "0",
        }
    )
    env["PATH"] = (
        path
        if path is not None
        else f"{_TOOL_DIR}{os.pathsep}{os.environ.get('PATH', '/usr/bin:/bin')}"
    )
    if extra:
        env.update(extra)
    return env, config_home / "caparazon", cache_home / "caparazon", home


def run_cli(
    env: dict[str, str],
    *args: str,
    cwd: Path | None = None,
    input_text: str | None = None,
    timeout: int = 20,
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(  # noqa: S603
        [str(CLI), *args],
        env=env,
        cwd=str(cwd if cwd is not None else Path(env["HOME"])),
        input=input_text,
        capture_output=True,
        text=True,
        timeout=timeout,
        check=False,
    )


def make_fake_install_repo(tmp_path: Path, name: str = "fake-repo") -> Path:
    repo = tmp_path / name
    repo.mkdir(parents=True, exist_ok=True)
    write_exec(
        repo / "install.sh",
        """#!/bin/sh
{
  echo "RUN"
  for arg in "$@"; do
    echo "ARG:$arg"
  done
} >> "${FAKE_INSTALL_LOG:?}"
""",
    )
    (repo / "shell.qml").write_text("// shell falsa\n", encoding="utf-8")
    return repo


def test_cli_is_an_executable_binary() -> None:
    assert CLI.is_file()
    assert os.access(CLI, os.X_OK)
    assert CLI.read_bytes()[:4] == b"\x7fELF"


def test_help_and_version_variants(tmp_path: Path) -> None:
    env, _config, _cache, _home = make_env(tmp_path)
    for args in ((), ("--help",), ("-h",), ("help",)):
        result = run_cli(env, *args)
        assert result.returncode == 0, result.stderr
        assert "Uso:" in result.stdout
        for command in ("status", "doctor", "wallpaper", "style"):
            assert command in result.stdout
        assert "preset" not in result.stdout.lower()

    for args in (("version",), ("-v",), ("--version",)):
        result = run_cli(env, *args)
        assert result.returncode == 0, result.stderr
        assert result.stdout.strip()
        assert "Caparazón Shell" in result.stdout

    repo = tmp_path / "version-repo"
    repo.mkdir()
    (repo / "version").write_text("9.8.7\n", encoding="utf-8")
    env_ver, _, _, _ = make_env(
        tmp_path / "version-test", extra={"CAPARAZON_REPO": str(repo)}
    )
    result = run_cli(env_ver, "version")
    assert result.returncode == 0
    assert "9.8.7" in result.stdout


def test_path_reports_xdg_paths_repo_and_live_shell(tmp_path: Path) -> None:
    env, config, cache, home = make_env(tmp_path)
    result = run_cli(env, "path", "config")
    assert result.returncode == 0
    assert result.stdout.strip() == str(config)
    assert run_cli(env, "path", "cache").stdout.strip() == str(cache)
    assert run_cli(env, "path", "repo").returncode != 0
    general = run_cli(env, "path")
    assert general.returncode == 0
    assert str(config) in general.stdout
    assert str(cache) in general.stdout

    repo = make_fake_install_repo(tmp_path)
    env_repo, _, _, _ = make_env(
        tmp_path / "env-repo", extra={"CAPARAZON_REPO": str(repo)}
    )
    result = run_cli(env_repo, "path", "repo")
    assert result.returncode == 0
    assert result.stdout.strip() == str(repo.resolve())

    # También detecta update.conf y el directorio actual con install.sh+shell.qml.
    write_json(config / "update.conf", {"repo": str(repo), "branch": "main", "shell": ""})
    result = run_cli(env, "path", "repo")
    assert result.returncode == 0
    assert result.stdout.strip() == str(repo.resolve())

    env_cwd, _, _, _ = make_env(tmp_path / "cwd-repo")
    result = run_cli(env_cwd, "path", "repo", cwd=repo)
    assert result.returncode == 0
    assert result.stdout.strip() == str(repo.resolve())

    # La shell viva se resuelve desde la unit systemd (tiene prioridad).
    default_shell = Path(env["XDG_CONFIG_HOME"]) / "quickshell" / "caparazon"
    default_shell.mkdir(parents=True, exist_ok=True)
    (default_shell / "shell.qml").write_text("// fallback\n", encoding="utf-8")
    unit_shell = tmp_path / "unit-shell"
    (unit_shell / "scripts").mkdir(parents=True)
    (unit_shell / "shell.qml").write_text("// unit\n", encoding="utf-8")
    write_exec(unit_shell / "scripts" / "caparazon-shell", "#!/bin/sh\nexit 0\n")
    unit_dir = tmp_path / "xdg-config" / "systemd" / "user"
    unit_dir.mkdir(parents=True, exist_ok=True)
    (unit_dir / "caparazon-shell.service").write_text(
        f"[Service]\nExecStart={unit_shell}/scripts/caparazon-shell\n",
        encoding="utf-8",
    )
    result = run_cli(env, "path", "shell")
    assert result.returncode == 0
    assert result.stdout.strip() == str(unit_shell)


def test_path_shell_uses_caparazon_shell_path_wrapper(tmp_path: Path) -> None:
    env, _config, _cache, _home = make_env(tmp_path)
    shell = tmp_path / "wrapper-shell"
    shell.mkdir()
    (shell / "shell.qml").write_text("// shell\n", encoding="utf-8")
    fake_bin = tmp_path / "wrapper-bin"
    fake_bin.mkdir()
    write_exec(
        fake_bin / "caparazon-shell-path",
        f'#!/bin/sh\necho "{shell}"\n',
    )
    env["PATH"] = str(fake_bin)
    result = run_cli(env, "path", "shell")
    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == str(shell)


def test_status_json_and_human_summary(tmp_path: Path) -> None:
    env, config, _cache, _home = make_env(tmp_path)
    shell = Path(env["XDG_CONFIG_HOME"]) / "quickshell" / "caparazon"
    shell.mkdir(parents=True)
    (shell / "shell.qml").write_text("// shell\n", encoding="utf-8")
    write_json(
        config / "style.json",
        {
            "style": "oled",
            "auto": False,
            "profile": "manga",
            "paletteSource": "wallpaper",
        },
    )
    write_json(
        config / "dock.json",
        {"dockPinned": True, "dockScale": 1.1, "pinned": [{"key": "a"}]},
    )
    write_json(
        config / "wallpaper.json",
        {
            "enabled": True,
            "current": "/tmp/fondo.png",
            "scheme": "scheme-vibrant",
            "transition": "zoom",
            "transitionMs": 500,
            "kenBurns": True,
            "colorsFromWallpaper": False,
            "folders": ["~/Pictures/Wallpapers"],
        },
    )
    fake_bin = tmp_path / "status-bin"
    write_exec(
        fake_bin / "caparazon-wm",
        '#!/bin/sh\nif [ "$1" = "detect" ]; then echo niri; exit 0; fi\nexit 1\n',
    )
    env["PATH"] = str(fake_bin) + os.pathsep + env["PATH"]

    result = run_cli(env, "status", "--json")
    assert result.returncode == 0, result.stderr
    data = json.loads(result.stdout)
    assert data["service_state"] == "unknown"
    assert data["service"]["active"] is False
    assert data["shell"] == str(shell)
    assert data["version"]
    assert data["compositor"] == "niri"
    assert data["style"]["style"] == "oled"
    assert data["style"]["profile"] == "manga"
    assert data["dock"]["dockPinned"] is True
    assert data["dock"]["pinned"] == 1
    assert data["wallpaper"]["scheme"] == "scheme-vibrant"
    assert data["wallpaper"]["current"] == "/tmp/fondo.png"

    human = run_cli(env, "status")
    assert human.returncode == 0
    assert "Compositor: niri" in human.stdout
    assert "style=oled" in human.stdout


def test_style_updates_atomically_validates_and_preserves_keys(tmp_path: Path) -> None:
    env, config, _cache, _home = make_env(tmp_path)
    write_json(
        config / "style.json",
        {
            "style": "material",
            "auto": False,
            "profile": "caparazon",
            "paletteSource": "accent",
            "claveExtra": "se conserva",
        },
    )

    show = run_cli(env, "style", "show")
    assert show.returncode == 0
    assert "material" in show.stdout and "caparazon" in show.stdout

    listing = run_cli(env, "style", "list")
    assert listing.returncode == 0
    for style in ("material", "oled", "perla", "ghost", "mamba-negra"):
        assert style in listing.stdout
    for profile in ("caparazon", "frutiger-aero", "fluent"):
        assert profile in listing.stdout

    result = run_cli(env, "style", "palette", "oled", "--no-restart")
    assert result.returncode == 0, result.stderr
    data = json.loads((config / "style.json").read_text(encoding="utf-8"))
    assert data["style"] == "oled"
    assert data["claveExtra"] == "se conserva"
    assert data["auto"] is False
    assert data["profile"] == "caparazon"
    assert data["paletteSource"] == "accent"

    assert run_cli(env, "style", "set", "perla", "--no-restart").returncode == 0
    assert json.loads((config / "style.json").read_text())["style"] == "perla"
    assert (
        run_cli(env, "style", "profile", "frutiger-aero", "--no-restart").returncode
        == 0
    )
    assert (
        run_cli(env, "style", "source", "wallpaper", "--no-restart").returncode == 0
    )
    assert run_cli(env, "style", "auto", "on", "--no-restart").returncode == 0
    data = json.loads((config / "style.json").read_text(encoding="utf-8"))
    assert data == {
        "style": "perla",
        "auto": True,
        "profile": "frutiger-aero",
        "paletteSource": "wallpaper",
        "claveExtra": "se conserva",
    }
    assert not list(config.glob("*.tmp"))
    assert not list(config.glob(".*.tmp"))

    before = (config / "style.json").read_bytes()
    for args in (
        ("style", "palette", "inventado", "--no-restart"),
        ("style", "profile", "no-existe", "--no-restart"),
        ("style", "source", "otra", "--no-restart"),
        ("style", "auto", "quizas", "--no-restart"),
    ):
        bad = run_cli(env, *args)
        assert bad.returncode != 0
        assert "inválid" in bad.stderr.lower()
        assert (config / "style.json").read_bytes() == before


def test_preset_commands_are_removed(tmp_path: Path) -> None:
    env, _config, _cache, _home = make_env(tmp_path)

    for args in (
        ("preset",),
        ("preset", "list"),
        ("presets", "list"),
        ("preset", "apply", "sumi", "--no-restart"),
    ):
        result = run_cli(env, *args)
        assert result.returncode == 2
        assert "desconocido" in result.stderr.lower()

    help_text = run_cli(env, "help")
    assert help_text.returncode == 0
    assert "preset" not in help_text.stdout.lower()
    assert "--keep-profile" not in help_text.stdout


def test_wallpaper_status_list_set_and_validation(tmp_path: Path) -> None:
    env, config, _cache, home = make_env(
        tmp_path, extra={"CAPARAZON_REPO": str(REPOSITORY_ROOT)}
    )
    pictures = home / "Pictures" / "Wallpapers"
    pictures.mkdir(parents=True)
    image = pictures / "fondo.png"
    image.write_bytes(b"\x89PNG\r\n\x1a\nfalso")

    status_missing = run_cli(env, "wallpaper")
    assert status_missing.returncode == 0
    assert "no existe" in status_missing.stdout.lower()

    # Sin carpetas configuradas no se escanean rutas fijas.
    empty_scan = run_cli(env, "wallpaper", "list", "--json")
    assert empty_scan.returncode == 0, empty_scan.stderr
    assert json.loads(empty_scan.stdout)["wallpapers"] == []

    write_json(config / "wallpaper.json", {"folders": [str(pictures)]})
    scan = run_cli(env, "wallpaper", "list", "--json")
    assert scan.returncode == 0, scan.stderr
    payload = json.loads(scan.stdout)
    names = {item["name"] for item in payload["wallpapers"]}
    assert "fondo" in names
    paths = {item["path"] for item in payload["wallpapers"]}
    assert str(image.resolve()) in paths

    human_list = run_cli(env, "wallpaper", "list")
    assert human_list.returncode == 0, human_list.stderr
    assert "fondo" in human_list.stdout
    assert str(image.resolve()) in human_list.stdout

    write_json(
        config / "wallpaper.json",
        {
            "enabled": False,
            "current": "",
            "folders": [str(pictures)],
            "scheme": "scheme-vibrant",
            "colorsFromWallpaper": True,
            "transition": "fade",
            "transitionMs": 700,
            "kenBurns": False,
            "claveExtra": 42,
        },
    )

    result = run_cli(
        env,
        "wallpaper",
        "set",
        str(image),
        "--scheme",
        "scheme-expressive",
        "--transition",
        "zoom",
        "--transition-ms",
        "900",
        "--ken-burns",
        "on",
        "--no-colors",
        "--no-restart",
    )
    assert result.returncode == 0, result.stderr
    data = json.loads((config / "wallpaper.json").read_text(encoding="utf-8"))
    assert data["enabled"] is True
    assert data["current"] == str(image.resolve())
    assert data["folders"] == [str(pictures)]
    assert data["scheme"] == "scheme-expressive"
    assert data["colorsFromWallpaper"] is False
    assert data["transition"] == "zoom"
    assert data["transitionMs"] == 900
    assert data["kenBurns"] is True
    assert data["claveExtra"] == 42
    assert not list(config.glob("*.tmp"))
    assert not list(config.glob(".*.tmp"))

    disabled = run_cli(
        env,
        "wallpaper",
        "set",
        str(image),
        "--no-colors",
        "--no-enable",
        "--no-restart",
    )
    assert disabled.returncode == 0, disabled.stderr
    data = json.loads((config / "wallpaper.json").read_text(encoding="utf-8"))
    assert data["enabled"] is False
    assert data["colorsFromWallpaper"] is False
    assert data["scheme"] == "scheme-expressive"

    shown = run_cli(env, "wallpaper", "status")
    assert shown.returncode == 0
    assert "scheme-expressive" in shown.stdout

    before = (config / "wallpaper.json").read_bytes()
    bad_text = pictures / "nota.txt"
    bad_text.write_text("no es imagen\n", encoding="utf-8")
    invalid_cases = (
        ("wallpaper", "set", str(tmp_path / "no-existe.png"), "--no-colors", "--no-restart"),
        ("wallpaper", "set", str(bad_text), "--no-colors", "--no-restart"),
        ("wallpaper", "set", str(image), "--transition", "giro", "--no-restart"),
        ("wallpaper", "set", str(image), "--transition-ms", "100", "--no-restart"),
        ("wallpaper", "set", str(image), "--transition-ms", "2000", "--no-restart"),
        ("wallpaper", "set", str(image), "--scheme", "nope", "--no-restart"),
    )
    for args in invalid_cases:
        bad = run_cli(env, *args)
        assert bad.returncode != 0, args
        assert (config / "wallpaper.json").read_bytes() == before

    missing_extract = run_cli(env, "wallpaper", "extract", str(tmp_path / "no.png"))
    assert missing_extract.returncode != 0


def test_install_and_uninstall_use_repo_script_with_exact_args(tmp_path: Path) -> None:
    repo = make_fake_install_repo(tmp_path)
    log = tmp_path / "install.log"
    env, config, _cache, home = make_env(
        tmp_path,
        extra={"CAPARAZON_REPO": str(repo), "FAKE_INSTALL_LOG": str(log)},
    )
    result = run_cli(env, "install", "-y", "--opcion", "dos palabras")
    assert result.returncode == 0, result.stderr
    lines = log.read_text(encoding="utf-8").splitlines()
    assert lines == ["RUN", "ARG:-y", "ARG:--opcion", "ARG:dos palabras"]

    # uninstall con --yes no pregunta.
    log.write_text("", encoding="utf-8")
    write_json(config / "style.json", {"style": "oled"})
    result = run_cli(env, "uninstall", "--yes")
    assert result.returncode == 0, result.stderr
    assert log.read_text(encoding="utf-8").splitlines() == ["RUN", "ARG:desinstalar"]
    assert (config / "style.json").is_file()

    # alias goodbye con -y.
    log.write_text("", encoding="utf-8")
    result = run_cli(env, "goodbye", "-y")
    assert result.returncode == 0, result.stderr
    assert "ARG:desinstalar" in log.read_text(encoding="utf-8")

    # Sin -y: n cancela y s continúa.
    log.write_text("", encoding="utf-8")
    cancelled = run_cli(env, "goodbye", input_text="n\n")
    assert cancelled.returncode == 0
    assert "cancelada" in cancelled.stdout.lower()
    assert log.read_text(encoding="utf-8") == ""
    confirmed = run_cli(env, "goodbye", input_text="s\n")
    assert confirmed.returncode == 0
    assert "ARG:desinstalar" in log.read_text(encoding="utf-8")

    # Sin repositorio da un error claro.
    no_repo_env, _, _, _ = make_env(tmp_path / "sin-repo")
    missing = run_cli(no_repo_env, "install")
    assert missing.returncode != 0
    assert "repositorio" in missing.stderr.lower()


def test_update_pulls_fast_forward_installs_and_rejects_dirty_or_missing(
    tmp_path: Path,
) -> None:
    git = shutil.which("git")
    if git is None:
        pytest.skip("git no disponible")
    remote = tmp_path / "remote.git"
    subprocess.run([git, "init", "--bare", str(remote)], check=True, timeout=20)
    subprocess.run(
        [git, "-C", str(remote), "symbolic-ref", "HEAD", "refs/heads/main"],
        check=True,
        timeout=20,
    )
    seed = tmp_path / "seed"
    seed.mkdir()
    subprocess.run([git, "-C", str(seed), "init"], check=True, timeout=20)
    subprocess.run(
        [git, "-C", str(seed), "symbolic-ref", "HEAD", "refs/heads/main"],
        check=True,
        timeout=20,
    )
    write_exec(
        seed / "install.sh",
        (make_fake_install_repo(tmp_path / "template") / "install.sh").read_text(
            encoding="utf-8"
        ),
    )
    (seed / "shell.qml").write_text("// shell\n", encoding="utf-8")

    def git_commit(directory: Path, message: str) -> None:
        subprocess.run([git, "-C", str(directory), "add", "-A"], check=True, timeout=20)
        subprocess.run(
            [
                git,
                "-C",
                str(directory),
                "-c",
                "user.email=test@caparazon.invalid",
                "-c",
                "user.name=Prueba",
                "commit",
                "-m",
                message,
            ],
            check=True,
            capture_output=True,
            text=True,
            timeout=20,
        )

    git_commit(seed, "inicial")
    subprocess.run(
        [git, "-C", str(seed), "remote", "add", "origin", str(remote)],
        check=True,
        timeout=20,
    )
    subprocess.run(
        [git, "-C", str(seed), "push", "-u", "origin", "main"],
        check=True,
        capture_output=True,
        text=True,
        timeout=30,
    )
    repo = tmp_path / "repo"
    subprocess.run(
        [git, "clone", str(remote), str(repo)],
        check=True,
        capture_output=True,
        text=True,
        timeout=30,
    )
    # Nuevo commit en el remoto para que el pull avance.
    (seed / "nuevo.txt").write_text("actualización\n", encoding="utf-8")
    git_commit(seed, "nueva versión")
    subprocess.run(
        [git, "-C", str(seed), "push", "origin", "main"],
        check=True,
        capture_output=True,
        text=True,
        timeout=30,
    )

    log = tmp_path / "update-install.log"
    env, config, _cache, home = make_env(
        tmp_path,
        extra={"FAKE_INSTALL_LOG": str(log)},
    )
    write_json(
        config / "update.conf",
        {"repo": str(repo), "branch": "main", "shell": str(home / "shell")},
    )
    result = run_cli(env, "update", cwd=tmp_path)
    assert result.returncode == 0, result.stderr
    assert (repo / "nuevo.txt").is_file()
    assert "RUN" in log.read_text(encoding="utf-8")
    assert "Actualización completada" in result.stdout

    # Cambios locales rastreados: código 2 y no se ejecuta el instalador.
    log.write_text("", encoding="utf-8")
    with (repo / "install.sh").open("a", encoding="utf-8") as handle:
        handle.write("\n# cambio local\n")
    dirty = run_cli(env, "update", cwd=tmp_path)
    assert dirty.returncode == 2
    assert "cambios locales" in dirty.stderr.lower()
    assert log.read_text(encoding="utf-8") == ""

    # Repo inexistente en update.conf: código 2.
    write_json(
        config / "update.conf",
        {"repo": str(tmp_path / "no-existe"), "branch": "main", "shell": ""},
    )
    missing = run_cli(env, "update", cwd=tmp_path)
    assert missing.returncode == 2
    assert "no existe" in missing.stderr.lower()

    # Sin update.conf explica el problema.
    (config / "update.conf").unlink()
    no_conf = run_cli(env, "update", cwd=tmp_path)
    assert no_conf.returncode != 0
    assert "update.conf" in no_conf.stderr


def test_service_commands_use_fake_systemctl_and_report_failures(
    tmp_path: Path,
) -> None:
    fake_bin = tmp_path / "fake-bin"
    fake_bin.mkdir()
    log = tmp_path / "systemctl.log"
    write_exec(
        fake_bin / "systemctl",
        """#!/bin/sh
echo "$*" >> "$SYSTEMCTL_LOG"
if [ "$SYSTEMCTL_FAIL" = "1" ]; then
  echo "fallo simulado" >&2
  exit 1
fi
exit 0
""",
    )
    env, _config, _cache, _home = make_env(
        tmp_path,
        path=str(fake_bin),
        extra={"SYSTEMCTL_LOG": str(log)},
    )
    env["CAPARAZON_NO_SYSTEMCTL"] = ""

    for command in ("restart", "reload", "start", "stop", "quit"):
        result = run_cli(env, command)
        assert result.returncode == 0, result.stderr
    lines = log.read_text(encoding="utf-8").splitlines()
    assert lines == [
        "--user restart caparazon-shell.service",
        "--user restart caparazon-shell.service",
        "--user start caparazon-shell.service",
        "--user stop caparazon-shell.service",
        "--user stop caparazon-shell.service",
    ]

    env_fail = dict(env)
    env_fail["SYSTEMCTL_FAIL"] = "1"
    failed = run_cli(env_fail, "restart")
    assert failed.returncode != 0
    assert "No se pudo" in failed.stderr

    env_disabled, _, _, _ = make_env(tmp_path / "disabled")
    disabled = run_cli(env_disabled, "restart")
    assert disabled.returncode != 0
    assert "systemctl" in disabled.stderr.lower()


def test_logs_uses_journalctl_or_falls_back_to_update_log(tmp_path: Path) -> None:
    fake_bin = tmp_path / "fake-bin"
    fake_bin.mkdir()
    journal_log = tmp_path / "journal.log"
    write_exec(
        fake_bin / "journalctl",
        """#!/bin/sh
echo "$*" >> "$JOURNAL_LOG"
echo "linea de journal"
""",
    )
    env, _config, _cache, _home = make_env(
        tmp_path,
        path=str(fake_bin),
        extra={"JOURNAL_LOG": str(journal_log)},
    )
    result = run_cli(env, "logs", "--lines", "5")
    assert result.returncode == 0, result.stderr
    assert "linea de journal" in result.stdout
    recorded = journal_log.read_text(encoding="utf-8")
    assert "--user -u caparazon-shell.service -n 5" in recorded
    assert "--no-pager" in recorded

    follow = run_cli(env, "logs", "--lines", "7", "--follow")
    assert follow.returncode == 0
    assert "-f" in journal_log.read_text(encoding="utf-8").splitlines()[-1]

    # Sin journalctl en el PATH: usa ~/.cache/caparazon/update.log.
    empty_bin = tmp_path / "empty-bin"
    empty_bin.mkdir()
    env_fallback, _config2, cache, _home2 = make_env(
        tmp_path / "fallback", path=str(empty_bin)
    )
    log = cache / "update.log"
    log.parent.mkdir(parents=True, exist_ok=True)
    log.write_text("uno\ndos\ntres\n", encoding="utf-8")
    fallback = run_cli(env_fallback, "logs", "--lines", "2")
    assert fallback.returncode == 0, fallback.stderr
    assert fallback.stdout.splitlines() == ["dos", "tres"]
    assert "update.log" in fallback.stderr


def test_menu_panel_power_ipc_wm_and_fallback(tmp_path: Path) -> None:
    fake_bin = tmp_path / "fake-bin"
    fake_bin.mkdir()
    ipc_log = tmp_path / "ipc.log"
    wm_log = tmp_path / "wm.log"
    write_exec(
        fake_bin / "caparazon-shell-ipc",
        '#!/bin/sh\necho "$*" >> "$IPC_LOG"\n',
    )
    write_exec(
        fake_bin / "caparazon-wm",
        '#!/bin/sh\necho "$*" >> "$WM_LOG"\n',
    )
    env, _config, _cache, home = make_env(
        tmp_path,
        path=str(fake_bin),
        extra={"IPC_LOG": str(ipc_log), "WM_LOG": str(wm_log)},
    )

    for args in (
        ("menu",),
        ("menu", "close"),
        ("panel", "fondos"),
        ("panel", "close"),
        ("panel", "toggle"),
        ("power", "open"),
        ("ipc", "call", "menu", "open"),
        ("wm", "detect"),
    ):
        result = run_cli(env, *args)
        assert result.returncode == 0, (args, result.stderr)
    ipc_lines = ipc_log.read_text(encoding="utf-8").splitlines()
    assert ipc_lines == [
        "menu toggle",
        "menu close",
        "menu2 open fondos",
        "menu2 close",
        "menu2 toggle",
        "power open",
        "call menu open",
    ]
    assert wm_log.read_text(encoding="utf-8").strip() == "detect"

    invalid_panel = run_cli(env, "panel", "categoria-invalida")
    assert invalid_panel.returncode == 2
    assert "Categoría inválida" in invalid_panel.stderr
    invalid_menu = run_cli(env, "menu", "saltar")
    assert invalid_menu.returncode == 2

    # Sin wrapper: usa quickshell -p <shell> ipc call ...
    fallback_bin = tmp_path / "fallback-bin"
    fallback_bin.mkdir()
    qs_log = tmp_path / "quickshell.log"
    write_exec(
        fallback_bin / "quickshell",
        '#!/bin/sh\necho "$*" >> "$QUICKSHELL_LOG"\n',
    )
    env_fb, _config_fb, _cache_fb, home_fb = make_env(
        tmp_path / "fallback-ipc",
        path=str(fallback_bin),
        extra={"QUICKSHELL_LOG": str(qs_log)},
    )
    shell = Path(env_fb["XDG_CONFIG_HOME"]) / "quickshell" / "caparazon"
    shell.mkdir(parents=True)
    (shell / "shell.qml").write_text("// shell\n", encoding="utf-8")
    fallback = run_cli(env_fb, "menu", "toggle")
    assert fallback.returncode == 0, fallback.stderr
    assert (
        qs_log.read_text(encoding="utf-8").strip()
        == f"-p {shell} ipc call menu toggle"
    )
    assert home_fb.exists()


def test_repair_prefers_shell_script_and_falls_back_to_repo(tmp_path: Path) -> None:
    repo = make_fake_install_repo(tmp_path)
    repo_log = tmp_path / "repo-repair.log"
    write_exec(
        repo / "scripts" / "caparazon-repair",
        '#!/bin/sh\necho "REPO:$*" >> "$REPAIR_LOG"\n',
    )
    env, _config, _cache, _home = make_env(
        tmp_path,
        extra={"CAPARAZON_REPO": str(repo), "REPAIR_LOG": str(repo_log)},
    )
    result = run_cli(env, "repair", "arg1")
    assert result.returncode == 0, result.stderr
    assert repo_log.read_text(encoding="utf-8").strip() == "REPO:arg1"

    shell = Path(env["XDG_CONFIG_HOME"]) / "quickshell" / "caparazon"
    shell_scripts = shell / "scripts"
    shell_scripts.mkdir(parents=True)
    (shell / "shell.qml").write_text("// shell\n", encoding="utf-8")
    write_exec(
        shell_scripts / "caparazon-repair",
        '#!/bin/sh\necho "SHELL:$*" >> "$REPAIR_LOG"\n',
    )
    result = run_cli(env, "repair", "arg2")
    assert result.returncode == 0, result.stderr
    assert repo_log.read_text(encoding="utf-8").splitlines() == [
        "REPO:arg1",
        "SHELL:arg2",
    ]


def test_check_update_delegates_and_reports_readable_state(tmp_path: Path) -> None:
    fake_bin = tmp_path / "fake-bin"
    fake_bin.mkdir()
    log = tmp_path / "update-check.log"
    write_exec(
        fake_bin / "caparazon-update-check.sh",
        '#!/bin/sh\necho "$*" >> "$UPDATE_CHECK_LOG"\necho "available 2 clean"\n',
    )
    env, config, _cache, _home = make_env(
        tmp_path,
        path=str(fake_bin),
        extra={"UPDATE_CHECK_LOG": str(log)},
    )
    write_json(
        config / "update.conf",
        {"repo": "/tmp/repo-falso", "branch": "main", "shell": ""},
    )
    result = run_cli(env, "check-update")
    assert result.returncode == 0, result.stderr
    assert "2" in result.stdout
    assert "actualización" in result.stdout.lower()
    assert log.read_text(encoding="utf-8").strip() == "/tmp/repo-falso main"

    # Sin script instalado imprime un estado legible.
    empty_bin = tmp_path / "empty-bin"
    empty_bin.mkdir()
    env_no, _config2, _cache2, _home2 = make_env(
        tmp_path / "no-script", path=str(empty_bin)
    )
    no_conf = run_cli(env_no, "check-update")
    assert no_conf.returncode == 0
    assert "update.conf" in no_conf.stdout


def test_doctor_json_failure_and_success(tmp_path: Path) -> None:
    empty_bin = tmp_path / "empty-bin"
    empty_bin.mkdir()
    env_bad, _config_bad, _cache_bad, _home_bad = make_env(
        tmp_path / "bad", path=str(empty_bin)
    )
    bad = run_cli(env_bad, "doctor", "--json")
    assert bad.returncode == 1
    payload = json.loads(bad.stdout)
    assert payload["ok"] is False
    assert payload["errors"]
    assert payload["warnings"]
    assert isinstance(payload["checks"], list)
    assert any(check["status"] == "error" for check in payload["checks"])
    python_bad = next(
        check for check in payload["checks"] if check["name"] == "binario:python3"
    )
    # El backend es Go: Python sólo es dependencia opcional de accent-theme.
    assert python_bad["status"] == "warning"
    assert "accent-theme" in python_bad["message"]

    human_bad = run_cli(env_bad, "doctor")
    assert human_bad.returncode == 1
    assert "ERROR" in human_bad.stdout

    # Entorno completo simulado: binarios, archivos, servicio y tema de iconos.
    fake_bin = tmp_path / "doctor-bin"
    fake_bin.mkdir()
    for name in (
        "quickshell",
        "matugen",
        "ffmpeg",
        "playerctl",
        "caparazon-shell-ipc",
        "caparazon-wallpaper",
    ):
        write_exec(fake_bin / name, "#!/bin/sh\nexit 0\n")
    write_exec(
        fake_bin / "caparazon-wm",
        '#!/bin/sh\nif [ "$1" = "icon-theme" ]; then echo \'{"current":"Papirus-Dark"}\'; exit 0; fi\nexit 1\n',
    )
    write_exec(
        fake_bin / "systemctl",
        """#!/bin/sh
case "$*" in
  *is-active*) echo active; exit 0 ;;
  *) exit 0 ;;
esac
""",
    )
    env_ok, config_ok, _cache_ok, home_ok = make_env(
        tmp_path / "ok", path=str(fake_bin)
    )
    env_ok["CAPARAZON_NO_SYSTEMCTL"] = ""
    shell = home_ok / "fake-shell"
    for folder in ("modules", "theme", "components", "assets", "scripts"):
        (shell / folder).mkdir(parents=True, exist_ok=True)
    (shell / "shell.qml").write_text("// shell\n", encoding="utf-8")
    write_exec(shell / "scripts" / "caparazon-shell", "#!/bin/sh\nexit 0\n")
    unit_dir = config_ok.parent / "systemd" / "user"
    unit_dir.mkdir(parents=True, exist_ok=True)
    (unit_dir / "caparazon-shell.service").write_text(
        f"[Service]\nExecStart={shell}/scripts/caparazon-shell\n",
        encoding="utf-8",
    )
    ok = run_cli(env_ok, "doctor", "--json")
    assert ok.returncode == 0, (ok.stdout, ok.stderr)
    data = json.loads(ok.stdout)
    assert data["ok"] is True
    assert data["errors"] == []
    python_ok = next(
        check for check in data["checks"] if check["name"] == "binario:python3"
    )
    assert python_ok["status"] == "warning"
    assert any("python3" in warning for warning in data["warnings"])


def test_installer_static_contract_for_caparazon_cli() -> None:
    contents = INSTALLER.read_text(encoding="utf-8")
    assert '"$BIN_DIR/caparazon"' in contents
    assert 'rm -f "$BIN_DIR/caparazon"' in contents
    assert (REPOSITORY_ROOT / "backend" / "cmd" / "caparazon").is_dir()
    bash = shutil.which("bash")
    if bash is not None:
        result = subprocess.run(  # noqa: S603
            [bash, "-n", str(INSTALLER)],
            capture_output=True,
            text=True,
            timeout=20,
            check=False,
        )
        assert result.returncode == 0, result.stderr


def test_session_desktop_commands_and_direct_wallpaper(tmp_path: Path) -> None:
    fake_bin = tmp_path / "fake-bin"
    fake_bin.mkdir()
    log = tmp_path / "commands.log"
    ipc_log = tmp_path / "ipc.log"
    brightness_file = tmp_path / "brightness.json"
    brightness_file.write_text(
        '{"available":true,"percent":50,"display":"eDP-1","backend":"ddcutil","error":null}\n',
        encoding="utf-8",
    )
    write_exec(
        fake_bin / "loginctl",
        "#!/bin/sh\necho \"loginctl $*\" >> \"$CMD_LOG\"\n",
    )
    write_exec(
        fake_bin / "systemctl",
        "#!/bin/sh\necho \"systemctl $*\" >> \"$CMD_LOG\"\n",
    )
    write_exec(
        fake_bin / "kscreen-doctor",
        "#!/bin/sh\necho \"kscreen-doctor $*\" >> \"$CMD_LOG\"\n",
    )
    write_exec(
        fake_bin / "niri",
        "#!/bin/sh\necho \"niri $*\" >> \"$CMD_LOG\"\n",
    )
    write_exec(
        fake_bin / "kcolorchooser",
        "#!/bin/sh\necho \"kcolorchooser $*\" >> \"$CMD_LOG\"\n",
    )
    write_exec(
        fake_bin / "caparazon-shell-ipc",
        "#!/bin/sh\necho \"$*\" >> \"$IPC_LOG\"\n",
    )
    write_exec(
        fake_bin / "caparazon-wm",
        f"""#!/bin/sh
echo "caparazon-wm $*" >> "$CMD_LOG"
case "$1" in
  detect) echo "${{WM_DETECT:-kwin}}" ;;
  brightness)
    if [ "$2" = "--set" ]; then
      printf '{{"available":true,"percent":%s,"display":"eDP-1","backend":"ddcutil","error":null}}\\n' "$3" > "{brightness_file}"
    fi
    /bin/cat "{brightness_file}"
    ;;
esac
exit 0
""",
    )
    env, config, _cache, home = make_env(
        tmp_path,
        path=str(fake_bin),
        extra={
            "CMD_LOG": str(log),
            "IPC_LOG": str(ipc_log),
            "CAPARAZON_NO_SYSTEMCTL": "",
            "WM_DETECT": "kwin",
        },
    )
    env["CAPARAZON_REPO"] = str(REPOSITORY_ROOT)

    assert run_cli(env, "lock").returncode == 0
    assert run_cli(env, "suspend").returncode == 0
    assert run_cli(env, "screen", "off").returncode == 0
    assert run_cli(env, "screen", "on").returncode == 0
    assert run_cli(env, "screen", "quizas").returncode == 2
    niri_env = dict(env, WM_DETECT="niri")
    assert run_cli(niri_env, "screen", "off").returncode == 0
    assert run_cli(niri_env, "screen", "on").returncode == 0

    shown = run_cli(env, "brightness")
    assert shown.returncode == 0, shown.stderr
    assert "50%" in shown.stdout
    assert run_cli(env, "brightness", "30").returncode == 0
    assert run_cli(env, "brightness", "+15").returncode == 0
    assert run_cli(env, "brightness", "-5").returncode == 0
    assert run_cli(env, "brightness", "-s").returncode == 0
    saved = json.loads((config / "brightness.json").read_text(encoding="utf-8"))
    assert saved["percent"] == 40
    assert run_cli(env, "brightness", "10").returncode == 0
    assert run_cli(env, "brightness", "-r").returncode == 0
    assert json.loads(brightness_file.read_text(encoding="utf-8"))["percent"] == 40
    assert run_cli(env, "brightness", "150").returncode == 2

    assert run_cli(env, "screenshot", "region").returncode == 0
    assert run_cli(env, "screenshot", "todo").returncode == 2
    assert run_cli(env, "record", "status").returncode == 0
    assert run_cli(env, "nightlight", "off").returncode == 0
    assert run_cli(env, "power-profile", "balanced").returncode == 0
    assert run_cli(env, "colorpicker").returncode == 0

    assert run_cli(env, "menu").returncode == 0
    ipc_log.write_text("", encoding="utf-8")
    assert run_cli(env, "run", "calendar").returncode == 0
    assert run_cli(env, "toggle", "menu").returncode == 0
    assert run_cli(env, "run", "no-existe").returncode == 2
    assert ipc_log.read_text(encoding="utf-8").splitlines() == [
        "menu2 open calendario",
        "menu toggle",
    ]

    lines = log.read_text(encoding="utf-8").splitlines()
    assert "loginctl lock-session" in lines
    assert "systemctl suspend" in lines
    assert "kscreen-doctor --dpms off" in lines
    assert "kscreen-doctor --dpms on" in lines
    assert "niri msg action power-off-monitors" in lines
    assert "niri msg action power-on-monitors" in lines
    assert "caparazon-wm brightness --set 30" in lines
    assert "caparazon-wm brightness --set 40" in lines
    assert "caparazon-wm brightness --set 10" in lines
    assert "caparazon-wm screenshot region" in lines
    assert "caparazon-wm record status" in lines
    assert "caparazon-wm nightlight --off" in lines
    assert "caparazon-wm power-profile --set balanced" in lines
    assert "kcolorchooser --print" in lines

    # `wallpaper <archivo>` acepta la forma directa y opciones cortas.
    pictures = home / "Pictures"
    pictures.mkdir()
    image = pictures / "fondo.png"
    image.write_bytes(b"\x89PNG\r\n\x1a\nfalso")
    direct = run_cli(
        env,
        "wallpaper",
        str(image),
        "-scheme",
        "scheme-expressive",
        "-no-colors",
        "-no-restart",
    )
    assert direct.returncode == 0, direct.stderr
    data = json.loads((config / "wallpaper.json").read_text(encoding="utf-8"))
    assert data["current"] == str(image.resolve())
    assert data["scheme"] == "scheme-expressive"
    assert data["colorsFromWallpaper"] is False


def test_uninstall_works_without_repo_and_can_purge_config(tmp_path: Path) -> None:
    env, config, cache, home = make_env(tmp_path)
    config_home = Path(env["XDG_CONFIG_HOME"])
    data_home = Path(env["XDG_DATA_HOME"])
    shell = config_home / "quickshell" / "caparazon"
    (shell / "scripts").mkdir(parents=True)
    (shell / "shell.qml").write_text("// shell\n", encoding="utf-8")
    config.mkdir(parents=True, exist_ok=True)
    (config / "style.json").write_text('{"style":"oled"}\n', encoding="utf-8")
    (config / "update.conf").write_text("{}\n", encoding="utf-8")
    unit = config_home / "systemd" / "user" / "caparazon-shell.service"
    unit.parent.mkdir(parents=True)
    unit.write_text("[Service]\n", encoding="utf-8")
    dropin = config_home / "systemd" / "user" / "caparazon-shell.service.d"
    dropin.mkdir(parents=True)
    (dropin / "scale.conf").write_text("[Service]\n", encoding="utf-8")
    (config_home / "autostart").mkdir(parents=True)
    (config_home / "autostart" / "caparazon.desktop").write_text("Exec=x\n", encoding="utf-8")
    bin_dir = home / ".local" / "bin"
    bin_dir.mkdir(parents=True)
    for name in ("caparazon-wm", "caparazon", "caparazon-shell-ipc"):
        write_exec(bin_dir / name, "#!/bin/sh\nexit 0\n")
    (data_home / "applications").mkdir(parents=True)
    (data_home / "applications" / "net.local.caparazon-menu.desktop").write_text("x\n", encoding="utf-8")
    (data_home / "kglobalaccel").mkdir(parents=True)
    (data_home / "kglobalaccel" / "net.local.caparazon-menu.desktop").write_text("x\n", encoding="utf-8")
    cache.mkdir(parents=True, exist_ok=True)
    (cache / "waves.json").write_text("[]\n", encoding="utf-8")

    result = run_cli(env, "uninstall", "--yes")
    assert result.returncode == 0, result.stderr
    assert not shell.exists()
    assert not unit.exists()
    assert not dropin.exists()
    assert not (config_home / "autostart" / "caparazon.desktop").exists()
    assert not (bin_dir / "caparazon-wm").exists()
    assert not (data_home / "applications" / "net.local.caparazon-menu.desktop").exists()
    assert not (data_home / "kglobalaccel" / "net.local.caparazon-menu.desktop").exists()
    # La configuración del usuario se conserva sin --purge.
    assert (config / "style.json").is_file()
    assert (cache / "waves.json").is_file()

    write_exec(bin_dir / "caparazon", "#!/bin/sh\nexit 0\n")
    purged = run_cli(env, "remove", "--yes", "--purge")
    assert purged.returncode == 0, purged.stderr
    assert not bin_dir.exists() or not (bin_dir / "caparazon").exists()
    assert not config.exists()
    assert not cache.exists()
