"""Rutas XDG y escrituras atómicas del backend y scripts de apoyo."""

from __future__ import annotations

import contextlib
import hashlib
import http.server
import json
import os
import shutil
import subprocess
import threading
from pathlib import Path
from typing import TYPE_CHECKING

import pytest

from tests.support.backend_helpers import build_backend

if TYPE_CHECKING:
    from collections.abc import Generator

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
FIXTURE = REPOSITORY_ROOT / "tests" / "support" / "calendario-ejemplo.ics"
WEATHER_SCRIPT = REPOSITORY_ROOT / "modules" / "secondmenu" / "weather.sh"


@contextlib.contextmanager
def local_ics_server(body: str) -> Generator[str]:
    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            payload = body.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/calendar")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)

        def log_message(self, format: str, *args: object) -> None:
            return

    server = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Handler)
    thread = threading.Thread(target=server.serve_forever, daemon=True)
    thread.start()
    try:
        host, port = server.server_address[:2]
        yield f"http://{host}:{port}/basic.ics"
    finally:
        server.shutdown()
        server.server_close()
        thread.join(timeout=5)


@pytest.fixture(scope="module")
def state_binary(tmp_path_factory: pytest.TempPathFactory) -> Path:
    return build_backend("caparazon-state", tmp_path_factory.mktemp("state-xdg"))


@pytest.fixture(scope="module")
def gcal_binary(tmp_path_factory: pytest.TempPathFactory) -> Path:
    return build_backend("caparazon-gcal", tmp_path_factory.mktemp("gcal-xdg"))


@pytest.fixture(scope="module")
def lyrics_binary(tmp_path_factory: pytest.TempPathFactory) -> Path:
    return build_backend("caparazon-lyrics", tmp_path_factory.mktemp("lyrics-xdg"))


def test_state_scale_dropin_uses_the_real_xdg_config_home(
    state_binary: Path, tmp_path: Path
) -> None:
    home = tmp_path / "home"
    home.mkdir()
    xdg_config = tmp_path / "xdg-config"
    env_path = xdg_config / "caparazon" / "scale.env"
    dropin = (
        xdg_config
        / "systemd"
        / "user"
        / "caparazon-shell.service.d"
        / "scale.conf"
    )
    env = {
        "HOME": str(home),
        "XDG_CONFIG_HOME": str(xdg_config),
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
    }
    result = subprocess.run(  # noqa: S603
        [
            str(state_binary),
            "scale",
            str(env_path),
            str(dropin),
            "1.25",
        ],
        capture_output=True,
        text=True,
        env=env,
        timeout=20,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    assert env_path.read_text(encoding="utf-8") == "QT_SCALE_FACTOR=1.25\n"
    content = dropin.read_text(encoding="utf-8")
    assert f"EnvironmentFile=-{env_path}" in content
    assert "%h/.config" not in content
    assert env_path.stat().st_mode & 0o777 == 0o644
    assert dropin.stat().st_mode & 0o777 == 0o644


def test_state_scale_dropin_keeps_percent_h_for_default_config_home(
    state_binary: Path, tmp_path: Path
) -> None:
    home = tmp_path / "home"
    home.mkdir()
    env_path = home / ".config" / "caparazon" / "scale.env"
    dropin = (
        home
        / ".config"
        / "systemd"
        / "user"
        / "caparazon-shell.service.d"
        / "scale.conf"
    )
    env = {
        "HOME": str(home),
        "XDG_CONFIG_HOME": str(home / ".config"),
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
    }
    result = subprocess.run(  # noqa: S603
        [str(state_binary), "scale", str(env_path), str(dropin), "0.9"],
        capture_output=True,
        text=True,
        env=env,
        timeout=20,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    assert (
        "EnvironmentFile=-%h/.config/caparazon/scale.env"
        in dropin.read_text(encoding="utf-8")
    )


def test_state_atomic_write_sets_0644_and_preserves_existing_mode(
    state_binary: Path, tmp_path: Path
) -> None:
    target = tmp_path / "state" / "notifications.json"
    entry = json.dumps(
        {
            "appName": "Prueba",
            "summary": "Aviso",
            "body": "hola",
            "timestamp": 1000,
        }
    )
    env = {
        "HOME": str(tmp_path / "home"),
        "XDG_CONFIG_HOME": str(tmp_path / "xdg"),
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
    }
    result = subprocess.run(  # noqa: S603
        [str(state_binary), "add-history", "--path", str(target), "--entry", entry],
        capture_output=True,
        text=True,
        env=env,
        timeout=20,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    assert target.stat().st_mode & 0o777 == 0o644
    assert json.loads(target.read_text(encoding="utf-8"))["notifications"][0][
        "summary"
    ] == "Aviso"

    target.chmod(0o640)
    result = subprocess.run(  # noqa: S603
        [str(state_binary), "add-history", "--path", str(target), "--entry", entry],
        capture_output=True,
        text=True,
        env=env,
        timeout=20,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    assert target.stat().st_mode & 0o777 == 0o640


def test_gcal_respects_xdg_config_and_cache_home(
    gcal_binary: Path, tmp_path: Path
) -> None:
    home = tmp_path / "home"
    home.mkdir()
    xdg_config = tmp_path / "xdg-config"
    xdg_cache = tmp_path / "xdg-cache"
    config = xdg_config / "caparazon" / "calendar.json"
    config.parent.mkdir(parents=True)
    cache = xdg_cache / "caparazon" / "calendar"
    cache.mkdir(parents=True)
    config.write_text(
        json.dumps(
            {
                "calendars": [
                    {
                        "id": "trabajo",
                        "name": "Trabajo",
                        "color": "#4285F4",
                        "enabled": True,
                        "ical_url": "http://127.0.0.1:1/SECRETO/basic.ics",
                    }
                ]
            }
        ),
        encoding="utf-8",
    )
    (cache / "trabajo.ics").write_text(
        FIXTURE.read_text(encoding="utf-8"), encoding="utf-8"
    )
    env = {
        "HOME": str(home),
        "XDG_CONFIG_HOME": str(xdg_config),
        "XDG_CACHE_HOME": str(xdg_cache),
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
    }
    result = subprocess.run(  # noqa: S603
        [
            str(gcal_binary),
            "events",
            "--from",
            "2026-11-01",
            "--to",
            "2026-11-30",
        ],
        capture_output=True,
        text=True,
        env=env,
        timeout=20,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    payload = json.loads(result.stdout)
    assert payload["ok"] is True
    assert payload["stale"] is False
    assert "Daily sync" in result.stdout

    # set-url escribe la configuración en XDG_CONFIG_HOME/caparazon.
    with local_ics_server(FIXTURE.read_text(encoding="utf-8")) as url:
        linked = subprocess.run(  # noqa: S603
            [
                str(gcal_binary),
                "set-url",
                url,
                "--name",
                "Casa",
                "--color",
                "#34A853",
            ],
            capture_output=True,
            text=True,
            env=env,
            timeout=20,
            check=False,
        )
    assert linked.returncode == 0, linked.stderr
    stored = json.loads(config.read_text(encoding="utf-8"))
    assert any(cal["name"] == "Casa" for cal in stored["calendars"])
    assert config.stat().st_mode & 0o777 == 0o600
    assert not (home / ".config" / "caparazon" / "calendar.json").exists()
    assert not list(cache.glob("*.tmp"))
    assert not list(cache.glob(".*.tmp"))


def test_lyrics_respects_xdg_cache_home(
    lyrics_binary: Path, tmp_path: Path
) -> None:
    home = tmp_path / "home"
    home.mkdir()
    xdg_cache = tmp_path / "xdg-cache"
    cache = xdg_cache / "caparazon" / "lyrics"
    cache.mkdir(parents=True)
    key = hashlib.sha1(b"Artista|T\xc3\xadtulo").hexdigest()
    content = '{"syncedLyrics":"[00:01] hola","plainLyrics":"hola"}'
    (cache / f"{key}.json").write_text(content, encoding="utf-8")
    env = {
        "HOME": str(home),
        "XDG_CACHE_HOME": str(xdg_cache),
        "PATH": os.environ.get("PATH", "/usr/bin:/bin"),
    }
    result = subprocess.run(  # noqa: S603
        [str(lyrics_binary), "Artista", "Título", "Álbum", "180"],
        capture_output=True,
        text=True,
        env=env,
        timeout=10,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == content
    assert not (home / ".cache" / "caparazon" / "lyrics").exists()

    source = (
        REPOSITORY_ROOT / "backend" / "cmd" / "caparazon-lyrics" / "main.go"
    ).read_text(encoding="utf-8")
    assert "os.CreateTemp" in source
    assert "os.Rename" in source


def _write_fake_curl(bin_dir: Path, forecast: str) -> None:
    bin_dir.mkdir(parents=True)
    curl = bin_dir / "curl"
    curl.write_text(
        f"""#!/bin/sh
case "$*" in
  *ipinfo.io*) printf '%s' '{{"loc":"19.43,-99.13","city":"CDMX"}}' ;;
  *open-meteo.com*) printf '%s' '{forecast}' ;;
  *) exit 1 ;;
esac
""",
        encoding="utf-8",
    )
    curl.chmod(0o755)


def test_weather_script_respects_xdg_paths_and_writes_atomically(
    tmp_path: Path,
) -> None:
    bash = shutil.which("bash")
    if bash is None:
        pytest.skip("bash no disponible")
    forecast = (
        '{"current":{"temperature_2m":21.5,"weather_code":0},'
        '"daily":{"time":["2026-12-24"],"weather_code":[0],'
        '"temperature_2m_max":[24],"temperature_2m_min":[12]}}'
    )
    home = tmp_path / "home"
    home.mkdir()
    xdg_config = tmp_path / "xdg-config"
    xdg_cache = tmp_path / "xdg-cache"
    config = xdg_config / "caparazon" / "weather.json"
    config.parent.mkdir(parents=True)
    config.write_text(
        '{"latitude": 19.43, "longitude": -99.13, "city": "CDMX"}',
        encoding="utf-8",
    )
    fake_bin = tmp_path / "bin"
    _write_fake_curl(fake_bin, forecast)
    env = {
        "HOME": str(home),
        "XDG_CONFIG_HOME": str(xdg_config),
        "XDG_CACHE_HOME": str(xdg_cache),
        "PATH": f"{fake_bin}:/usr/bin:/bin",
    }
    result = subprocess.run(  # noqa: S603
        [bash, str(WEATHER_SCRIPT)],
        capture_output=True,
        text=True,
        env=env,
        timeout=20,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    assert result.stdout == forecast
    cache = xdg_cache / "caparazon" / "weather.json"
    assert cache.read_text(encoding="utf-8") == forecast
    assert not (home / ".cache" / "caparazon" / "weather.json").exists()
    assert not list(cache.parent.glob(".*tmp*"))
    assert not list(cache.parent.glob("*.tmp*"))

    # Sin coordenadas, la geolocalización guarda el config en XDG_CONFIG_HOME.
    config.unlink()
    cache.unlink()
    result = subprocess.run(  # noqa: S603
        [bash, str(WEATHER_SCRIPT)],
        capture_output=True,
        text=True,
        env=env,
        timeout=20,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    saved = json.loads(config.read_text(encoding="utf-8"))
    assert saved["latitude"] == 19.43
    assert saved["longitude"] == -99.13
    assert not (home / ".config" / "caparazon" / "weather.json").exists()
    assert not list(config.parent.glob(".*tmp*"))


def test_icon_resolver_does_not_use_candidate_icon_path() -> None:
    resolver = (
        REPOSITORY_ROOT / "modules" / "icons" / "IconResolver.qml"
    ).read_text(encoding="utf-8")
    assert "Quickshell.iconPath(path, true)" not in resolver
    candidate_fn = resolver[
        resolver.index("function appThemeIconPath(name)"):resolver.index(
            "function appIndexedByName(name)"
        )
    ]
    assert "Quickshell.iconPath" not in candidate_fn


def test_kde_theme_svg_writer_is_atomic() -> None:
    source = (
        REPOSITORY_ROOT / "backend" / "cmd" / "caparazon-kde-theme" / "theme.go"
    ).read_text(encoding="utf-8")
    function = source[
        source.index("func writeSvgText("):source.index(
            "func recolorSvgTree("
        )
    ]
    assert "os.CreateTemp" in function
    assert "os.Rename" in function
    assert "os.WriteFile" not in function
    assert "O_TRUNC" not in function
