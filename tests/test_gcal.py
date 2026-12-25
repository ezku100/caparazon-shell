"""Contrato de caparazon-gcal: ICS, recurrencias, configuración y CLI."""

from __future__ import annotations

import contextlib
import http.server
import json
import os
import subprocess
import threading
import time
from pathlib import Path
from typing import TYPE_CHECKING

import pytest

from tests.support.backend_helpers import build_backend

if TYPE_CHECKING:
    from collections.abc import Generator

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
FIXTURE = REPOSITORY_ROOT / "tests" / "support" / "calendario-ejemplo.ics"
GCAL_SOURCE = REPOSITORY_ROOT / "backend" / "cmd" / "caparazon-gcal"


@pytest.fixture(scope="module")
def gcal(tmp_path_factory: pytest.TempPathFactory) -> Path:
    return build_backend("caparazon-gcal", tmp_path_factory.mktemp("gcal-bin"))


@contextlib.contextmanager
def _local_ics_server(
    body: str, content_type: str = "text/calendar"
) -> Generator[str]:
    """Levanta un servidor local que sirve un cuerpo fijo."""

    class Handler(http.server.BaseHTTPRequestHandler):
        def do_GET(self) -> None:
            payload = body.encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", content_type)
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


def _run_cli(
    gcal: Path, *arguments: str, home: Path
) -> subprocess.CompletedProcess[str]:
    """Ejecuta el binario y devuelve el resultado con HOME aislado."""
    env = dict(os.environ)
    env["HOME"] = str(home)
    return subprocess.run(  # noqa: S603
        [str(gcal), *arguments],
        capture_output=True,
        text=True,
        check=False,
        env=env,
        timeout=20,
    )


def fixture_text() -> str:
    """Devuelve el ICS de ejemplo."""
    return FIXTURE.read_text(encoding="utf-8")


def _write_config(
    path: Path,
    calendars: list[dict[str, object]],
) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(
        json.dumps({"calendars": calendars}), encoding="utf-8"
    )


def _calendar(
    identifier: str = "trabajo",
    name: str = "Trabajo",
    color: str = "#4285F4",
    enabled: bool = True,
    url: str = "https://example.invalid/SECRETO/basic.ics",
) -> dict[str, object]:
    return {
        "id": identifier,
        "name": name,
        "color": color,
        "enabled": enabled,
        "ical_url": url,
    }


def _events_from_fixture(
    gcal: Path,
    tmp_path: Path,
    date_from: str,
    date_to: str,
    text: str | None = None,
) -> dict[str, object]:
    config = tmp_path / "calendar.json"
    cache = tmp_path / "cache"
    cache.mkdir(parents=True, exist_ok=True)
    _write_config(config, [_calendar()])
    (cache / "trabajo.ics").write_text(
        fixture_text() if text is None else text, encoding="utf-8"
    )
    result = _run_cli(
        gcal,
        "--config",
        str(config),
        "--cache-dir",
        str(cache),
        "events",
        "--from",
        date_from,
        "--to",
        date_to,
        home=tmp_path,
    )
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def _names_on_day(payload: dict[str, object], day: str) -> list[str]:
    by_day = payload["by_day"]
    assert isinstance(by_day, dict)
    events = by_day.get(day, [])
    return [str(event["name"]) for event in events]


def _days_with_name(payload: dict[str, object], name: str) -> list[str]:
    by_day = payload["by_day"]
    assert isinstance(by_day, dict)
    return sorted(
        day
        for day, events in by_day.items()
        if any(event["name"] == name for event in events)
    )


def test_parse_ics_reads_the_events(gcal: Path, tmp_path: Path) -> None:
    """El ICS de ejemplo tiene cinco eventos base."""
    payload = _events_from_fixture(
        gcal, tmp_path, "2026-01-01", "2026-12-31"
    )
    by_day = payload["by_day"]
    assert isinstance(by_day, dict)
    names = {
        event["name"]
        for events in by_day.values()
        for event in events
    }
    assert names == {
        "Daily sync",
        "Feriado",
        "Semanal",
        "Segundo martes",
        "Madrugada",
    }


def test_the_all_day_event_keeps_its_date(gcal: Path, tmp_path: Path) -> None:
    """Un evento VALUE=DATE no se convierte de zona."""
    payload = _events_from_fixture(
        gcal, tmp_path, "2026-11-01", "2026-11-30"
    )
    by_day = payload["by_day"]
    assert isinstance(by_day, dict)
    feriado = next(
        event
        for event in by_day["2026-11-04"]
        if event["name"] == "Feriado"
    )
    assert feriado["all_day"] is True
    assert feriado["start"] == "2026-11-04"
    assert feriado["end"] == "2026-11-05"
    assert "Feriado" not in _names_on_day(payload, "2026-11-05")


def test_a_weekly_rule_expands_on_its_weekdays(
    gcal: Path, tmp_path: Path
) -> None:
    """El semanal cae lunes y miércoles dentro del rango pedido."""
    payload = _events_from_fixture(
        gcal, tmp_path, "2026-11-02", "2026-11-08"
    )
    assert _days_with_name(payload, "Semanal") == [
        "2026-11-02",
        "2026-11-04",
    ]


def test_a_monthly_rule_skips_excluded_dates(
    gcal: Path, tmp_path: Path
) -> None:
    """El mensual cae el segundo martes y respeta el EXDATE."""
    payload = _events_from_fixture(
        gcal, tmp_path, "2026-10-01", "2026-12-31"
    )
    assert _days_with_name(payload, "Segundo martes") == [
        "2026-10-13",
        "2026-12-08",
    ]
    november = _events_from_fixture(
        gcal, tmp_path / "nov", "2026-11-01", "2026-11-30"
    )
    assert _days_with_name(november, "Segundo martes") == []


def test_an_event_crossing_midnight_lands_on_both_days(
    gcal: Path, tmp_path: Path
) -> None:
    """El evento de 23:00 a 01:00 aparece en los dos días."""
    payload = _events_from_fixture(
        gcal, tmp_path, "2026-11-01", "2026-11-30"
    )
    assert "Madrugada" in _names_on_day(payload, "2026-11-05")
    assert "Madrugada" in _names_on_day(payload, "2026-11-06")


def test_saving_a_config_sets_owner_only_permissions(
    gcal: Path, tmp_path: Path
) -> None:
    """La configuración es una credencial: sólo el dueño la lee."""
    config = tmp_path / "privado" / "calendar.json"
    with _local_ics_server(fixture_text()) as url:
        result = _run_cli(
            gcal,
            "--config",
            str(config),
            "set-url",
            url,
            "--name",
            "Trabajo",
            "--color",
            "#4285F4",
            home=tmp_path,
        )
    assert result.returncode == 0, result.stderr
    assert config.stat().st_mode & 0o777 == 0o600
    assert config.parent.stat().st_mode & 0o777 == 0o700


def test_a_missing_or_corrupt_config_is_empty(
    gcal: Path, tmp_path: Path
) -> None:
    """Sin archivo o con JSON roto, la shell ve cero calendarios."""
    missing = tmp_path / "nope.json"
    result = _run_cli(
        gcal, "--config", str(missing), "calendars", home=tmp_path
    )
    assert result.returncode == 0
    assert json.loads(result.stdout)["calendars"] == []

    broken = tmp_path / "broken.json"
    broken.write_text("{no es json", encoding="utf-8")
    result = _run_cli(
        gcal, "--config", str(broken), "calendars", home=tmp_path
    )
    assert result.returncode == 0
    assert json.loads(result.stdout)["calendars"] == []
    assert broken.exists()


def test_the_url_never_leaves_the_script(gcal: Path, tmp_path: Path) -> None:
    """calendar_to_json no incluye la URL, sólo una pista de su final."""
    config = tmp_path / "calendar.json"
    _write_config(
        config,
        [
            _calendar(
                identifier="casa",
                name="Casa",
                color="#34A853",
                url="https://calendar.google.com/ical/SECRETO1234/basic.ics",
            )
        ],
    )
    result = _run_cli(
        gcal, "--config", str(config), "calendars", home=tmp_path
    )
    assert result.returncode == 0
    payload = json.loads(result.stdout)
    calendar = payload["calendars"][0]
    assert "ical_url" not in calendar
    assert calendar["ical_tail"] == "1234"
    assert "SECRETO1234" not in result.stdout


def test_the_tail_hint_tells_google_calendars_apart(
    gcal: Path, tmp_path: Path
) -> None:
    """La pista final distingue calendarios y no se queda en 'public'."""
    base = (
        "https://calendar.google.com/calendar/ical/"
        "abc123%40group.calendar.google.com"
    )
    urls = [
        base + "/private-9f8e7d6c5b4a/basic.ics",
        base + "/public/basic.ics",
        "http://127.0.0.1:8777/calendario-ejemplo.ics",
    ]
    config = tmp_path / "calendar.json"
    _write_config(
        config,
        [
            _calendar(identifier=f"cal-{index}", name="Prueba", url=url)
            for index, url in enumerate(urls)
        ],
    )
    result = _run_cli(
        gcal, "--config", str(config), "calendars", home=tmp_path
    )
    assert result.returncode == 0
    payload = json.loads(result.stdout)
    pistas = {item["ical_tail"] for item in payload["calendars"]}
    assert pistas == {"5b4a", "c123", "mplo"}
    assert "blic" not in pistas


def test_a_saved_config_round_trips(gcal: Path, tmp_path: Path) -> None:
    """Lo que se guarda se vuelve a leer igual."""
    config = tmp_path / "calendar.json"
    with _local_ics_server(fixture_text()) as url:
        result = _run_cli(
            gcal,
            "--config",
            str(config),
            "set-url",
            url,
            "--name",
            "Casa",
            "--color",
            "#34A853",
            home=tmp_path,
        )
    assert result.returncode == 0
    stored = json.loads(config.read_text(encoding="utf-8"))
    assert stored["calendars"] == [
        {
            "id": "casa",
            "name": "Casa",
            "color": "#34A853",
            "enabled": True,
            "ical_url": url,
        }
    ]
    listed = _run_cli(
        gcal, "--config", str(config), "calendars", home=tmp_path
    )
    calendar = json.loads(listed.stdout)["calendars"][0]
    assert calendar["id"] == "casa"
    assert calendar["name"] == "Casa"
    assert calendar["color"] == "#34A853"
    assert calendar["enabled"] is True
    assert "ical_url" not in calendar


def test_identifiers_are_readable_and_unique(
    gcal: Path, tmp_path: Path
) -> None:
    """El identificador sale del nombre y no se repite."""
    config = tmp_path / "calendar.json"
    with _local_ics_server(fixture_text()) as url:
        first = _run_cli(
            gcal,
            "--config",
            str(config),
            "set-url",
            url,
            "--name",
            "Año Nuevo",
            home=tmp_path,
        )
        second = _run_cli(
            gcal,
            "--config",
            str(config),
            "set-url",
            url,
            "--name",
            "Año Nuevo",
            home=tmp_path,
        )
    assert first.returncode == 0 and second.returncode == 0
    assert json.loads(first.stdout)["id"] == "ano-nuevo"
    assert json.loads(second.stdout)["id"] == "ano-nuevo-2"


def test_fetch_ics_reads_a_local_server(gcal: Path, tmp_path: Path) -> None:
    """La descarga lee el cuerpo del servidor y lo cachea."""
    config = tmp_path / "calendar.json"
    cache = tmp_path / "cache"
    with _local_ics_server(fixture_text()) as url:
        _write_config(config, [_calendar(url=url)])
        result = _run_cli(
            gcal,
            "--config",
            str(config),
            "--cache-dir",
            str(cache),
            "events",
            "--from",
            "2026-11-01",
            "--to",
            "2026-11-30",
            home=tmp_path,
        )
    assert result.returncode == 0
    payload = json.loads(result.stdout)
    assert payload["ok"] is True
    assert "Daily sync" in _names_on_day(payload, "2026-11-03")
    assert (cache / "trabajo.ics").is_file()


def test_validate_url_rejects_a_page_that_is_not_a_calendar(
    gcal: Path, tmp_path: Path
) -> None:
    """Una página que no es iCal no se puede vincular."""
    config = tmp_path / "calendar.json"
    with _local_ics_server(
        "<html>no es un calendario</html>", "text/html"
    ) as url:
        result = _run_cli(
            gcal, "--config", str(config), "set-url", url, home=tmp_path
        )
    assert result.returncode == 1
    payload = json.loads(result.stdout)
    assert payload["ok"] is False
    assert payload["error"] == "la dirección no responde con un calendario iCal"
    assert not config.exists()


def test_the_cache_is_reused_and_expires(
    gcal: Path, tmp_path: Path
) -> None:
    """Con caché fresca no se descarga; pasada la TTL se intenta recargar."""
    config = tmp_path / "calendar.json"
    cache = tmp_path / "cache"
    cache.mkdir()
    _write_config(
        config,
        [_calendar(url="http://127.0.0.1:1/SECRETO/basic.ics")],
    )
    cache_file = cache / "trabajo.ics"
    cache_file.write_text(fixture_text(), encoding="utf-8")

    fresh = _run_cli(
        gcal,
        "--config",
        str(config),
        "--cache-dir",
        str(cache),
        "events",
        "--from",
        "2026-11-01",
        "--to",
        "2026-11-30",
        home=tmp_path,
    )
    payload = json.loads(fresh.stdout)
    assert payload["ok"] is True
    assert payload["stale"] is False
    assert "Daily sync" in _names_on_day(payload, "2026-11-03")

    old = time.time() - 1000
    os.utime(cache_file, (old, old))
    expired = _run_cli(
        gcal,
        "--config",
        str(config),
        "--cache-dir",
        str(cache),
        "events",
        "--from",
        "2026-11-01",
        "--to",
        "2026-11-30",
        home=tmp_path,
    )
    expired_payload = json.loads(expired.stdout)
    assert expired_payload["ok"] is False
    assert expired_payload["stale"] is True
    assert expired_payload["errors"][0]["message"] == (
        "no se pudo descargar el calendario"
    )


def test_a_failing_feed_falls_back_to_stale_cache(
    gcal: Path, tmp_path: Path
) -> None:
    """Si el feed falla, se sirve la caché y se marca stale."""
    config = tmp_path / "calendar.json"
    cache = tmp_path / "cache"
    cache.mkdir()
    _write_config(
        config,
        [_calendar(url="http://127.0.0.1:1/SECRETO/basic.ics")],
    )
    cache_file = cache / "trabajo.ics"
    cache_file.write_text(fixture_text(), encoding="utf-8")
    old = time.time() - 1000
    os.utime(cache_file, (old, old))

    result = _run_cli(
        gcal,
        "--config",
        str(config),
        "--cache-dir",
        str(cache),
        "events",
        "--from",
        "2026-11-01",
        "--to",
        "2026-11-30",
        home=tmp_path,
    )
    payload = json.loads(result.stdout)
    assert payload["stale"] is True
    assert payload["ok"] is False
    assert "2026-11-03" in payload["by_day"]
    assert "SECRETO" not in result.stdout


def test_the_cli_events_command_prints_json(
    gcal: Path, tmp_path: Path
) -> None:
    """`events` imprime el JSON normalizado y no filtra la URL."""
    config = tmp_path / "calendar.json"
    cache = tmp_path / "cache"
    cache.mkdir()
    _write_config(config, [_calendar()])
    (cache / "trabajo.ics").write_text(fixture_text(), encoding="utf-8")

    result = _run_cli(
        gcal,
        "--config",
        str(config),
        "--cache-dir",
        str(cache),
        "events",
        "--from",
        "2026-11-01",
        "--to",
        "2026-11-30",
        home=tmp_path,
    )
    assert result.returncode == 0
    payload = json.loads(result.stdout)
    assert payload["ok"] is True
    assert "SECRETO" not in result.stdout


def test_the_cli_links_a_calendar_from_a_local_server(
    gcal: Path, tmp_path: Path
) -> None:
    """`set-url` valida la dirección y guarda el calendario."""
    config = tmp_path / "calendar.json"
    with _local_ics_server(fixture_text()) as url:
        result = _run_cli(
            gcal,
            "--config",
            str(config),
            "set-url",
            url,
            "--name",
            "Trabajo",
            "--color",
            "#4285F4",
            home=tmp_path,
        )
    assert result.returncode == 0
    stored = json.loads(config.read_text(encoding="utf-8"))
    assert len(stored["calendars"]) == 1
    assert stored["calendars"][0]["name"] == "Trabajo"
    assert stored["calendars"][0]["color"] == "#4285F4"
    assert stored["calendars"][0]["ical_url"] == url


def test_the_cli_manages_linked_calendars(
    gcal: Path, tmp_path: Path
) -> None:
    """Renombrar, recolorear, desactivar y quitar funcionan."""
    config = tmp_path / "calendar.json"
    _write_config(config, [_calendar()])
    assert _run_cli(
        gcal,
        "--config",
        str(config),
        "set-name",
        "trabajo",
        "Oficina",
        home=tmp_path,
    ).returncode == 0
    assert _run_cli(
        gcal,
        "--config",
        str(config),
        "set-color",
        "trabajo",
        "#34A853",
        home=tmp_path,
    ).returncode == 0
    assert _run_cli(
        gcal,
        "--config",
        str(config),
        "set-enabled",
        "trabajo",
        "false",
        home=tmp_path,
    ).returncode == 0
    stored = json.loads(config.read_text(encoding="utf-8"))["calendars"]
    assert stored[0]["name"] == "Oficina"
    assert stored[0]["color"] == "#34A853"
    assert stored[0]["enabled"] is False
    assert _run_cli(
        gcal,
        "--config",
        str(config),
        "remove",
        "trabajo",
        home=tmp_path,
    ).returncode == 0
    assert json.loads(config.read_text(encoding="utf-8"))["calendars"] == []


def test_the_cli_reports_a_bad_url_without_repeating_it(
    gcal: Path, tmp_path: Path
) -> None:
    """El error no incluye la dirección pegada."""
    config = tmp_path / "calendar.json"
    result = _run_cli(
        gcal,
        "--config",
        str(config),
        "set-url",
        "http://127.0.0.1:1/SECRETO",
        home=tmp_path,
    )
    assert result.returncode == 1
    assert "127.0.0.1" not in result.stdout
    assert "SECRETO" not in result.stdout


def test_the_backend_is_go() -> None:
    """El antiguo módulo Python se sustituyó por un comando Go."""
    assert (GCAL_SOURCE / "main.go").is_file()
    assert (
        REPOSITORY_ROOT / "modules" / "secondmenu" / "gcal.py"
    ).exists() is False
