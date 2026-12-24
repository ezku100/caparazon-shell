"""Plugin de fondos de Caparazón para Plasma 6 y sincronizador shell→KDE.

Las pruebas no arrancan Plasma ni hablan con el bus real: los ``qdbus6``,
``gdbus`` y ``dbus-send`` falsos viven en un ``tmp_path`` y registran sus
argumentos. Todo el XDG es temporal; nunca se escribe en el host.
"""

from __future__ import annotations

import hashlib
import json
import os
import shutil
import stat
import subprocess
import sys
import xml.etree.ElementTree as ET
from pathlib import Path
from typing import Any

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT / "tests" / "support"))
import wallpaper_go  # noqa: E402

PLUGIN = (
    REPOSITORY_ROOT
    / "integration"
    / "kde"
    / "plasma"
    / "wallpapers"
    / "org.caparazon.shell.wallpaper"
)
MAIN_QML = PLUGIN / "contents" / "ui" / "main.qml"
MEDIA_QML = PLUGIN / "contents" / "ui" / "MediaLayer.qml"
CORE_JS = PLUGIN / "contents" / "ui" / "WallpaperCore.js"
CONFIG_XML = PLUGIN / "contents" / "config" / "main.xml"
METADATA = PLUGIN / "metadata.json"
KCFG_NS = "{http://www.kde.org/standards/kcfg/1.0}"


def contents(path: Path) -> str:
    return path.read_text(encoding="utf-8")


def _node() -> str:
    node = shutil.which("node")
    if node is None:
        pytest.skip("node no disponible")
    return node


# ── Plugin KDE ───────────────────────────────────────────────────────────


def test_plugin_metadata_and_config_entries() -> None:
    metadata = json.loads(contents(METADATA))
    assert metadata["KPackageStructure"] == "Plasma/Wallpaper"
    plugin = metadata["KPlugin"]
    assert plugin["Id"] == "org.caparazon.shell.wallpaper"
    assert plugin["Name"] == "Caparazón Shell"
    assert plugin["License"] == "GPL-3.0-or-later"
    assert plugin["EnabledByDefault"] is True
    assert metadata["X-KDE-ParentApp"] == "org.kde.plasmashell"

    root = ET.fromstring(contents(CONFIG_XML))  # noqa: S314
    assert root.tag == f"{KCFG_NS}kcfg"
    entries = {
        entry.attrib["name"]: entry
        for entry in root.findall(f".//{KCFG_NS}entry")
    }
    assert set(entries) == {
        "Path", "Transition", "DurationMs", "KenBurns", "FillMode",
    }
    assert entries["Path"].attrib["type"] == "String"
    assert entries["Transition"].attrib["type"] == "String"
    assert entries["DurationMs"].attrib["type"] == "int"
    assert entries["KenBurns"].attrib["type"] == "bool"
    assert entries["FillMode"].attrib["type"] == "int"
    defaults = {
        name: (entry.find(f"{KCFG_NS}default").text or "")
        for name, entry in entries.items()
    }
    assert defaults == {
        "Path": "",
        "Transition": "fade",
        "DurationMs": "300",
        "KenBurns": "false",
        "FillMode": "2",
    }
    # El modo transparente antiguo ya no existe en el esquema del plugin.
    assert "Transparent" not in entries


def test_plugin_uses_static_fallback_without_transparent_mode() -> None:
    main = contents(MAIN_QML)
    assert "import QtQuick" in main
    assert "import org.kde.plasma.plasmoid" in main
    assert "import org.kde.kirigami as Kirigami" in main
    assert "WallpaperItem {" in main
    assert "QtQuick.Controls" not in main
    assert 'import "WallpaperCore.js" as Core' in main
    assert "root.configuration.Path" in main
    assert "root.configuration.FillMode" in main
    # La config vieja con Transparent=true se ignora por completo: no existe
    # modo transparente y nunca se llama a abortAll por esa clave.
    assert "root.configuration.Transparent" not in main
    assert "transparentMode" not in main
    assert "onTransparentModeChanged" not in main
    assert "abortAll" not in main
    # Fondo de superficie no transparente + imagen fija siempre presente.
    assert 'color: Kirigami.Theme.backgroundColor' in main
    assert 'color: "transparent"' not in main
    assert "MediaLayer {" in main
    assert "sourcePath: root.activePath" in main
    assert "onConfigurationChanged: Qt.callLater(root.syncSource)" in main
    assert "onTargetPathChanged: Qt.callLater(root.syncSource)" in main
    assert "Component.onCompleted: root.syncSource()" in main
    assert "fillMode" in main


def test_plugin_media_layer_is_a_static_image_without_decoders() -> None:
    media = contents(MEDIA_QML)
    assert "import QtQuick" in media
    assert 'import "WallpaperCore.js" as Core' in media
    assert "QtQuick.Controls" not in media
    assert "Image {" in media
    # El plugin sólo es respaldo estático: no reproduce GIF/vídeo ni anima
    # transiciones (eso queda sólo en WallpaperLayer de Quickshell).
    assert "import QtMultimedia" not in media
    assert "MediaPlayer {" not in media
    assert "VideoOutput {" not in media
    assert "AnimatedImage {" not in media
    assert "ParallelAnimation" not in media
    assert "Image.PreserveAspectCrop" in media
    assert "asynchronous: true" in media
    assert "cache: false" in media
    assert "Core.fileUrl(layer.sourcePath)" in media
    assert "Image.Error" in media
    assert "sourcePath: root.activePath" in contents(MAIN_QML)


def test_plugin_core_logic_with_node() -> None:
    node = _node()
    script = r"""
"use strict";
const C = require(process.argv[1]);
const spec = C.transitionSpec("zoom", 0.97, 1.0);
const plan = C.transitionPlan("slide", 900, 0.97, 1.0);
const out = {
    kinds: {
        image: C.kindFor("/tmp/foto.JPG"),
        png: C.kindFor("fondo.png"),
        gif: C.kindFor("/tmp/anim.GIF"),
        video: C.kindFor("clip.webm"),
        unknown: C.kindFor("sin_extension")
    },
    url: C.fileUrl("/home/deck/Mis Fondos/fondo #1.png"),
    sameUrl: C.fileUrl("file:///tmp/a.png"),
    clamp: {
        low: C.clampDuration(100, 700),
        high: C.clampDuration(3000, 700),
        invalid: C.clampDuration("nope", 700),
        phase700: C.transitionPhaseDuration(700, 700),
        phaseMax: C.transitionPhaseDuration(1500, 700)
    },
    transition: {
        normalize: C.normalizeTransition("Zoom"),
        invalid: C.normalizeTransition("nope"),
        settle: C.SETTLE_MS,
        safety: C.READY_TIMEOUT_MS,
        spec: spec,
        plan: plan
    }
};
process.stdout.write(JSON.stringify(out));
"""
    result = subprocess.run(  # noqa: S603
        [node, "-e", script, str(CORE_JS)],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr
    data = json.loads(result.stdout)
    assert data["kinds"] == {
        "image": "image",
        "png": "image",
        "gif": "animated",
        "video": "video",
        "unknown": "image",
    }
    assert data["url"] == (
        "file:///home/deck/Mis%20Fondos/fondo%20%231.png"
    )
    assert data["sameUrl"] == "file:///tmp/a.png"
    assert data["clamp"] == {
        "low": 200,
        "high": 1500,
        "invalid": 700,
        "phase700": 933,
        "phaseMax": 2000,
    }
    transition = data["transition"]
    assert transition["normalize"] == "zoom"
    assert transition["invalid"] == "fade"
    assert transition["settle"] == 120
    assert transition["safety"] == 3000
    spec = transition["spec"]
    assert spec["incoming"]["scaleFrom"] == 0.97
    assert spec["incoming"]["scaleTo"] == 1.0
    assert spec["outgoing"]["scaleTo"] == pytest.approx(1.04)
    assert spec["curves"]["outgoing"]["opacity"] == "OutQuart"
    assert spec["curves"]["incoming"]["opacity"] == "OutQuart"
    assert spec["curves"]["incoming"]["scale"] == "OutBack"
    plan = transition["plan"]
    assert plan["mode"] == "slide"
    assert plan["durationMs"] == 900
    assert plan["phaseDurationMs"] == 1200
    assert plan["settleMs"] == 120
    assert plan["safetyTimeoutMs"] == 3000
    assert plan["incoming"]["offsetFrom"] > 0


# ── Sincronizador shell → KDE ────────────────────────────────────────────


def _write_fake_tool(
    bin_dir: Path,
    name: str,
    log_path: Path,
    *,
    fail: bool = False,
) -> Path:
    script = bin_dir / name
    script.write_text(
        f"""#!{sys.executable}
import json, os, sys
log = os.environ.get("FAKE_DBUS_LOG", {str(log_path)!r})
if log:
    with open(log, "a", encoding="utf-8") as handle:
        handle.write(json.dumps({{
            "tool": {name!r},
            "args": sys.argv[1:],
        }}) + "\\n")
if os.environ.get("FAKE_DBUS_FAIL_" + {name!r}.upper().replace("-", "_")) == "1":
    raise SystemExit(1)
if {fail!r}:
    raise SystemExit(2)
raise SystemExit(0)
""",
        encoding="utf-8",
    )
    script.chmod(0o755)
    return script


def _make_env(
    tmp_path: Path,
    *,
    plasma: bool = True,
    plugin: bool = True,
    qdbus: bool = True,
    plugin_id: str = "org.caparazon.shell.wallpaper",
) -> tuple[dict[str, str], dict[str, Path]]:
    home = tmp_path / "home"
    config = tmp_path / "config"
    cache = tmp_path / "cache"
    data = tmp_path / "data"
    dirs = tmp_path / "sys-share"
    bin_dir = tmp_path / "bin"
    logs = tmp_path / "logs"
    for folder in (home, config, cache, data, dirs, bin_dir, logs):
        folder.mkdir(parents=True, exist_ok=True)
    if plugin:
        target = data / "plasma" / "wallpapers" / plugin_id
        shutil.copytree(PLUGIN, target)
    log = logs / "dbus.jsonl"
    ffmpeg_log = logs / "ffmpeg.jsonl"
    if qdbus:
        _write_fake_tool(bin_dir, "qdbus6", log)
    ffmpeg = bin_dir / "ffmpeg"
    ffmpeg.write_text(
        f"""#!{sys.executable}
import json, os, sys
args = sys.argv[1:]
log = os.environ.get("FAKE_FFMPEG_LOG", {str(ffmpeg_log)!r})
if log:
    with open(log, "a", encoding="utf-8") as handle:
        handle.write(json.dumps(args) + "\\n")
if os.environ.get("FAKE_FFMPEG_FAIL") == "1":
    raise SystemExit(1)
with open(args[-1], "wb") as handle:
    handle.write(b"\\x89PNG\\r\\n\\x1a\\nfotograma-fijo")
raise SystemExit(0)
""",
        encoding="utf-8",
    )
    ffmpeg.chmod(0o755)
    env = {
        "HOME": str(home),
        "XDG_CONFIG_HOME": str(config),
        "XDG_CACHE_HOME": str(cache),
        "XDG_DATA_HOME": str(data),
        "XDG_DATA_DIRS": str(dirs),
        "XDG_CURRENT_DESKTOP": "KDE" if plasma else "niri",
        "PATH": str(bin_dir),
        "LANG": "C.UTF-8",
        "LC_ALL": "C.UTF-8",
        "PYTHONIOENCODING": "utf-8",
        "FAKE_DBUS_LOG": str(log),
        "FAKE_FFMPEG_LOG": str(ffmpeg_log),
    }
    return env, {
        "home": home,
        "config": config,
        "cache": cache,
        "data": data,
        "dirs": dirs,
        "bin": bin_dir,
        "log": log,
    }


def _run(
    env: dict[str, str],
    *args: str,
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(  # noqa: S603
        [str(wallpaper_go.binary("caparazon-kde-wallpaper")), *args],
        env=env,
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )


def _calls(log: Path) -> list[dict[str, Any]]:
    if not log.exists():
        return []
    return [
        json.loads(line)
        for line in log.read_text(encoding="utf-8").splitlines()
        if line.strip()
    ]


def _lock_config(paths: dict[str, Path]) -> Path:
    return paths["config"] / "kscreenlockerrc"


def test_sync_detection_and_plan_through_cli(tmp_path: Path) -> None:
    base = tmp_path / "base"
    env, paths = _make_env(base)
    image = base / "fondo.png"
    image.write_bytes(b"png")

    def detect(overrides: dict[str, str | None]) -> str:
        current = dict(env)
        for key, value in overrides.items():
            if value is None:
                current.pop(key, None)
            else:
                current[key] = value
        result = _run(current, "--path", str(image), "--dry-run")
        assert result.returncode == 0, result.stderr
        return result.stdout

    assert "kde-wallpaper-sync:" in detect({})
    assert detect({"XDG_CURRENT_DESKTOP": "", "XDG_SESSION_DESKTOP": "plasma"})
    assert detect({
        "XDG_CURRENT_DESKTOP": "",
        "XDG_SESSION_DESKTOP": "",
        "KDE_FULL_SESSION": "true",
    })
    assert detect({"XDG_CURRENT_DESKTOP": "KDE:plasma"})
    assert detect({"XDG_CURRENT_DESKTOP": "niri"}) == ""
    assert detect({
        "XDG_CURRENT_DESKTOP": "niri",
        "KDE_FULL_SESSION": "true",
    }) == ""
    assert detect({
        "XDG_CURRENT_DESKTOP": None,
        "XDG_SESSION_DESKTOP": None,
        "KDE_FULL_SESSION": None,
    }) == ""
    assert detect({"CAPARAZON_NO_KDE_WALLPAPER": "1"}) == ""
    assert "kde-wallpaper-sync:" in detect({"CAPARAZON_NO_KDE_WALLPAPER": "0"})

    for raw, expected in (("100", "200"), ("9000", "1500"), ("nope", "300")):
        result = _run(
            env, "--path", str(image),
            "--duration-ms", raw, "--dry-run",
        )
        assert result.returncode == 0, result.stderr
        assert f"{expected} ms)" in result.stdout

    zoom = _run(
        env, "--path", str(image), "--transition", "Zoom", "--dry-run"
    )
    assert "(image, zoom, 300 ms)" in zoom.stdout
    rare = _run(
        env, "--path", str(image), "--transition", "raro", "--dry-run"
    )
    assert "(image, fade, 300 ms)" in rare.stdout

    plan_base = tmp_path / "plan"
    plan_env, _plan_paths = _make_env(plan_base)
    plan_image = plan_base / "fondo uno.png"
    plan_image.write_bytes(b"png")
    plan_result = _run(
        plan_env,
        "--path", str(plan_image),
        "--transition", "zoom",
        "--duration-ms", "900",
        "--ken-burns=1",
        "--print-script",
    )
    assert plan_result.returncode == 0, plan_result.stderr
    script = plan_result.stdout
    assert 'var caparazonPlugin = "org.caparazon.shell.wallpaper";' in script
    assert f'"Path": {json.dumps(str(plan_image))}' in script
    assert '"Transition": "zoom"' in script
    assert '"DurationMs": 900' in script
    assert '"KenBurns": true' in script
    assert '"FillMode": 2' in script
    assert '"Transparent": false' in script
    assert '\\"Path\\"' not in script
    for marker in (
        "desktops()", "activities()", "desktopsForActivity",
        "wallpaperPlugin", "currentConfigGroup", "writeConfig",
    ):
        assert marker in script

    no_plugin_base = tmp_path / "no-plugin"
    no_plugin_env, _ = _make_env(no_plugin_base, plugin=False)
    plain = no_plugin_base / "plano.png"
    plain.write_bytes(b"png")
    image_plan = _run(no_plugin_env, "--path", str(plain), "--print-script")
    assert image_plan.returncode == 0, image_plan.stderr
    image_script = image_plan.stdout
    assert 'var caparazonPlugin = "org.kde.image";' in image_script
    assert f'"Image": {json.dumps(str(plain))}' in image_script
    assert '"FillMode": 2' in image_script
    assert '"PreviewImage": "null"' in image_script
    assert '"ForceImageAnimation": false' in image_script
    assert '"Path"' not in image_script


def test_generated_plasma_script_is_valid_js(tmp_path: Path) -> None:
    node = _node()
    env, _paths = _make_env(tmp_path)
    weird = tmp_path / 'fondo "raro" \\ nombre.png'
    weird.write_bytes(b"png")
    printed = _run(
        env, "--path", str(weird),
        "--transition", "slide",
        "--duration-ms", "700",
        "--print-script",
    )
    assert printed.returncode == 0, printed.stderr
    path = tmp_path / "script.js"
    path.write_text(printed.stdout, encoding="utf-8")
    result = subprocess.run(  # noqa: S603
        [node, "--check", str(path)],
        capture_output=True,
        text=True,
        timeout=30,
        check=False,
    )
    assert result.returncode == 0, result.stderr


def test_sync_applies_plugin_with_real_path_and_options(tmp_path: Path) -> None:
    env, paths = _make_env(tmp_path)
    image = tmp_path / "fondo #1.png"
    image.write_bytes(b"\x89PNG\r\n\x1a\nfalso")
    watched = [paths["home"], paths["config"], paths["cache"]]
    before = {
        str(path): path.read_bytes()
        for root in watched
        for path in root.rglob("*")
        if path.is_file()
    }

    result = _run(
        env,
        "--path", str(image),
        "--transition", "zoom",
        "--duration-ms", "900",
        "--ken-burns=1",
    )
    assert result.returncode == 0, result.stderr
    calls = _calls(paths["log"])
    assert len(calls) == 1
    call = calls[0]
    assert call["tool"] == "qdbus6"
    args = call["args"]
    assert args[0] == "org.kde.plasmashell"
    assert args[1] == "/PlasmaShell"
    assert args[2] == "org.kde.PlasmaShell.evaluateScript"
    script = args[3]
    assert 'var caparazonPlugin = "org.caparazon.shell.wallpaper";' in script
    assert f'"Path": {json.dumps(str(image))}' in script
    assert '"Transition": "zoom"' in script
    assert '"DurationMs": 900' in script
    assert '"KenBurns": true' in script
    assert '"FillMode": 2' in script
    assert "desktops()" in script
    assert "writeConfig" in script

    after = {
        str(path): path.read_bytes()
        for root in watched
        for path in root.rglob("*")
        if path.is_file()
    }
    lock_path = _lock_config(paths)
    assert set(after) - set(before) == {str(lock_path)}
    assert {
        key: value for key, value in after.items() if key != str(lock_path)
    } == before
    lock_text = lock_path.read_text(encoding="utf-8")
    assert "[Greeter]\nWallpaperPlugin=org.kde.image" in lock_text
    assert f"Image={image.as_uri()}" in lock_text
    assert "FillMode=2" in lock_text
    assert "ForceImageAnimation=false" in lock_text

    # Idempotente: repetir produce el mismo script y la misma configuración.
    lock_before = lock_path.read_bytes()
    result_again = _run(
        env,
        "--path", str(image),
        "--transition", "zoom",
        "--duration-ms", "900",
        "--ken-burns=1",
    )
    assert result_again.returncode == 0, result_again.stderr
    calls = _calls(paths["log"])
    assert len(calls) == 2
    assert calls[0]["args"][3] == calls[1]["args"][3]
    assert lock_path.read_bytes() == lock_before


def test_lock_screen_uses_same_wallpaper_and_preserves_config(
    tmp_path: Path,
) -> None:
    env, paths = _make_env(tmp_path)
    image = tmp_path / "fondo #1 con espacios.png"
    image.write_bytes(b"png")
    lock_path = _lock_config(paths)
    lock_path.write_text(
        "[Daemon]\n"
        "Timeout=0\n"
        "OtherDaemon=keep\n"
        "\n"
        "[Greeter]\n"
        "WallpaperPlugin=org.kde.slideshow\n"
        "OtherGreeter=keep\n"
        "\n"
        "[Greeter][Wallpaper][org.kde.image][General]\n"
        "Image=file:///old.gif\n"
        "FillMode=1\n"
        "ForceImageAnimation=true\n"
        "PreviewImage=null\n",
        encoding="utf-8",
    )
    lock_path.chmod(0o600)

    result = _run(env, "--path", str(image))
    assert result.returncode == 0, result.stderr
    text = lock_path.read_text(encoding="utf-8")
    assert "[Daemon]\nTimeout=0\nOtherDaemon=keep" in text
    assert "[Greeter]\nWallpaperPlugin=org.kde.image\nOtherGreeter=keep" in text
    assert f"Image={image.as_uri()}" in text
    assert "Image=file:///old.gif" not in text
    assert "FillMode=2" in text
    assert "ForceImageAnimation=false" in text
    assert "PreviewImage=null" in text
    assert sum(1 for line in text.splitlines() if line.startswith("Image=")) == 1
    assert stat.S_IMODE(lock_path.stat().st_mode) == 0o600

    before = lock_path.read_bytes()
    again = _run(env, "--path", str(image))
    assert again.returncode == 0, again.stderr
    assert lock_path.read_bytes() == before


def test_lock_screen_animated_video_and_side_effect_free_modes(
    tmp_path: Path,
) -> None:
    env, paths = _make_env(tmp_path)
    lock_path = _lock_config(paths)

    gif = tmp_path / "anim.gif"
    gif.write_bytes(b"GIF89a")
    result = _run(env, "--path", str(gif))
    assert result.returncode == 0, result.stderr
    text = lock_path.read_text(encoding="utf-8")
    assert f"Image={gif.as_uri()}" in text
    assert "ForceImageAnimation=true" in text

    video = tmp_path / "clip.mp4"
    video.write_bytes(b"mp4")
    result_video = _run(env, "--path", str(video))
    assert result_video.returncode == 0, result_video.stderr
    text = lock_path.read_text(encoding="utf-8")
    frames = list(
        (paths["cache"] / "caparazon" / "wallpapers" / "frames").glob("*.jpg")
    )
    assert len(frames) == 1
    assert f"Image={frames[0].as_uri()}" in text
    assert "ForceImageAnimation=false" in text

    # Las consultas sin efecto no crean ni modifican la configuración.
    fresh_env, fresh_paths = _make_env(tmp_path / "fresh")
    fresh_lock = _lock_config(fresh_paths)
    printed = _run(fresh_env, "--path", str(gif), "--print-script")
    assert printed.returncode == 0, printed.stderr
    assert not fresh_lock.exists()
    dry = _run(fresh_env, "--path", str(gif), "--dry-run")
    assert dry.returncode == 0, dry.stderr
    assert "bloqueo ->" in dry.stdout
    assert "ForceImageAnimation=true" in dry.stdout
    assert not fresh_lock.exists()


def test_lock_screen_not_written_outside_plasma_or_on_failure(
    tmp_path: Path,
) -> None:
    image = tmp_path / "fondo.png"
    image.write_bytes(b"png")

    niri_env, niri_paths = _make_env(tmp_path / "niri", plasma=False)
    assert _run(niri_env, "--path", str(image)).returncode == 0
    assert not _lock_config(niri_paths).exists()

    disabled_env, disabled_paths = _make_env(tmp_path / "disabled")
    disabled_env["CAPARAZON_NO_KDE_WALLPAPER"] = "1"
    assert _run(disabled_env, "--path", str(image)).returncode == 0
    assert not _lock_config(disabled_paths).exists()

    fail_env, fail_paths = _make_env(tmp_path / "fail", qdbus=False)
    for tool in ("qdbus6", "gdbus", "dbus-send"):
        _write_fake_tool(fail_paths["bin"], tool, fail_paths["log"], fail=True)
    failed = _run(fail_env, "--path", str(image))
    assert failed.returncode == 1
    assert not _lock_config(fail_paths).exists()


def test_sync_reads_wallpaper_json_and_requires_enabled(tmp_path: Path) -> None:
    env, paths = _make_env(tmp_path)
    image = tmp_path / "fondo.jpg"
    image.write_bytes(b"jpg")
    config_dir = paths["config"] / "caparazon"
    config_dir.mkdir(parents=True)
    config_file = config_dir / "wallpaper.json"
    config_file.write_text(
        json.dumps(
            {
                "enabled": True,
                "current": str(image),
                "transition": "slide",
                "transitionMs": 500,
                "kenBurns": True,
                "folders": [str(tmp_path)],
            }
        ),
        encoding="utf-8",
    )
    original = config_file.read_bytes()

    result = _run(env)
    assert result.returncode == 0, result.stderr
    calls = _calls(paths["log"])
    assert len(calls) == 1
    script = calls[0]["args"][3]
    assert f'"Path": {json.dumps(str(image))}' in script
    assert '"Transition": "slide"' in script
    assert '"DurationMs": 500' in script
    assert '"KenBurns": true' in script

    config_file.write_text(
        json.dumps(
            {
                "enabled": False,
                "current": str(image),
                "transition": "zoom",
                "transitionMs": 900,
                "kenBurns": False,
            }
        ),
        encoding="utf-8",
    )
    disabled_result = _run(env)
    assert disabled_result.returncode == 0
    assert len(_calls(paths["log"])) == 1
    assert config_file.read_bytes() != original

    config_file.write_text("no es json", encoding="utf-8")
    broken = _run(env)
    assert broken.returncode == 0
    assert len(_calls(paths["log"])) == 1

    config_file.unlink()
    missing = _run(env)
    assert missing.returncode == 0
    assert len(_calls(paths["log"])) == 1


def test_sync_falls_back_to_org_kde_image_without_plugin(tmp_path: Path) -> None:
    env, paths = _make_env(tmp_path, plugin=False)
    image = tmp_path / "fondo.png"
    image.write_bytes(b"png")
    gif = tmp_path / "anim.gif"
    gif.write_bytes(b"gif")
    video = tmp_path / "clip.mp4"
    video.write_bytes(b"mp4")

    result = _run(env, "--path", str(image))
    assert result.returncode == 0, result.stderr
    calls = _calls(paths["log"])
    assert len(calls) == 1
    script = calls[0]["args"][3]
    assert 'var caparazonPlugin = "org.kde.image";' in script
    assert f'"Image": {json.dumps(str(image))}' in script
    assert '"ForceImageAnimation": false' in script
    assert '"PreviewImage": "null"' in script
    assert '"Path"' not in script

    result = _run(env, "--path", str(gif))
    assert result.returncode == 0, result.stderr
    calls = _calls(paths["log"])
    assert len(calls) == 2
    script = calls[1]["args"][3]
    assert 'var caparazonPlugin = "org.kde.image";' in script
    assert '"ForceImageAnimation": false' in script
    assert str(gif) not in script
    assert "wallpapers/frames/" in script
    assert '"Image":' in script

    # Sin plugin, un vídeo también se reduce a su primer fotograma fijo.
    result = _run(env, "--path", str(video))
    assert result.returncode == 0, result.stderr
    calls = _calls(paths["log"])
    assert len(calls) == 3
    script = calls[2]["args"][3]
    assert 'var caparazonPlugin = "org.kde.image";' in script
    assert str(video) not in script
    assert "wallpapers/frames/" in script


def test_sync_skips_outside_plasma_disabled_or_bad_file(tmp_path: Path) -> None:
    image = tmp_path / "fondo.png"
    image.write_bytes(b"png")

    niri_env, niri_paths = _make_env(tmp_path / "niri", plasma=False)
    assert _run(niri_env, "--path", str(image)).returncode == 0
    assert _calls(niri_paths["log"]) == []
    assert not _lock_config(niri_paths).exists()

    disabled_env, disabled_paths = _make_env(tmp_path / "disabled")
    disabled_env["CAPARAZON_NO_KDE_WALLPAPER"] = "1"
    assert _run(disabled_env, "--path", str(image)).returncode == 0
    assert _calls(disabled_paths["log"]) == []
    assert not _lock_config(disabled_paths).exists()

    kde_env, kde_paths = _make_env(tmp_path / "missing")
    missing_result = _run(kde_env, "--path", str(tmp_path / "no-existe.png"))
    assert missing_result.returncode == 1
    assert _calls(kde_paths["log"]) == []
    assert not _lock_config(kde_paths).exists()

    # --print-script no llama a D-Bus ni toca la configuración.
    printed = _run(kde_env, "--path", str(image), "--print-script")
    assert printed.returncode == 0
    assert "// Caparazón Shell" in printed.stdout
    assert _calls(kde_paths["log"]) == []
    assert not _lock_config(kde_paths).exists()


def test_sync_falls_back_across_dbus_tools_and_reports_failures(
    tmp_path: Path,
) -> None:
    env, paths = _make_env(tmp_path, qdbus=False)
    image = tmp_path / "fondo.jpg"
    image.write_bytes(b"jpg")
    _write_fake_tool(paths["bin"], "qdbus6", paths["log"], fail=True)
    _write_fake_tool(paths["bin"], "gdbus", paths["log"])
    _write_fake_tool(paths["bin"], "dbus-send", paths["log"], fail=True)

    result = _run(env, "--path", str(image))
    assert result.returncode == 0, result.stderr
    calls = _calls(paths["log"])
    assert [call["tool"] for call in calls] == ["qdbus6", "gdbus"]
    gdbus_args = calls[1]["args"]
    assert "--method" in gdbus_args
    assert "org.kde.PlasmaShell.evaluateScript" in gdbus_args
    assert gdbus_args[-1].startswith('"')

    # Si todas las herramientas fallan, devuelve error sin tocar archivos.
    fail_env, fail_paths = _make_env(tmp_path / "all-fail", qdbus=False)
    for tool in ("qdbus6", "gdbus", "dbus-send"):
        _write_fake_tool(fail_paths["bin"], tool, fail_paths["log"], fail=True)
    failed = _run(fail_env, "--path", str(image))
    assert failed.returncode == 1
    assert "no se pudo aplicar" in failed.stderr.lower()
    assert [call["tool"] for call in _calls(fail_paths["log"])] == [
        "qdbus6", "gdbus", "dbus-send"
    ]


def test_sync_animated_wallpaper_uses_static_first_frame_everywhere(
    tmp_path: Path,
) -> None:
    env, paths = _make_env(tmp_path)
    gif = tmp_path / "anim.gif"
    gif.write_bytes(b"GIF89a")
    video = tmp_path / "clip.mp4"
    video.write_bytes(b"mp4")

    # Con el plugin propio, Plasma recibe el primer fotograma fijo como
    # respaldo bajo la capa QML; el GIF/vídeo original no se manda a KDE.
    result = _run(env, "--path", str(gif), "--transition", "zoom")
    assert result.returncode == 0, result.stderr
    calls = _calls(paths["log"])
    assert len(calls) == 1
    script = calls[0]["args"][3]
    assert 'var caparazonPlugin = "org.caparazon.shell.wallpaper";' in script
    assert str(gif) not in script
    assert '"Transparent": false' in script
    assert '"Transition": "zoom"' in script
    assert "ForceImageAnimation" not in script
    frames = list(
        (paths["cache"] / "caparazon" / "wallpapers" / "frames").glob("*.png")
    )
    assert len(frames) == 1
    assert f'"Path": {json.dumps(str(frames[0]))}' in script

    # El vídeo también se reduce a su primer fotograma fijo.
    result_video = _run(env, "--path", str(video))
    assert result_video.returncode == 0, result_video.stderr
    calls = _calls(paths["log"])
    script_video = calls[-1]["args"][3]
    assert str(video) not in script_video
    assert "wallpapers/frames/" in script_video

    # Sin plugin, org.kde.image recibe el mismo fotograma fijo cacheado.
    env, paths = _make_env(tmp_path / "fallback", plugin=False)
    result_fallback = _run(env, "--path", str(gif))
    assert result_fallback.returncode == 0, result_fallback.stderr
    calls = _calls(paths["log"])
    script_fallback = calls[-1]["args"][3]
    assert 'var caparazonPlugin = "org.kde.image";' in script_fallback
    assert str(gif) not in script_fallback
    assert '"ForceImageAnimation": false' in script_fallback
    frames = list(
        (paths["cache"] / "caparazon" / "wallpapers" / "frames").glob("*.png")
    )
    assert len(frames) == 1
    assert f'"Image": {json.dumps(str(frames[0]))}' in script_fallback


def test_sync_uses_previous_cached_image_when_frame_extraction_fails(
    tmp_path: Path,
) -> None:
    env, paths = _make_env(tmp_path)
    gif = tmp_path / "roto.gif"
    gif.write_bytes(b"GIF89a")
    env["FAKE_FFMPEG_FAIL"] = "1"

    key = hashlib.sha1(os.path.realpath(str(gif)).encode("utf-8")).hexdigest()
    frames = paths["cache"] / "caparazon" / "wallpapers" / "frames"
    frames.mkdir(parents=True)
    previous = frames / f"{key}.png"
    previous.write_bytes(b"fotograma-previo")

    # La extracción falla, pero hay un fotograma previo válido del mismo
    # fondo: el plugin recibe esa imagen fija y Transparent=false, nunca el GIF
    # original ni un estado transparente/negro.
    result = _run(env, "--path", str(gif))
    assert result.returncode == 0, result.stderr
    calls = _calls(paths["log"])
    assert len(calls) == 1
    script = calls[0]["args"][3]
    assert f'"Path": {json.dumps(str(previous))}' in script
    assert str(gif) not in script
    assert '"Transparent": false' in script

    # También sirve una miniatura cacheada del escaneo si no hay fotograma.
    env2, paths2 = _make_env(tmp_path / "thumb")
    gif2 = tmp_path / "thumb" / "roto.gif"
    gif2.parent.mkdir(parents=True, exist_ok=True)
    gif2.write_bytes(b"GIF89a")
    env2["FAKE_FFMPEG_FAIL"] = "1"
    key2 = hashlib.sha1(os.path.realpath(str(gif2)).encode("utf-8")).hexdigest()
    thumbs = paths2["cache"] / "caparazon" / "wallpapers" / "thumbs"
    thumbs.mkdir(parents=True)
    thumb = thumbs / f"{key2}.jpg"
    thumb.write_bytes(b"miniatura-previa")
    result2 = _run(env2, "--path", str(gif2))
    assert result2.returncode == 0, result2.stderr
    script2 = _calls(paths2["log"])[0]["args"][3]
    assert f'"Path": {json.dumps(str(thumb))}' in script2
    assert str(gif2) not in script2

    # Si no hay ninguna imagen previa válida, no se toca Plasma (no se deja
    # el plugin apuntando a transparente/negro ni al vídeo original).
    env3, paths3 = _make_env(tmp_path / "sin-respaldo")
    video3 = tmp_path / "sin-respaldo" / "clip.mp4"
    video3.parent.mkdir(parents=True, exist_ok=True)
    video3.write_bytes(b"mp4")
    env3["FAKE_FFMPEG_FAIL"] = "1"
    result3 = _run(env3, "--path", str(video3))
    assert result3.returncode == 1
    assert "fotograma" in result3.stderr.lower()
    assert _calls(paths3["log"]) == []


def test_sync_fallback_reports_first_frame_failures(tmp_path: Path) -> None:
    env, paths = _make_env(tmp_path, plugin=False)
    gif = tmp_path / "roto.gif"
    gif.write_bytes(b"GIF")
    env["FAKE_FFMPEG_FAIL"] = "1"
    result = _run(env, "--path", str(gif))
    assert result.returncode == 1
    assert "fotograma" in result.stderr.lower()
    assert _calls(paths["log"]) == []
