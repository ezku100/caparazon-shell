"""Contrato y comportamiento del actualizador de la shell."""

from __future__ import annotations

import os
import subprocess
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
CHECK_SCRIPT = REPOSITORY_ROOT / "integration" / "bin" / "caparazon-update-check.sh"
UPDATE_SCRIPT = REPOSITORY_ROOT / "integration" / "bin" / "caparazon-update.sh"
QMLDIR = REPOSITORY_ROOT / "theme" / "qmldir"
UPDATE_STATUS = REPOSITORY_ROOT / "theme" / "UpdateStatus.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
CHIP = REPOSITORY_ROOT / "modules" / "bar" / "UpdateChip.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"
INSTALLER = REPOSITORY_ROOT / "install.sh"

GIT_ENV = os.environ | {
    "GIT_AUTHOR_NAME": "prueba",
    "GIT_AUTHOR_EMAIL": "prueba@example.com",
    "GIT_COMMITTER_NAME": "prueba",
    "GIT_COMMITTER_EMAIL": "prueba@example.com",
}


def run_git(cwd: Path, *args: str) -> None:
    subprocess.run(
        ["git", *args],
        cwd=cwd,
        check=True,
        capture_output=True,
        env=GIT_ENV,
    )


def build_clone(tmp_path: Path) -> tuple[Path, Path]:
    origin = tmp_path / "origin.git"
    subprocess.run(
        ["git", "init", "--bare", "--initial-branch=main", str(origin)],
        check=True,
        capture_output=True,
        env=GIT_ENV,
    )
    seed = tmp_path / "seed"
    run_git(tmp_path, "clone", str(origin), str(seed))
    (seed / "dato.txt").write_text("uno\n", encoding="utf-8")
    run_git(seed, "add", "dato.txt")
    run_git(seed, "commit", "-m", "inicial")
    run_git(seed, "push", "-u", "origin", "main")
    work = tmp_path / "work"
    run_git(tmp_path, "clone", str(origin), str(work))
    return seed, work


def push_new_commit(seed: Path) -> None:
    (seed / "dato.txt").write_text("dos\n", encoding="utf-8")
    run_git(seed, "commit", "-am", "segundo")
    run_git(seed, "push", "origin", "main")


def check(work: Path) -> str:
    result = subprocess.run(
        ["bash", str(CHECK_SCRIPT), str(work), "main"],
        capture_output=True,
        text=True,
        check=True,
    )
    return result.stdout.strip()


def test_check_reports_uptodate(tmp_path: Path) -> None:
    _, work = build_clone(tmp_path)

    assert check(work) == "uptodate"


def test_check_reports_available_clean(tmp_path: Path) -> None:
    seed, work = build_clone(tmp_path)
    push_new_commit(seed)

    assert check(work) == "available 1 clean"


def test_check_reports_available_dirty(tmp_path: Path) -> None:
    seed, work = build_clone(tmp_path)
    push_new_commit(seed)
    (work / "dato.txt").write_text("local\n", encoding="utf-8")

    # Primera línea: el estado; después, los archivos que bloquean.
    assert check(work) == "available 1 dirty\ndato.txt"


def test_check_ignores_untracked_files(tmp_path: Path) -> None:
    _, work = build_clone(tmp_path)
    (work / "basura.log").write_text("x\n", encoding="utf-8")

    assert check(work) == "uptodate"


def test_check_reports_norepo(tmp_path: Path) -> None:
    plain = tmp_path / "sincopia"
    plain.mkdir()

    assert check(plain) == "norepo"


def test_check_reports_offline(tmp_path: Path) -> None:
    _, work = build_clone(tmp_path)
    run_git(work, "remote", "set-url", "origin", str(tmp_path / "no-existe"))

    assert check(work) == "offline"


def test_update_refuses_dirty_repo(tmp_path: Path) -> None:
    seed, work = build_clone(tmp_path)
    push_new_commit(seed)
    (work / "dato.txt").write_text("local\n", encoding="utf-8")
    cache = tmp_path / "cache"
    env = os.environ | {"XDG_CACHE_HOME": str(cache)}

    result = subprocess.run(
        ["bash", str(UPDATE_SCRIPT), str(work), str(work), "main"],
        capture_output=True,
        text=True,
        env=env,
    )

    assert result.returncode == 2
    assert (work / "dato.txt").read_text(encoding="utf-8") == "local\n"
    log = (cache / "caparazon" / "update.log").read_text(encoding="utf-8")
    assert "cambios locales" in log


def test_update_status_keeps_the_dirty_files() -> None:
    """Los archivos que bloquean llegan a la shell para nombrarlos."""
    contents = UPDATE_STATUS.read_text(encoding="utf-8")

    assert "property var dirtyFiles" in contents
    assert "root.dirtyFiles = files" in contents
    # Un estado sin cambios locales los limpia (nada obsoleto que mostrar).
    assert contents.count("root.dirtyFiles = []") >= 3


def test_panel_suggests_rewriting_the_local_changes() -> None:
    """El veto ya no es un callejón sin salida: la tarjeta explica qué
    archivos están, qué hacer (reescribirlos) y por qué (puede romper la
    shell). El botón sigue en pausa hasta resolverlos."""
    contents = PANEL.read_text(encoding="utf-8")

    assert "Reescríbelos antes de actualizar" in contents
    assert "puede romper la shell" in contents
    assert "actualiza a mano" not in contents
    assert "UpdateStatus.dirtyFiles" in contents
    # El veto se mantiene: el actualizador no toca un repo dirty.
    assert "root.state !== \"available\" || root.dirty" in UPDATE_STATUS.read_text(
        encoding="utf-8"
    )


def test_theme_registers_update_status() -> None:
    assert "singleton UpdateStatus 1.0 UpdateStatus.qml" in QMLDIR.read_text(
        encoding="utf-8"
    )


def test_update_status_checks_periodically_and_restarts_out_of_band() -> None:
    contents = UPDATE_STATUS.read_text(encoding="utf-8")

    assert "caparazon-update-check.sh" in contents
    assert "caparazon-update.sh" in contents
    assert "systemd-run" in contents
    assert "interval: 3600000" in contents


def test_pending_text_uses_the_singular_for_one_commit() -> None:
    contents = UPDATE_STATUS.read_text(encoding="utf-8")

    assert "pendingText" in contents
    assert '"1 commit nuevo en "' in contents


def test_bar_shows_the_chip_and_opens_configs() -> None:
    bar = BAR.read_text(encoding="utf-8")
    chip = CHIP.read_text(encoding="utf-8")

    assert "UpdateChip" in bar
    assert 'openSecondMenu("configs")' in bar
    assert "UpdateStatus.pending" in chip


def test_chip_sits_left_of_the_clock() -> None:
    contents = BAR.read_text(encoding="utf-8")
    center = contents.index("id: centerCluster")
    chip = contents.index("UpdateChip {", center)
    clock = contents.index("Clock {", center)

    assert center < chip < clock


def test_chip_animates_in_like_the_notification() -> None:
    chip = CHIP.read_text(encoding="utf-8")

    assert "width: shown ? (root.vertical ? Theme.barHeight : 26) : 0" in chip
    assert "visible: shown || width > 0.5" in chip
    assert "Behavior on width" in chip


def test_panel_offers_the_update_action() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert "UpdateStatus.pending" in contents
    assert "UpdateStatus.startUpdate()" in contents


def test_panel_offers_a_manual_check() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    # El botón es contextual: buscar actualizaciones, buscando, actualizando
    # o aplicar la pendiente.
    assert '"Buscar actualizaciones"' in contents
    assert '"Actualizando…"' in contents
    assert '"Buscando…"' in contents
    assert '"Actualizar ahora"' in contents
    assert "UpdateStatus.refresh()" in contents
    assert "UpdateStatus.loaded" in contents


def test_the_updater_restarts_the_current_service() -> None:
    """El actualizador reinicia la unit que crea install.sh, no la vieja
    de autostart: con el nombre viejo el restart siempre falla y el
    relanzonqueo manual compite con el Restart=on-failure del servicio
    (dos quickshell a la vez)."""
    contents = UPDATE_SCRIPT.read_text(encoding="utf-8")

    assert "systemctl --user restart caparazon-shell.service" in contents
    assert "app-caparazon@autostart.service" not in contents


def test_installer_registers_the_updater() -> None:
    contents = INSTALLER.read_text(encoding="utf-8")

    assert "caparazon-update-check.sh" in contents
    assert "caparazon-update.sh" in contents
    assert "update.conf" in contents
    for key in ('"repo"', '"branch"', '"shell"'):
        assert key in contents


def test_update_recovers_from_rewritten_history(tmp_path: Path) -> None:
    """Un force-push en el remoto no debe dejar el actualizador tronado."""
    seed, work = build_clone(tmp_path)
    # Reescritura: el remoto reemplaza su historial por otro commit raíz.
    run_git(seed, "checkout", "--orphan", "reescrita")
    (seed / "dato.txt").write_text("reescrito\n", encoding="utf-8")
    run_git(seed, "add", "dato.txt")
    run_git(seed, "commit", "-m", "historial nuevo")
    run_git(seed, "push", "--force", "origin", "reescrita:main")

    env = os.environ | {"XDG_CACHE_HOME": str(tmp_path / "cache")}
    result = subprocess.run(
        ["bash", str(UPDATE_SCRIPT), str(work), "", "main"],
        capture_output=True,
        text=True,
        env=env,
    )

    assert result.returncode == 0
    assert (work / "dato.txt").read_text(encoding="utf-8") == "reescrito\n"
    branches = subprocess.run(
        ["git", "-C", str(work), "branch", "--list",
         "caparazon-respaldo-antes-de-actualizar"],
        capture_output=True,
        text=True,
        check=True,
    ).stdout
    assert "caparazon-respaldo-antes-de-actualizar" in branches
