"""Contrato KDE del subcomando `app-theme` de caparazon-wm."""

from __future__ import annotations

import json
import os
import subprocess
from pathlib import Path

from tests.support.backend import backend_binary

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
CLI = backend_binary("caparazon-wm")

_TOKEN_NAMES = [
    "surface", "surfaceContainerLowest", "surfaceContainerLow",
    "surfaceContainer", "surfaceContainerHigh", "surfaceContainerHighest",
    "fgSurface", "fgSurfaceVariant", "outline", "outlineVariant",
    "primary", "fgPrimary", "secondary", "tertiary", "error",
    "errorContainer", "fgErrorContainer",
]


def _palette(**overrides: str) -> dict[str, str]:
    base = {
        "surface": "#101010",
        "surfaceContainerLowest": "#080808",
        "surfaceContainerLow": "#0c0c0c",
        "surfaceContainer": "#121212",
        "surfaceContainerHigh": "#181818",
        "surfaceContainerHighest": "#1e1e1e",
        "fgSurface": "#f2f2f2",
        "fgSurfaceVariant": "#b8b8b8",
        "outline": "#6e6e6e",
        "outlineVariant": "#2a2a2a",
        "primary": "#ff908d",
        "fgPrimary": "#680012",
        "secondary": "#ff908d",
        "tertiary": "#4ccfdf",
        "error": "#ff9285",
        "errorContainer": "#930009",
        "fgErrorContainer": "#ffc9c3",
    }
    base.update(overrides)
    return base


_PALETTE_FILES = {
    "material": "colors.json",
    "oled": "colors-oled.json",
    "perla": "colors-perla.json",
    "ghost": "colors-ghost.json",
    "mamba-negra": "colors-mamba-negra.json",
}


def _env(tmp_path: Path, style: str = "material") -> tuple[dict[str, str], Path]:
    home = tmp_path / "home"
    config = home / ".config"
    cache = home / ".cache"
    for folder in (config / "caparazon", cache / "caparazon"):
        folder.mkdir(parents=True, exist_ok=True)
    (config / "caparazon" / "style.json").write_text(
        json.dumps({"style": style}), encoding="utf-8"
    )
    (cache / "caparazon" / _PALETTE_FILES[style]).write_text(
        json.dumps(_palette()), encoding="utf-8"
    )
    env = os.environ.copy()
    env.update({
        "HOME": str(home),
        "XDG_CONFIG_HOME": str(config),
        "XDG_CACHE_HOME": str(cache),
        "XDG_DATA_HOME": str(home / ".local" / "share"),
    })
    return env, home


def _run(args: list[str], env: dict[str, str]) -> subprocess.CompletedProcess[str]:
    return subprocess.run(
        [str(CLI), *args],
        capture_output=True,
        text=True,
        env=env,
        timeout=30,
        check=False,
    )


def test_app_theme_state_lists_17_tokens_for_active_style(tmp_path: Path) -> None:
    env, _ = _env(tmp_path, style="oled")
    result = _run(["app-theme"], env)
    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)
    assert payload["style"] == "oled"
    assert [item["name"] for item in payload["tokens"]] == _TOKEN_NAMES
    tertiary = next(item for item in payload["tokens"] if item["name"] == "tertiary")
    assert tertiary["hex"] == "#4ccfdf"
    assert payload["engineAvailable"] is False


def test_app_theme_token_order_matches_required_tokens_file() -> None:
    required = REPOSITORY_ROOT / "integration" / "theme" / "required-tokens.txt"
    lines = required.read_text(encoding="utf-8").splitlines()
    assert [line.strip() for line in lines if line.strip()] == _TOKEN_NAMES


def test_app_theme_state_follows_style_json(tmp_path: Path) -> None:
    env, home = _env(tmp_path, style="oled")
    (home / ".config" / "caparazon" / "style.json").write_text(
        json.dumps({"style": "perla"}), encoding="utf-8"
    )
    result = _run(["app-theme"], env)
    assert json.loads(result.stdout)["style"] == "perla"


def test_app_theme_state_uses_material_when_style_missing(tmp_path: Path) -> None:
    env, home = _env(tmp_path, style="oled")
    (home / ".config" / "caparazon" / "style.json").unlink()
    result = _run(["app-theme"], env)
    payload = json.loads(result.stdout)
    assert payload["style"] == "material"
    assert payload["error"]


def test_app_theme_state_reports_invalid_palette(tmp_path: Path) -> None:
    env, home = _env(tmp_path)
    path = home / ".cache" / "caparazon" / "colors.json"
    path.write_text(json.dumps(_palette(primary="rojo")), encoding="utf-8")
    result = _run(["app-theme"], env)
    payload = json.loads(result.stdout)
    assert payload["error"]
    assert len(payload["tokens"]) == 17
    assert all(item["hex"] == "" for item in payload["tokens"])


def test_app_theme_state_accepts_uppercase_hex(tmp_path: Path) -> None:
    env, home = _env(tmp_path, style="perla")
    path = home / ".cache" / "caparazon" / "colors-perla.json"
    path.write_text(json.dumps(_palette(surface="#FAF9F6")), encoding="utf-8")
    result = _run(["app-theme"], env)
    payload = json.loads(result.stdout)
    assert payload["error"] == ""
    surface = next(item for item in payload["tokens"] if item["name"] == "surface")
    assert surface["hex"] == "#faf9f6"


def test_app_theme_state_reads_selection(tmp_path: Path) -> None:
    env, home = _env(tmp_path)
    (home / ".config" / "caparazon" / "app-theme.json").write_text(
        '{"token":"tertiary"}\n', encoding="utf-8"
    )
    result = _run(["app-theme"], env)
    assert json.loads(result.stdout)["selected"] == "tertiary"


def test_app_theme_cli_prints_state_json(tmp_path: Path) -> None:
    env, _ = _env(tmp_path)
    result = _run(["app-theme"], env)
    assert result.returncode == 0, result.stderr
    assert set(json.loads(result.stdout)) == {
        "style", "selected", "engineAvailable", "tokens", "error"
    }


def test_app_theme_cli_rejects_unknown_option(tmp_path: Path) -> None:
    env, _ = _env(tmp_path)
    result = _run(["app-theme", "--bogus"], env)
    assert result.returncode == 2
    assert "app-theme [--set" in result.stderr


def test_app_theme_set_refuses_in_kde_without_writes(tmp_path: Path) -> None:
    env, home = _env(tmp_path)
    before = {str(p): p.read_bytes() for p in home.rglob("*") if p.is_file()}
    result = _run(["app-theme", "--set", "primary"], env)
    assert result.returncode == 1
    assert "KDE" in result.stderr
    after = {str(p): p.read_bytes() for p in home.rglob("*") if p.is_file()}
    assert after == before


def test_app_theme_set_help_and_missing_token(tmp_path: Path) -> None:
    env, _ = _env(tmp_path)
    help_result = _run(["app-theme", "--help"], env)
    assert help_result.returncode == 2
    assert "app-theme [--set <token>]" in help_result.stderr
    missing = _run(["app-theme", "--set"], env)
    assert missing.returncode == 2
    assert "app-theme --set <token>" in missing.stderr
