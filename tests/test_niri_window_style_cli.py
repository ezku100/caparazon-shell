"""Contrato de los subcomandos window-style y window-behavior de caparazon-wm."""

from __future__ import annotations

import importlib.util
import json
import os
import stat
import subprocess
import sys
import tempfile
from pathlib import Path
from typing import TYPE_CHECKING

if TYPE_CHECKING:
    from types import ModuleType

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
CLI = REPOSITORY_ROOT / "integration" / "bin" / "caparazon-wm.py"


def _load_cli() -> ModuleType:
    spec = importlib.util.spec_from_file_location("caparazon_wm", CLI)
    assert spec is not None
    assert spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    return module


def _write_exec(path: Path, body: str) -> None:
    path.write_text(body, encoding="utf-8")
    path.chmod(path.stat().st_mode | stat.S_IXUSR)


def _run_cli(
    args: list[str],
    *,
    env_extra: dict[str, str] | None = None,
    fake_bin: dict[str, str] | None = None,
) -> subprocess.CompletedProcess[str]:
    env = os.environ.copy()
    env.pop("NIRI_SOCKET", None)
    if env_extra:
        env.update(env_extra)
    if fake_bin:
        bindir = Path(tempfile.mkdtemp(prefix="cwm-window-"))
        for name, body in fake_bin.items():
            _write_exec(bindir / name, body)
        env["PATH"] = str(bindir) + os.pathsep + env.get("PATH", "")
    return subprocess.run(  # noqa: S603
        ["python3", str(CLI), *args],  # noqa: S607
        capture_output=True,
        text=True,
        env=env,
        timeout=30,
        check=False,
    )


FAKE_NIRI_RELOAD = """#!/bin/sh
printf '%s\\n' "$*" >> "$NIRI_RELOAD_LOG"
case "$*" in
  *load-config-file*) exit 0 ;;
  *) exit 1 ;;
esac
"""

FAKE_NIRI_RELOAD_FAIL = """#!/bin/sh
printf '%s\\n' "$*" >> "$NIRI_RELOAD_LOG"
case "$*" in
  *load-config-file*) exit 1 ;;
  *) exit 1 ;;
esac
"""


def _niri_env(
    tmp_path: Path, *, with_socket: bool = True
) -> tuple[dict[str, str], Path]:
    home = tmp_path / "home"
    home.mkdir(exist_ok=True)
    config = home / ".config" / "niri" / "config.kdl"
    env = {
        "HOME": str(home),
        "XDG_CONFIG_HOME": str(home / ".config"),
        "NIRI_CONFIG": str(config),
        "NIRI_RELOAD_LOG": str(tmp_path / "niri-reload.log"),
    }
    if with_socket:
        env["NIRI_SOCKET"] = "/run/user/1000/niri.sock"
    return env, config


def _write_tree(config: Path, files: dict[str, str]) -> None:
    config.parent.mkdir(parents=True, exist_ok=True)
    (config.parent / "config.d").mkdir(exist_ok=True)
    for name, body in files.items():
        (config.parent / name).write_text(body, encoding="utf-8")


LAYOUT = """// 20 layout
layout {
    gaps 16
    center-focused-column "always"
    always-center-single-column
    focus-ring { off }
}
"""
BORDER_ACCENT = """// 25 borde generado por accent-theme
layout {
    border {
        on
        width 2
        active-color "#ae59c8"
        inactive-color "#452350"
        urgent-color "#cc4444"
    }
}
"""
WINDOW_RULES = """// 30 reglas
window-rule {
    geometry-corner-radius 12
    clip-to-geometry true
    draw-border-with-background false
}
"""
INPUT = """input {
    keyboard {
        xkb {
            layout "latam"
        }
    }
    // focus-follows-mouse max-scroll-amount="0%"
}
"""


def test_window_style_reads_effective_values_and_accent_auto(tmp_path: Path) -> None:
    env, config = _niri_env(tmp_path)
    _write_tree(
        config,
        {
            "config.d/10-input.kdl": INPUT,
            "config.d/20-layout.kdl": LAYOUT,
            "config.d/25-border-accent.kdl": BORDER_ACCENT,
            "config.d/30-window-rules.kdl": WINDOW_RULES,
        },
    )
    config.write_text(
        'include "config.d/10-input.kdl"\n'
        'include "config.d/20-layout.kdl"\n'
        'include "config.d/25-border-accent.kdl"\n'
        'include "config.d/30-window-rules.kdl"\n',
        encoding="utf-8",
    )
    result = _run_cli(["window-style"], env_extra=env)
    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)
    assert payload == {
        "cornerRadius": 12,
        "gaps": 16,
        "borderWidth": 2,
        "borderAuto": True,
        "borderColor": "#ae59c8",
        "error": "",
    }


def test_window_behavior_reads_commented_focus_and_center(tmp_path: Path) -> None:
    env, config = _niri_env(tmp_path)
    _write_tree(
        config,
        {
            "config.d/10-input.kdl": INPUT,
            "config.d/20-layout.kdl": LAYOUT,
        },
    )
    config.write_text(
        'include "config.d/10-input.kdl"\ninclude "config.d/20-layout.kdl"\n',
        encoding="utf-8",
    )
    result = _run_cli(["window-behavior"], env_extra=env)
    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout) == {
        "focusFollowsMouse": False,
        "centerWindows": True,
        "error": "",
    }


def test_window_style_non_niri_reports_error(tmp_path: Path) -> None:
    env, _config = _niri_env(tmp_path, with_socket=False)
    result = _run_cli(
        ["window-style"],
        env_extra=env,
        fake_bin={
            "busctl": '#!/bin/sh\necho \'s "DP-1"\'\n',
            "niri": "#!/bin/sh\nexit 1\n",
        },
    )
    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)
    assert "sólo niri" in payload["error"]
    assert payload["cornerRadius"] == 12


def test_window_behavior_non_niri_reports_error(tmp_path: Path) -> None:
    env, _config = _niri_env(tmp_path, with_socket=False)
    result = _run_cli(
        ["window-behavior"],
        env_extra=env,
        fake_bin={
            "busctl": '#!/bin/sh\necho \'s "DP-1"\'\n',
            "niri": "#!/bin/sh\nexit 1\n",
        },
    )
    assert result.returncode == 0, result.stderr
    assert "sólo niri" in json.loads(result.stdout)["error"]


def test_window_style_set_updates_layout_rules_and_border_snippet(
    tmp_path: Path,
) -> None:
    env, config = _niri_env(tmp_path)
    _write_tree(
        config,
        {
            "config.d/10-input.kdl": INPUT,
            "config.d/20-layout.kdl": LAYOUT,
            "config.d/25-border-accent.kdl": BORDER_ACCENT,
            "config.d/30-window-rules.kdl": WINDOW_RULES,
        },
    )
    config.write_text(
        'include "config.d/10-input.kdl"\n'
        'include "config.d/20-layout.kdl"\n'
        'include "config.d/25-border-accent.kdl"\n'
        'include "config.d/30-window-rules.kdl"\n',
        encoding="utf-8",
    )
    result = _run_cli(
        [
            "window-style",
            "--set",
            "cornerRadius=20",
            "gaps=8",
            "borderWidth=4",
        ],
        env_extra=env,
        fake_bin={"niri": FAKE_NIRI_RELOAD},
    )
    assert result.returncode == 0, result.stderr
    layout = (config.parent / "config.d/20-layout.kdl").read_text(encoding="utf-8")
    assert "gaps 8" in layout
    assert "// 20 layout" in layout
    assert "center-focused-column" in layout
    rules = (config.parent / "config.d/30-window-rules.kdl").read_text(
        encoding="utf-8"
    )
    assert "geometry-corner-radius 20" in rules
    assert "draw-border-with-background false" in rules
    snippet = (config.parent / "config.d/26-shell-window-style.kdl").read_text(
        encoding="utf-8"
    )
    assert "width 4" in snippet
    assert "active-color" not in snippet
    root = config.read_text(encoding="utf-8")
    assert root.count('include "config.d/26-shell-window-style.kdl"') == 1
    assert root.index('include "config.d/25-border-accent.kdl"') < root.index(
        'include "config.d/26-shell-window-style.kdl"'
    )
    assert "msg action load-config-file" in Path(env["NIRI_RELOAD_LOG"]).read_text(
        encoding="utf-8"
    )
    state = json.loads(_run_cli(["window-style"], env_extra=env).stdout)
    assert state["cornerRadius"] == 20
    assert state["gaps"] == 8
    assert state["borderWidth"] == 4
    assert state["borderAuto"] is True


def test_window_style_manual_border_color_and_return_to_auto(
    tmp_path: Path,
) -> None:
    env, config = _niri_env(tmp_path)
    _write_tree(
        config,
        {
            "config.d/20-layout.kdl": LAYOUT,
            "config.d/25-border-accent.kdl": BORDER_ACCENT,
        },
    )
    config.write_text(
        'include "config.d/20-layout.kdl"\n'
        'include "config.d/25-border-accent.kdl"\n',
        encoding="utf-8",
    )
    result = _run_cli(
        ["window-style", "--set", "borderColor=#ff8800", "borderWidth=3"],
        env_extra=env,
        fake_bin={"niri": FAKE_NIRI_RELOAD},
    )
    assert result.returncode == 0, result.stderr
    snippet = config.parent / "config.d/26-shell-window-style.kdl"
    text = snippet.read_text(encoding="utf-8")
    assert "width 3" in text
    assert 'active-color "#ff8800"' in text
    assert "inactive-color" in text
    state = json.loads(_run_cli(["window-style"], env_extra=env).stdout)
    assert state["borderAuto"] is False
    assert state["borderColor"] == "#ff8800"

    result = _run_cli(
        ["window-style", "--set", "borderAuto=true"],
        env_extra=env,
        fake_bin={"niri": FAKE_NIRI_RELOAD},
    )
    assert result.returncode == 0, result.stderr
    text = snippet.read_text(encoding="utf-8")
    assert "width 3" in text
    assert "active-color" not in text
    state = json.loads(_run_cli(["window-style"], env_extra=env).stdout)
    assert state["borderAuto"] is True
    assert state["borderColor"] == "#ae59c8"


def test_window_style_rejects_invalid_values_without_writing(tmp_path: Path) -> None:
    env, config = _niri_env(tmp_path)
    _write_tree(
        config,
        {
            "config.d/20-layout.kdl": LAYOUT,
            "config.d/25-border-accent.kdl": BORDER_ACCENT,
        },
    )
    config.write_text(
        'include "config.d/20-layout.kdl"\n'
        'include "config.d/25-border-accent.kdl"\n',
        encoding="utf-8",
    )
    for assignments in (
        ["gaps=-1"],
        ["cornerRadius=abc"],
        ["borderWidth=99"],
        ["borderColor=purple"],
        ["unknown=1"],
    ):
        result = _run_cli(
            ["window-style", "--set", *assignments],
            env_extra=env,
            fake_bin={"niri": FAKE_NIRI_RELOAD},
        )
        assert result.returncode == 1
        assert result.stderr.strip() != ""
    assert "gaps 16" in (config.parent / "config.d/20-layout.kdl").read_text(
        encoding="utf-8"
    )
    assert not (config.parent / "config.d/26-shell-window-style.kdl").exists()


def test_window_style_reports_reload_failure_after_writing(tmp_path: Path) -> None:
    env, config = _niri_env(tmp_path)
    _write_tree(config, {"config.d/20-layout.kdl": LAYOUT})
    config.write_text('include "config.d/20-layout.kdl"\n', encoding="utf-8")
    result = _run_cli(
        ["window-style", "--set", "gaps=10"],
        env_extra=env,
        fake_bin={"niri": FAKE_NIRI_RELOAD_FAIL},
    )
    assert result.returncode == 1
    assert "no se pudo recargar niri" in result.stderr
    assert "gaps 10" in (config.parent / "config.d/20-layout.kdl").read_text(
        encoding="utf-8"
    )


def test_window_style_creates_missing_blocks_and_files(tmp_path: Path) -> None:
    env, config = _niri_env(tmp_path)
    config.parent.mkdir(parents=True, exist_ok=True)
    config.write_text("", encoding="utf-8")
    result = _run_cli(
        [
            "window-style",
            "--set",
            "cornerRadius=10",
            "gaps=6",
            "borderWidth=2",
        ],
        env_extra=env,
        fake_bin={"niri": FAKE_NIRI_RELOAD},
    )
    assert result.returncode == 0, result.stderr
    root = config.read_text(encoding="utf-8")
    assert "gaps 6" in root
    assert "geometry-corner-radius 10" in root
    assert 'include "config.d/26-shell-window-style.kdl"' in root
    assert (config.parent / "config.d/26-shell-window-style.kdl").is_file()


def test_window_behavior_set_updates_focus_and_center(tmp_path: Path) -> None:
    env, config = _niri_env(tmp_path)
    _write_tree(
        config,
        {
            "config.d/10-input.kdl": INPUT,
            "config.d/20-layout.kdl": LAYOUT,
        },
    )
    config.write_text(
        'include "config.d/10-input.kdl"\ninclude "config.d/20-layout.kdl"\n',
        encoding="utf-8",
    )
    result = _run_cli(
        ["window-behavior", "--set", "focusFollowsMouse=true", "centerWindows=true"],
        env_extra=env,
        fake_bin={"niri": FAKE_NIRI_RELOAD},
    )
    assert result.returncode == 0, result.stderr
    input_text = (config.parent / "config.d/10-input.kdl").read_text(
        encoding="utf-8"
    )
    assert 'focus-follows-mouse max-scroll-amount="0%"' in input_text
    assert 'layout "latam"' in input_text
    layout_text = (config.parent / "config.d/20-layout.kdl").read_text(
        encoding="utf-8"
    )
    assert 'center-focused-column "always"' in layout_text
    assert "always-center-single-column" in layout_text
    state = json.loads(_run_cli(["window-behavior"], env_extra=env).stdout)
    assert state["focusFollowsMouse"] is True
    assert state["centerWindows"] is True

    result = _run_cli(
        ["window-behavior", "--set", "focusFollowsMouse=false", "centerWindows=false"],
        env_extra=env,
        fake_bin={"niri": FAKE_NIRI_RELOAD},
    )
    assert result.returncode == 0, result.stderr
    input_text = (config.parent / "config.d/10-input.kdl").read_text(
        encoding="utf-8"
    )
    assert "focus-follows-mouse" not in "\n".join(
        line for line in input_text.splitlines() if not line.strip().startswith("//")
    )
    layout_text = (config.parent / "config.d/20-layout.kdl").read_text(
        encoding="utf-8"
    )
    assert "always-center-single-column" not in "\n".join(
        line for line in layout_text.splitlines() if not line.strip().startswith("//")
    )
    assert 'center-focused-column "never"' in layout_text
    state = json.loads(_run_cli(["window-behavior"], env_extra=env).stdout)
    assert state["focusFollowsMouse"] is False
    assert state["centerWindows"] is False


def test_window_behavior_rejects_invalid_values(tmp_path: Path) -> None:
    env, config = _niri_env(tmp_path)
    _write_tree(config, {"config.d/20-layout.kdl": LAYOUT})
    config.write_text('include "config.d/20-layout.kdl"\n', encoding="utf-8")
    result = _run_cli(
        ["window-behavior", "--set", "centerWindows=quizas"],
        env_extra=env,
        fake_bin={"niri": FAKE_NIRI_RELOAD},
    )
    assert result.returncode == 1
    assert "centerWindows" in result.stderr
    assert "always-center-single-column" in (
        config.parent / "config.d/20-layout.kdl"
    ).read_text(encoding="utf-8")


def test_usage_lists_window_commands() -> None:
    result = _run_cli([])
    assert "window-style" in result.stderr
    assert "window-behavior" in result.stderr


def test_center_windows_stays_in_layout_config_when_toggled_back_on(
    tmp_path: Path,
) -> None:
    """Apagar y volver a encender el centrado no debe escribir en el snippet
    generado del borde: un cambio de borde lo regeneraría y se perdería."""
    env, config = _niri_env(tmp_path)
    _write_tree(
        config,
        {
            "config.d/10-input.kdl": INPUT,
            "config.d/20-layout.kdl": LAYOUT,
            "config.d/25-border-accent.kdl": BORDER_ACCENT,
            "config.d/30-window-rules.kdl": WINDOW_RULES,
        },
    )
    config.write_text(
        'include "config.d/10-input.kdl"\n'
        'include "config.d/20-layout.kdl"\n'
        'include "config.d/25-border-accent.kdl"\n'
        'include "config.d/30-window-rules.kdl"\n',
        encoding="utf-8",
    )
    result = _run_cli(
        ["window-style", "--set", "borderWidth=3"],
        env_extra=env,
        fake_bin={"niri": FAKE_NIRI_RELOAD},
    )
    assert result.returncode == 0, result.stderr
    snippet = config.parent / "config.d/26-shell-window-style.kdl"
    assert snippet.is_file()

    for value in ("false", "true"):
        result = _run_cli(
            ["window-behavior", "--set", f"centerWindows={value}"],
            env_extra=env,
            fake_bin={"niri": FAKE_NIRI_RELOAD},
        )
        assert result.returncode == 0, result.stderr

    layout_path = config.parent / "config.d/20-layout.kdl"
    layout_text = layout_path.read_text(encoding="utf-8")
    assert 'center-focused-column "always"' in layout_text
    assert "always-center-single-column" in layout_text
    snippet_text = snippet.read_text(encoding="utf-8")
    assert "center-focused-column" not in snippet_text
    assert "always-center-single-column" not in snippet_text

    # Cambiar luego el borde regenera el snippet y no debe tumbar el centrado.
    result = _run_cli(
        ["window-style", "--set", "borderWidth=4"],
        env_extra=env,
        fake_bin={"niri": FAKE_NIRI_RELOAD},
    )
    assert result.returncode == 0, result.stderr
    behavior = json.loads(_run_cli(["window-behavior"], env_extra=env).stdout)
    assert behavior["centerWindows"] is True


def test_user_changes_survive_a_fresh_process_and_theme_regeneration(
    tmp_path: Path,
) -> None:
    """Tras aplicar, un proceso nuevo (como al reiniciar) lee lo mismo y
    regenerar 25-border-accent no pisa borde, ventanas ni teclado."""
    env, config = _niri_env(tmp_path)
    _write_tree(
        config,
        {
            "config.d/10-input.kdl": INPUT,
            "config.d/20-layout.kdl": LAYOUT,
            "config.d/25-border-accent.kdl": BORDER_ACCENT,
            "config.d/30-window-rules.kdl": WINDOW_RULES,
        },
    )
    config.write_text(
        'include "config.d/10-input.kdl"\n'
        'include "config.d/20-layout.kdl"\n'
        'include "config.d/25-border-accent.kdl"\n'
        'include "config.d/30-window-rules.kdl"\n',
        encoding="utf-8",
    )
    for args in (
        [
            "window-style",
            "--set",
            "cornerRadius=18",
            "gaps=10",
            "borderWidth=3",
            "borderColor=#ff8800",
        ],
        ["window-behavior", "--set", "focusFollowsMouse=true", "centerWindows=true"],
        ["keyboard-layout", "--set", "es"],
    ):
        result = _run_cli(
            args, env_extra=env, fake_bin={"niri": FAKE_NIRI_RELOAD}
        )
        assert result.returncode == 0, result.stderr

    # Simular que accent-theme reescribe su snippet al arrancar la sesión.
    (config.parent / "config.d/25-border-accent.kdl").write_text(
        BORDER_ACCENT, encoding="utf-8"
    )

    style = json.loads(_run_cli(["window-style"], env_extra=env).stdout)
    assert style["cornerRadius"] == 18
    assert style["gaps"] == 10
    assert style["borderWidth"] == 3
    assert style["borderAuto"] is False
    assert style["borderColor"] == "#ff8800"

    behavior = json.loads(_run_cli(["window-behavior"], env_extra=env).stdout)
    assert behavior["focusFollowsMouse"] is True
    assert behavior["centerWindows"] is True

    keyboard = json.loads(_run_cli(["keyboard-layout"], env_extra=env).stdout)
    assert keyboard["layout"] == "es"
    assert keyboard["variant"] == ""

    root = config.read_text(encoding="utf-8")
    assert root.count('include "config.d/26-shell-window-style.kdl"') == 1
    assert root.index('include "config.d/25-border-accent.kdl"') < root.index(
        'include "config.d/26-shell-window-style.kdl"'
    )
    snippet = (config.parent / "config.d/26-shell-window-style.kdl").read_text(
        encoding="utf-8"
    )
    assert "width 3" in snippet
    assert 'active-color "#ff8800"' in snippet
