"""Contrato del subcomando `keyboard-layout` de caparazon-wm (KDE kxkbrc)."""

from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path

from tests.support.backend import backend_binary

CLI = backend_binary("caparazon-wm")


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
        import stat
        import tempfile

        bindir = Path(tempfile.mkdtemp(prefix="cwm-keyboard-"))
        for name, body in fake_bin.items():
            path = bindir / name
            path.write_text(body, encoding="utf-8")
            path.chmod(path.stat().st_mode | stat.S_IXUSR)
        env["PATH"] = str(bindir) + os.pathsep + env.get("PATH", "")
    return subprocess.run(
        [str(CLI), *args],
        capture_output=True,
        text=True,
        env=env,
        timeout=30,
        check=False,
    )


def _keyboard_env(tmp_path: Path) -> dict[str, str]:
    home = tmp_path / "home"
    home.mkdir(exist_ok=True)
    return {"HOME": str(home), "XDG_CONFIG_HOME": str(home / ".config")}


def _state(tmp_path: Path) -> dict[str, object]:
    result = _run_cli(["keyboard-layout"], env_extra=_keyboard_env(tmp_path))
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def test_catalog_groups_spanish_latin_america_as_a_layout(tmp_path: Path) -> None:
    result = _run_cli(["keyboard-layout"], env_extra=_keyboard_env(tmp_path))
    languages = json.loads(result.stdout)["languages"]
    spanish = next(item for item in languages if item["label"] == "Español")
    assert {"layout": "es", "variant": "", "label": "España"} in spanish["options"]
    assert {
        "layout": "latam",
        "variant": "",
        "label": "Latinoamérica",
    } in spanish["options"]


def test_catalog_covers_the_common_languages(tmp_path: Path) -> None:
    languages = _state(tmp_path)["languages"]
    assert [item["label"] for item in languages] == [
        "Español",
        "Inglés",
        "Portugués",
        "Francés",
        "Alemán",
        "Italiano",
        "Japonés",
    ]


def test_reports_default_when_there_is_no_config(tmp_path: Path) -> None:
    payload = _state(tmp_path)
    assert payload["layout"] == "us"
    assert payload["configured"] is False
    assert payload["label"] == "Inglés · EE. UU."


def test_reads_kxkbrc_layout_and_variant(tmp_path: Path) -> None:
    env = _keyboard_env(tmp_path)
    config = Path(env["XDG_CONFIG_HOME"]) / "kxkbrc"
    config.parent.mkdir(parents=True, exist_ok=True)
    config.write_text(
        "[Layout]\nLayoutList=es\nVariantList=\nUse=true\n", encoding="utf-8"
    )
    payload = _state(tmp_path)
    assert payload["layout"] == "es"
    assert payload["label"] == "Español · España"
    assert payload["configured"] is True


def test_set_updates_kxkbrc_and_accepts_variant(tmp_path: Path) -> None:
    env = _keyboard_env(tmp_path)
    result = _run_cli(["keyboard-layout", "--set", "us", "intl"], env_extra=env)
    assert result.returncode == 0, result.stderr
    config = Path(env["XDG_CONFIG_HOME"]) / "kxkbrc"
    written = config.read_text(encoding="utf-8")
    assert "LayoutList=us" in written
    assert "VariantList=intl" in written
    payload = _state(tmp_path)
    assert payload["layout"] == "us"
    assert payload["variant"] == "intl"
    assert payload["label"] == "Inglés · EE. UU., internacional"


def test_set_uses_kwriteconfig6_when_available(tmp_path: Path) -> None:
    env = _keyboard_env(tmp_path)
    log = tmp_path / "kwrite.log"
    result = _run_cli(
        ["keyboard-layout", "--set", "latam"],
        env_extra=env,
        fake_bin={
            "kwriteconfig6": (
                "#!/bin/sh\n"
                f"printf '%s\\n' \"$*\" >> '{log}'\n"
                "exit 0\n"
            )
        },
    )
    assert result.returncode == 0, result.stderr
    calls = log.read_text(encoding="utf-8")
    assert "--file kxkbrc" in calls
    assert "--key LayoutList latam" in calls


def test_set_rejects_an_unknown_combination(tmp_path: Path) -> None:
    env = _keyboard_env(tmp_path)
    result = _run_cli(["keyboard-layout", "--set", "es", "latam"], env_extra=env)
    assert result.returncode == 1
    assert "es" in result.stderr
    assert "latam" in result.stderr


def test_usage_lists_keyboard_layout() -> None:
    result = _run_cli([])
    assert "keyboard-layout" in result.stderr
