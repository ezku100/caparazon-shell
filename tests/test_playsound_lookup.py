"""El sonido de eventos encuentra temas XDG con subcarpetas por categoría."""

from __future__ import annotations

import os
import subprocess
import stat
import time
from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SCRIPT = REPOSITORY_ROOT / "scripts" / "playsound.sh"


def _write_executable(path: Path, content: str) -> None:
    path.write_text(content, encoding="utf-8")
    path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def test_playsound_finds_an_event_inside_a_category_folder(tmp_path: Path) -> None:
    home = tmp_path / "home"
    config = home / ".config"
    data = home / ".local" / "share"
    sound = (
        data
        / "sounds"
        / "COSMIC"
        / "stereo"
        / "notification"
        / "message-new-instant.oga"
    )
    sound.parent.mkdir(parents=True)
    sound.write_bytes(b"OggS")
    config.mkdir(parents=True)
    (config / "kdeglobals").write_text(
        "[Sounds]\nTheme=COSMIC\n",
        encoding="utf-8",
    )

    log = tmp_path / "mpv.log"
    fakebin = tmp_path / "bin"
    fakebin.mkdir()
    _write_executable(
        fakebin / "mpv",
        f'#!/bin/sh\nprintf "%s\\n" "$*" >> "{log}"\n',
    )

    env = {
        "HOME": str(home),
        "XDG_CONFIG_HOME": str(config),
        "XDG_DATA_HOME": str(data),
        "XDG_DATA_DIRS": "/usr/local/share:/usr/share",
        "PATH": f"{fakebin}:/usr/bin:/bin",
    }
    result = subprocess.run(
        ["bash", str(SCRIPT), "message-new-instant", "60"],
        capture_output=True,
        text=True,
        env=env,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr

    deadline = time.monotonic() + 3.0
    while not log.is_file() and time.monotonic() < deadline:
        time.sleep(0.05)
    assert log.is_file(), "playsound.sh no invocó mpv"
    assert str(sound) in log.read_text(encoding="utf-8")
