"""Tests del backend de wallpapers y paletas de Caparazón Shell.

Todo se ejecuta en un sandbox con HOME/XDG temporales y binarios ``ffmpeg`` y
``matugen`` falsos dentro de ``tmp_path``: nunca se llama a los del host.
"""

from __future__ import annotations

import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path
from typing import Any

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(REPOSITORY_ROOT / "tests" / "support"))
import wallpaper_go  # noqa: E402

THEME_STYLE = REPOSITORY_ROOT / "theme" / "ThemeStyle.qml"
PALETTE = REPOSITORY_ROOT / "theme" / "MatugenPalette.qml"

PALETTE_KEYS = [
    "surface",
    "surfaceContainerLowest",
    "surfaceContainerLow",
    "surfaceContainer",
    "surfaceContainerHigh",
    "surfaceContainerHighest",
    "fgSurface",
    "fgSurfaceVariant",
    "outline",
    "outlineVariant",
    "primary",
    "fgPrimary",
    "secondary",
    "tertiary",
    "error",
    "errorContainer",
    "fgErrorContainer",
]
PALETTE_FILES = {
    "material": "colors-wallpaper-material.json",
    "oled": "colors-wallpaper-oled.json",
    "perla": "colors-wallpaper-perla.json",
    "ghost": "colors-wallpaper-ghost.json",
    "mamba-negra": "colors-wallpaper-mamba-negra.json",
}
HEX_COLOR = re.compile(r"^#[0-9a-fA-F]{6}$")

FIXED_SURFACES = {
    "oled": {
        "surface": "#000000",
        "surfaceContainerLowest": "#000000",
        "surfaceContainerLow": "#080808",
        "surfaceContainer": "#0F0F0F",
        "surfaceContainerHigh": "#161616",
        "surfaceContainerHighest": "#1E1E1E",
        "fgSurface": "#F2F2F2",
        "fgSurfaceVariant": "#B8B8B8",
        "outline": "#6E6E6E",
        "outlineVariant": "#2A2A2A",
    },
    "perla": {
        "surface": "#FAF9F6",
        "surfaceContainerLowest": "#FFFFFF",
        "surfaceContainerLow": "#F4F2ED",
        "surfaceContainer": "#EDEAE4",
        "surfaceContainerHigh": "#E5E1DA",
        "surfaceContainerHighest": "#DBD6CD",
        "fgSurface": "#1C1B19",
        "fgSurfaceVariant": "#56534D",
        "outline": "#9B968C",
        "outlineVariant": "#D6D1C7",
    },
    "ghost": {
        "surface": "#FFFFFF",
        "surfaceContainerLowest": "#FFFFFF",
        "surfaceContainerLow": "#F8F7F4",
        "surfaceContainer": "#F1F0EC",
        "surfaceContainerHigh": "#EAE8E3",
        "surfaceContainerHighest": "#E2E0DA",
        "fgSurface": "#1C1B19",
        "fgSurfaceVariant": "#56534D",
        "outline": "#9B968C",
        "outlineVariant": "#D6D1C7",
    },
    "mamba-negra": {
        "surface": "#000000",
        "surfaceContainerLowest": "#000000",
        "surfaceContainerLow": "#000000",
        "surfaceContainer": "#000000",
        "surfaceContainerHigh": "#161616",
        "surfaceContainerHighest": "#1E1E1E",
        "fgSurface": "#F2F2F2",
        "fgSurfaceVariant": "#B8B8B8",
        "outline": "#6E6E6E",
        "outlineVariant": "#2A2A2A",
    },
}

MATUGEN_ROLES = [
    "surface",
    "surface_container_lowest",
    "surface_container_low",
    "surface_container",
    "surface_container_high",
    "surface_container_highest",
    "on_surface",
    "on_surface_variant",
    "outline",
    "outline_variant",
    "primary",
    "on_primary",
    "secondary",
    "tertiary",
    "error",
    "error_container",
    "on_error_container",
]

ACCENT_ROLE_MAP = {
    "primary": "primary",
    "fgPrimary": "on_primary",
    "secondary": "secondary",
    "tertiary": "tertiary",
    "error": "error",
    "errorContainer": "error_container",
    "fgErrorContainer": "on_error_container",
}

MATERIAL_SURFACE_ROLE_MAP = {
    "surface": "surface",
    "surfaceContainerLowest": "surface_container_lowest",
    "surfaceContainerLow": "surface_container_low",
    "surfaceContainer": "surface_container",
    "surfaceContainerHigh": "surface_container_high",
    "surfaceContainerHighest": "surface_container_highest",
    "fgSurface": "on_surface",
    "fgSurfaceVariant": "on_surface_variant",
    "outline": "outline",
    "outlineVariant": "outline_variant",
}


def _fake_color(index: int, mode: str) -> str:
    if mode == "dark":
        return "#{:02x}{:02x}{:02x}".format(0x10 + index, 0x20 + index, 0x30 + index)
    return "#{:02x}{:02x}{:02x}".format(0x90 + index, 0xA0 + index, 0xB0 + index)


def fake_matugen_payload() -> dict[str, Any]:
    colors: dict[str, Any] = {}
    for index, role in enumerate(MATUGEN_ROLES):
        colors[role] = {
            "dark": {"color": _fake_color(index, "dark")},
            "light": {"color": _fake_color(index, "light")},
        }
    return {"colors": colors}


def expected_matugen_palettes() -> dict[str, dict[str, str]]:
    role_index = {role: index for index, role in enumerate(MATUGEN_ROLES)}
    dark_accents = {
        key: _fake_color(role_index[role], "dark")
        for key, role in ACCENT_ROLE_MAP.items()
    }
    light_accents = {
        key: _fake_color(role_index[role], "light")
        for key, role in ACCENT_ROLE_MAP.items()
    }
    material_surfaces = {
        key: _fake_color(role_index[role], "dark")
        for key, role in MATERIAL_SURFACE_ROLE_MAP.items()
    }
    modes = {
        "material": (material_surfaces, dark_accents),
        "oled": (FIXED_SURFACES["oled"], dark_accents),
        "perla": (FIXED_SURFACES["perla"], light_accents),
        "ghost": (FIXED_SURFACES["ghost"], dark_accents),
        "mamba-negra": (FIXED_SURFACES["mamba-negra"], light_accents),
    }
    result: dict[str, dict[str, str]] = {}
    for style, (surfaces, accents) in modes.items():
        palette: dict[str, str] = {}
        for key in PALETTE_KEYS:
            palette[key] = surfaces[key] if key in surfaces else accents[key]
        result[style] = palette
    return result


@pytest.fixture
def sandbox(tmp_path: Path):
    home = tmp_path / "home"
    config = tmp_path / "config"
    cache = tmp_path / "cache"
    data = tmp_path / "data"
    state = tmp_path / "state"
    bin_dir = tmp_path / "bin"
    logs = tmp_path / "logs"
    for folder in (home, config, cache, data, state, bin_dir, logs):
        folder.mkdir(parents=True, exist_ok=True)
    env = {
        "PATH": str(bin_dir),
        "HOME": str(home),
        "XDG_CONFIG_HOME": str(config),
        "XDG_CACHE_HOME": str(cache),
        "XDG_DATA_HOME": str(data),
        "XDG_STATE_HOME": str(state),
        "LANG": "C.UTF-8",
        "LC_ALL": "C.UTF-8",
        "PYTHONIOENCODING": "utf-8",
    }
    return {
        "env": env,
        "tmp": tmp_path,
        "home": home,
        "config": config,
        "cache": cache,
        "data": data,
        "state": state,
        "bin": bin_dir,
        "logs": logs,
    }


def run_cli(
    env: dict[str, str], *args: str, timeout: int = 25
) -> subprocess.CompletedProcess[str]:
    return subprocess.run(  # noqa: S603
        [str(wallpaper_go.binary("caparazon-wallpaper")), *args],
        env=env,
        capture_output=True,
        text=True,
        timeout=timeout,
        check=False,
    )


def run_ok(env: dict[str, str], *args: str) -> dict[str, Any]:
    result = run_cli(env, *args)
    assert result.returncode == 0, result.stderr
    return json.loads(result.stdout)


def run_error(env: dict[str, str], *args: str) -> dict[str, Any]:
    result = run_cli(env, *args)
    assert result.returncode != 0
    assert result.stdout == ""
    payload = json.loads(result.stderr)
    assert isinstance(payload.get("error"), str)
    assert payload["error"]
    return payload


def write_fake_ffmpeg(
    bin_dir: Path,
    log_path: Path,
    *,
    rgb: bytes = b"\xdc\x28\x32",
) -> Path:
    script = bin_dir / "ffmpeg"
    script.write_text(
        f"""#!{sys.executable}
import os, sys
args = sys.argv[1:]
log = os.environ.get("FAKE_FFMPEG_LOG", {str(log_path)!r})
if log:
    with open(log, "a", encoding="utf-8") as handle:
        handle.write("\\t".join(args) + "\\n")
if os.environ.get("FAKE_FFMPEG_FAIL") == "1":
    raise SystemExit(1)
if os.environ.get("FAKE_FFMPEG_FAIL_SEEK") == "1" and "-ss" in args:
    raise SystemExit(1)
if "rawvideo" in args and "-" in args:
    sys.stdout.buffer.write({rgb!r} * 1024)
    raise SystemExit(0)
output = args[-1]
with open(output, "wb") as handle:
    handle.write(b"fake-media-frame")
raise SystemExit(0)
""",
        encoding="utf-8",
    )
    script.chmod(0o755)
    return script


def write_fake_matugen(
    bin_dir: Path,
    log_path: Path,
    *,
    payload: dict[str, Any] | None = None,
) -> Path:
    script = bin_dir / "matugen"
    embedded = json.dumps(payload if payload is not None else fake_matugen_payload())
    script.write_text(
        f"""#!{sys.executable}
import json, os, sys
args = sys.argv[1:]
log = os.environ.get("FAKE_MATUGEN_LOG", {str(log_path)!r})
with open(log, "a", encoding="utf-8") as handle:
    handle.write(json.dumps(args) + "\\n")
if os.environ.get("FAKE_MATUGEN_FAIL") == "1":
    raise SystemExit(3)
print({embedded!r})
""",
        encoding="utf-8",
    )
    script.chmod(0o755)
    return script


def read_json_lines(path: Path) -> list[Any]:
    if not path.exists():
        return []
    return [
        json.loads(line)
        for line in path.read_text(encoding="utf-8").splitlines()
        if line.strip()
    ]


def tree_snapshot(roots: list[Path]) -> dict[str, bytes]:
    snapshot: dict[str, bytes] = {}
    for root in roots:
        if not root.exists():
            continue
        for path in sorted(root.rglob("*")):
            if path.is_file():
                snapshot[str(path)] = path.read_bytes()
    return snapshot


def assert_no_tmp_files(folder: Path) -> None:
    leftovers = [
        str(path)
        for path in folder.rglob("*")
        if path.is_file() and path.name.endswith(".tmp")
    ]
    assert leftovers == []


# ---------------------------------------------------------------------------
# scan
# ---------------------------------------------------------------------------


def test_scan_classifies_dedupes_sorts_and_caches_thumbnails(sandbox) -> None:
    env = dict(sandbox["env"])
    tmp = sandbox["tmp"]
    root = tmp / "wallpapers"
    nested = root / "nested"
    hidden_dir = root / ".oculta"
    outside = tmp / "outside"
    for folder in (root, nested, hidden_dir, outside):
        folder.mkdir(parents=True, exist_ok=True)

    files = {
        "alpha.jpg": ("image", root / "alpha.jpg"),
        "beta.png": ("image", root / "beta.png"),
        "bravo.gif": ("animated", root / "bravo.gif"),
        "charlie.mp4": ("video", root / "charlie.mp4"),
        "delta.webm": ("video", root / "delta.webm"),
        "echo.svg": ("image", root / "echo.svg"),
        "foxtrot.webp": ("image", root / "foxtrot.webp"),
        "golf.tiff": ("image", root / "golf.tiff"),
        "hotel.bmp": ("image", root / "hotel.bmp"),
        "nested/anime.gif": ("animated", nested / "anime.gif"),
    }
    for relative, (_kind, path) in files.items():
        path.write_bytes(b"fake-media-" + relative.encode())
    (root / "ignore.txt").write_text("no es un wallpaper", encoding="utf-8")
    (root / ".hidden.jpg").write_bytes(b"hidden")
    (hidden_dir / "secret.png").write_bytes(b"secret")
    (outside / "fuera.png").write_bytes(b"outside")
    # Symlinks: ni archivo enlazado ni carpeta enlazada deben aparecer.
    (root / "link.png").symlink_to(root / "alpha.jpg")
    (root / "linked_dir").symlink_to(outside, target_is_directory=True)

    log = sandbox["logs"] / "ffmpeg.log"
    write_fake_ffmpeg(sandbox["bin"], log)
    env["FAKE_FFMPEG_LOG"] = str(log)
    cache = tmp / "thumb-cache"

    payload = run_ok(
        env,
        "scan",
        "--dir",
        str(root),
        "--dir",
        str(root),
        "--dir",
        str(nested),
        "--cache",
        str(cache),
    )

    wallpapers = payload["wallpapers"]
    by_path = {item["path"]: item for item in wallpapers}
    expected_paths = {str(path) for _kind, path in files.values()}
    assert set(by_path) == expected_paths
    assert len(wallpapers) == len(files)
    assert str(root / ".hidden.jpg") not in by_path
    assert str(hidden_dir / "secret.png") not in by_path
    assert str(outside / "fuera.png") not in by_path
    assert str(root / "link.png") not in by_path
    assert str(root / "ignore.txt") not in by_path

    for relative, (kind, path) in files.items():
        entry = by_path[str(path)]
        assert entry["kind"] == kind
        assert entry["name"] == path.stem
        assert entry["folder"] == str(path.parent)
        if kind == "image":
            assert entry["thumb"] == str(path)
        else:
            expected_key = hashlib.sha1(
                os.path.realpath(str(path)).encode("utf-8")
            ).hexdigest()
            expected_thumb = (
                cache / "wallpapers" / "thumbs" / f"{expected_key}.jpg"
            )
            assert entry["thumb"] == str(expected_thumb)
            assert expected_thumb.is_file()

    names = [item["name"] for item in wallpapers]
    assert names == sorted(names, key=str.casefold)
    assert payload["folders"] == [
        str(root),
        str(nested),
    ]

    log_entries = log.read_text(encoding="utf-8").splitlines()
    assert len(log_entries) == 4
    expected_media_thumbs = {
        entry["thumb"] for entry in wallpapers if entry["kind"] != "image"
    }
    assert {line.split("\t")[-1] for line in log_entries} == expected_media_thumbs
    for line in log_entries:
        args = line.split("\t")
        assert args[0] == "-y"
        assert args[1] == "-ss" and args[2] == "1"
        assert "-i" in args and "-frames:v" in args
        assert "scale=320:-1" in args
        assert "-q:v" in args and "4" in args
        assert args[-1].startswith(str(cache / "wallpapers" / "thumbs"))
    assert_no_tmp_files(cache)

    # Segunda pasada: la caché está actualizada y no vuelve a llamar a ffmpeg.
    before = len(log.read_text(encoding="utf-8").splitlines())
    payload_again = run_ok(
        env,
        "scan",
        "--dir",
        str(root),
        "--cache",
        str(cache),
    )
    assert payload_again["wallpapers"] == wallpapers
    assert len(log.read_text(encoding="utf-8").splitlines()) == before

    # Cambiar tamaño/mtime de un GIF invalida sólo su miniatura.
    changed = root / "bravo.gif"
    changed.write_bytes(b"contenido-nuevo-mas-largo")
    stat = changed.stat()
    os.utime(changed, ns=(stat.st_atime_ns, stat.st_mtime_ns + 1_000_000_000))
    run_ok(env, "scan", "--dir", str(root), "--cache", str(cache))
    after = len(log.read_text(encoding="utf-8").splitlines())
    assert after == before + 1
    assert_no_tmp_files(cache)


def test_scan_retries_without_seek_when_ffmpeg_fails_with_ss(sandbox) -> None:
    env = dict(sandbox["env"])
    root = sandbox["tmp"] / "gifs"
    root.mkdir()
    gif = root / "loop.gif"
    gif.write_bytes(b"gif-falso")
    log = sandbox["logs"] / "ffmpeg.log"
    write_fake_ffmpeg(sandbox["bin"], log)
    env["FAKE_FFMPEG_LOG"] = str(log)
    env["FAKE_FFMPEG_FAIL_SEEK"] = "1"
    cache = sandbox["tmp"] / "cache-scan"

    payload = run_ok(
        env, "scan", "--dir", str(root), "--cache", str(cache)
    )
    entry = payload["wallpapers"][0]
    assert entry["kind"] == "animated"
    assert entry["thumb"] != ""
    assert Path(entry["thumb"]).is_file()

    lines = [
        line.split("\t")
        for line in log.read_text(encoding="utf-8").splitlines()
    ]
    assert len(lines) == 2
    assert "-ss" in lines[0]
    assert "-ss" not in lines[1]
    assert "-y" in lines[1]
    assert "-i" in lines[1]


def test_scan_survives_without_ffmpeg_and_ignores_missing_dirs(sandbox) -> None:
    env = dict(sandbox["env"])
    root = sandbox["tmp"] / "no-ffmpeg"
    root.mkdir()
    image = root / "foto.png"
    gif = root / "anim.gif"
    video = root / "clip.mp4"
    for path in (image, gif, video):
        path.write_bytes(b"falso")
    env["FAKE_FFMPEG_FAIL"] = "1"
    # Con PATH apuntando a un bin vacío, no existe ffmpeg.
    payload = run_ok(
        env,
        "scan",
        "--dir",
        str(root),
        "--dir",
        str(sandbox["tmp"] / "no-existe"),
        "--cache",
        str(sandbox["tmp"] / "cache-no-ffmpeg"),
    )
    assert payload["folders"] == [str(root)]
    by_name = {item["name"]: item for item in payload["wallpapers"]}
    assert by_name["foto"]["thumb"] == str(image)
    assert by_name["anim"]["thumb"] == ""
    assert by_name["clip"]["thumb"] == ""

    # Si ffmpeg existe pero falla, el scan sigue siendo válido y thumb vacío.
    write_fake_ffmpeg(sandbox["bin"], sandbox["logs"] / "ffmpeg-fail.log")
    env["FAKE_FFMPEG_FAIL"] = "1"
    payload_fail = run_ok(
        env,
        "scan",
        "--dir",
        str(root),
        "--cache",
        str(sandbox["tmp"] / "cache-ffmpeg-fail"),
    )
    assert len(payload_fail["wallpapers"]) == 3
    for item in payload_fail["wallpapers"]:
        if item["kind"] != "image":
            assert item["thumb"] == ""


def test_scan_uses_default_pictures_folders(sandbox) -> None:
    env = dict(sandbox["env"])
    default_dir = sandbox["home"] / "Pictures" / "Wallpapers"
    default_dir.mkdir(parents=True)
    image = default_dir / "por-defecto.jpg"
    image.write_bytes(b"jpg")

    payload = run_ok(env, "scan", "--cache", str(sandbox["tmp"] / "c"))
    assert payload["folders"] == [
        str(default_dir),
        str(sandbox["home"] / "Pictures"),
    ]
    assert [item["path"] for item in payload["wallpapers"]] == [str(image)]


def test_scan_handles_tilde_and_cache_errors_without_traceback(sandbox) -> None:
    env = dict(sandbox["env"])
    pictures = sandbox["home"] / "Pictures"
    pictures.mkdir(parents=True)
    (pictures / "uno.jpg").write_bytes(b"jpg")
    (pictures / "dos.gif").write_bytes(b"gif")
    write_fake_ffmpeg(sandbox["bin"], sandbox["logs"] / "ffmpeg.log")
    # La caché apunta a un archivo: generar la miniatura falla, no el scan.
    bad_cache = sandbox["tmp"] / "no-es-carpeta"
    bad_cache.write_text("archivo", encoding="utf-8")

    payload = run_ok(
        env, "scan", "--dir", "~/Pictures", "--cache", str(bad_cache)
    )
    by_name = {item["name"]: item for item in payload["wallpapers"]}
    assert by_name["uno"]["thumb"] == str(pictures / "uno.jpg")
    assert by_name["dos"]["thumb"] == ""
    assert payload["folders"] == [str(pictures)]


# ---------------------------------------------------------------------------
# extract con matugen
# ---------------------------------------------------------------------------


def test_extract_with_matugen_writes_five_palettes_and_args(sandbox) -> None:
    env = dict(sandbox["env"])
    tmp = sandbox["tmp"]
    source = tmp / "fondo.png"
    source.write_bytes(b"imagen-falsa")
    matugen_log = sandbox["logs"] / "matugen.log"
    ffmpeg_log = sandbox["logs"] / "ffmpeg.log"
    matugen_bin = write_fake_matugen(sandbox["bin"], matugen_log)
    write_fake_ffmpeg(sandbox["bin"], ffmpeg_log)
    env["FAKE_MATUGEN_LOG"] = str(matugen_log)

    watched = [sandbox["home"], sandbox["config"], sandbox["data"], sandbox["state"]]
    before = tree_snapshot(watched)
    cache = tmp / "cache-extract"

    payload = run_ok(
        env,
        "extract",
        str(source),
        "--cache",
        str(cache),
        "--scheme",
        "scheme-vibrant",
        "--matugen",
        str(matugen_bin),
    )

    assert payload["ok"] is True
    assert payload["source"] == str(source)
    assert payload["scheme"] == "scheme-vibrant"
    assert payload["palette"] == expected_matugen_palettes()["material"]
    assert [Path(path).name for path in payload["files"]] == [
        PALETTE_FILES[style]
        for style in ("material", "oled", "perla", "ghost", "mamba-negra")
    ]
    assert all(Path(path).is_file() for path in payload["files"])
    assert all(Path(path).parent == cache for path in payload["files"])

    calls = read_json_lines(matugen_log)
    assert calls == [
        [
            "image",
            str(source),
            "--dry-run",
            "-j",
            "hex",
            "-t",
            "scheme-vibrant",
            "-m",
            "dark",
            "--prefer",
            "saturation",
        ]
    ]
    assert read_json_lines(ffmpeg_log) == []

    expected = expected_matugen_palettes()
    for style, filename in PALETTE_FILES.items():
        target = cache / filename
        palette = json.loads(target.read_text(encoding="utf-8"))
        assert list(palette) == PALETTE_KEYS
        assert palette == expected[style]
        assert all(HEX_COLOR.match(value) for value in palette.values())
        if style in FIXED_SURFACES:
            for key, value in FIXED_SURFACES[style].items():
                assert palette[key] == value
        assert all(HEX_COLOR.match(palette[key]) for key in expected[style])
        assert re.fullmatch(r"#[0-9a-f]{6}", palette["primary"])

    # Comprobaciones explícitas de plantillas: oscuro vs claro.
    material = expected["material"]
    assert (
        json.loads((cache / PALETTE_FILES["material"]).read_text(encoding="utf-8"))
        == material
    )
    oled = json.loads((cache / PALETTE_FILES["oled"]).read_text(encoding="utf-8"))
    perla = json.loads((cache / PALETTE_FILES["perla"]).read_text(encoding="utf-8"))
    ghost = json.loads((cache / PALETTE_FILES["ghost"]).read_text(encoding="utf-8"))
    mamba = json.loads(
        (cache / PALETTE_FILES["mamba-negra"]).read_text(encoding="utf-8")
    )
    dark_primary = _fake_color(MATUGEN_ROLES.index("primary"), "dark")
    light_primary = _fake_color(MATUGEN_ROLES.index("primary"), "light")
    assert oled["primary"] == dark_primary
    assert ghost["primary"] == dark_primary
    assert perla["primary"] == light_primary
    assert mamba["primary"] == light_primary
    assert oled["surface"] == "#000000"
    assert perla["surface"] == "#FAF9F6"
    assert ghost["surface"] == "#FFFFFF"
    assert mamba["surfaceContainerLow"] == "#000000"
    assert material["surface"] == _fake_color(
        MATUGEN_ROLES.index("surface"), "dark"
    )

    assert_no_tmp_files(cache)
    assert tree_snapshot(watched) == before


def test_extract_uses_default_xdg_cache_when_cache_flag_missing(sandbox) -> None:
    env = dict(sandbox["env"])
    tmp = sandbox["tmp"]
    source = tmp / "default-cache.jpg"
    source.write_bytes(b"imagen")
    matugen_log = sandbox["logs"] / "matugen.log"
    write_fake_matugen(sandbox["bin"], matugen_log)
    env["FAKE_MATUGEN_LOG"] = str(matugen_log)

    payload = run_ok(env, "extract", str(source))
    expected_cache = sandbox["cache"] / "caparazon"
    assert all(Path(path).parent == expected_cache for path in payload["files"])
    assert (expected_cache / PALETTE_FILES["material"]).is_file()
    assert (expected_cache / PALETTE_FILES["mamba-negra"]).is_file()


def test_extract_video_and_gif_use_temporary_frame(sandbox) -> None:
    tmp = sandbox["tmp"]
    corpus = tmp / "media"
    corpus.mkdir()
    mp4 = corpus / "clip.mp4"
    gif = corpus / "anim.gif"
    mp4.write_bytes(b"video-falso")
    gif.write_bytes(b"gif-falso")

    for source in (mp4, gif):
        env = dict(sandbox["env"])
        ffmpeg_log = sandbox["logs"] / f"ffmpeg-{source.stem}.log"
        matugen_log = sandbox["logs"] / f"matugen-{source.stem}.log"
        ffmpeg_bin = write_fake_ffmpeg(sandbox["bin"], ffmpeg_log)
        matugen_bin = write_fake_matugen(sandbox["bin"], matugen_log)
        env["FAKE_FFMPEG_LOG"] = str(ffmpeg_log)
        env["FAKE_MATUGEN_LOG"] = str(matugen_log)
        cache = tmp / f"cache-{source.stem}"

        payload = run_ok(
            env,
            "extract",
            str(source),
            "--cache",
            str(cache),
            "--ffmpeg",
            str(ffmpeg_bin),
            "--matugen",
            str(matugen_bin),
        )

        assert payload["ok"] is True
        assert payload["source"] == str(source)
        assert len(payload["files"]) == 5
        assert all(Path(path).is_file() for path in payload["files"])
        assert sorted(path.name for path in cache.iterdir()) == sorted(
            PALETTE_FILES.values()
        )
        assert_no_tmp_files(cache)

        ffmpeg_calls = [
            line.split("\t")
            for line in ffmpeg_log.read_text(encoding="utf-8").splitlines()
        ]
        assert len(ffmpeg_calls) == 1
        ffmpeg_args = ffmpeg_calls[0]
        assert ffmpeg_args[:3] == ["-y", "-i", str(source)]
        assert "scale=256:-1" in ffmpeg_args
        frame_path = Path(ffmpeg_args[-1])
        assert frame_path.parent == cache
        assert frame_path.suffix == ".png"
        # El fotograma temporal se borra al terminar.
        assert not frame_path.exists()

        matugen_calls = read_json_lines(matugen_log)
        assert len(matugen_calls) == 1
        assert matugen_calls[0][0] == "image"
        assert matugen_calls[0][1] == str(frame_path)
        assert matugen_calls[0][1] != str(source)
        assert matugen_calls[0][2:] == [
            "--dry-run",
            "-j",
            "hex",
            "-t",
            "scheme-tonal-spot",
            "-m",
            "dark",
            "--prefer",
            "saturation",
        ]
        assert payload["palette"] == expected_matugen_palettes()["material"]


# ---------------------------------------------------------------------------
# Fallback sin matugen
# ---------------------------------------------------------------------------


def test_extract_fallback_without_matugen_is_valid_and_deterministic(
    sandbox,
) -> None:
    tmp = sandbox["tmp"]
    source = tmp / "fallback.png"
    source.write_bytes(b"png-falso")
    synthetic_rgb = b"\xdc\x28\x32"
    ffmpeg_log = sandbox["logs"] / "fallback-ffmpeg.log"
    write_fake_ffmpeg(sandbox["bin"], ffmpeg_log, rgb=synthetic_rgb)
    env = dict(sandbox["env"])
    env["FAKE_FFMPEG_LOG"] = str(ffmpeg_log)

    cache_one = tmp / "cache-one"
    cache_two = tmp / "cache-two"
    first = run_ok(
        env, "extract", str(source), "--cache", str(cache_one)
    )
    second = run_ok(
        env, "extract", str(source), "--cache", str(cache_two)
    )

    assert first["ok"] is True
    assert first["palette"] == second["palette"]
    assert [Path(path).name for path in first["files"]] == [
        PALETTE_FILES[style]
        for style in ("material", "oled", "perla", "ghost", "mamba-negra")
    ]

    for style, filename in PALETTE_FILES.items():
        one = cache_one / filename
        two = cache_two / filename
        assert one.read_bytes() == two.read_bytes()
        palette = json.loads(one.read_text(encoding="utf-8"))
        assert list(palette) == PALETTE_KEYS
        assert all(HEX_COLOR.match(value) for value in palette.values())
        if style in FIXED_SURFACES:
            for key, value in FIXED_SURFACES[style].items():
                assert palette[key] == value
        # El acento principal sale del rojo sintético.
        match = re.fullmatch(r"#([0-9a-f]{2})([0-9a-f]{2})([0-9a-f]{2})", palette["primary"])
        assert match is not None
        red, green, blue = (int(part, 16) for part in match.groups())
        assert red > green and red > blue
    assert_no_tmp_files(cache_one)
    assert_no_tmp_files(cache_two)

    calls = [line.split("\t") for line in ffmpeg_log.read_text(encoding="utf-8").splitlines()]
    assert len(calls) == 2
    for args in calls:
        assert args[:3] == ["-y", "-i", str(source)]
        assert "scale=32:32" in args
        assert "rawvideo" in args
        assert "rgb24" in args
        assert args[-1] == "-"
    # Nunca se invocó matugen (no existe en PATH).
    assert not (sandbox["bin"] / "matugen").exists()


def test_fallback_handles_synthetic_rgb_bytes(sandbox) -> None:
    env = dict(sandbox["env"])
    tmp = sandbox["tmp"]
    source = tmp / "sintetico.png"
    source.write_bytes(b"png-sintetico")

    def build(rgb: bytes, label: str) -> dict[str, dict[str, str]]:
        log = sandbox["logs"] / f"ffmpeg-{label}.log"
        write_fake_ffmpeg(sandbox["bin"], log, rgb=rgb)
        run_env = dict(env)
        run_env["FAKE_FFMPEG_LOG"] = str(log)
        cache = tmp / f"cache-sintetico-{label}"
        payload = run_ok(
            run_env, "extract", str(source), "--cache", str(cache)
        )
        result: dict[str, dict[str, str]] = {}
        for style, filename in PALETTE_FILES.items():
            palette = json.loads((cache / filename).read_text(encoding="utf-8"))
            assert list(palette) == PALETTE_KEYS
            assert len(palette) == len(PALETTE_KEYS)
            result[style] = palette
        assert payload["palette"] == result["material"]
        return result

    red = build(b"\xff\x10\x10", "rojo")
    assert red == build(b"\xff\x10\x10", "rojo-2")
    for palette in red.values():
        assert all(HEX_COLOR.match(value) for value in palette.values())
    for style in FIXED_SURFACES:
        for key, value in FIXED_SURFACES[style].items():
            assert red[style][key] == value

    blue = build(b"\x10\x10\xff", "azul")
    assert red["material"]["primary"] != blue["material"]["primary"]
    assert red["oled"]["primary"] != blue["oled"]["primary"]

    gray = build(b"\x80\x80\x80", "gris")
    for palette in gray.values():
        assert all(HEX_COLOR.match(value) for value in palette.values())

    empty_log = sandbox["logs"] / "ffmpeg-vacio.log"
    write_fake_ffmpeg(sandbox["bin"], empty_log, rgb=b"")
    env["FAKE_FFMPEG_LOG"] = str(empty_log)
    error = run_error(
        env,
        "extract",
        str(source),
        "--cache",
        str(tmp / "cache-sintetico-vacio"),
    )
    assert "rgb" in error["error"].lower() or "píxeles" in error["error"].lower()


def test_extract_fallback_works_without_matugen_for_video(sandbox) -> None:
    env = dict(sandbox["env"])
    tmp = sandbox["tmp"]
    source = tmp / "clip.webm"
    source.write_bytes(b"video-falso")
    ffmpeg_log = sandbox["logs"] / "fallback-video-ffmpeg.log"
    write_fake_ffmpeg(sandbox["bin"], ffmpeg_log, rgb=b"\x20\xdc\x40")
    env["FAKE_FFMPEG_LOG"] = str(ffmpeg_log)
    cache = tmp / "cache-fallback-video"

    payload = run_ok(env, "extract", str(source), "--cache", str(cache))
    assert payload["ok"] is True
    assert payload["source"] == str(source)
    assert len(payload["files"]) == 5
    calls = [
        line.split("\t")
        for line in ffmpeg_log.read_text(encoding="utf-8").splitlines()
    ]
    # Una llamada para el fotograma temporal y otra para los píxeles RGB.
    assert len(calls) == 2
    assert "scale=256:-1" in calls[0]
    assert "rawvideo" in calls[1]
    assert sorted(path.name for path in cache.iterdir()) == sorted(
        PALETTE_FILES.values()
    )
    assert_no_tmp_files(cache)


def test_extract_reports_clear_errors_without_host_side_effects(
    sandbox,
) -> None:
    env = dict(sandbox["env"])
    tmp = sandbox["tmp"]
    missing = run_error(env, "extract", str(tmp / "no-existe.png"))
    assert "no existe" in missing["error"].lower()

    unsupported = tmp / "foto.heic"
    unsupported.write_bytes(b"heic")
    payload = run_error(env, "extract", str(unsupported))
    assert "soportado" in payload["error"].lower()

    image = tmp / "sin-herramientas.png"
    image.write_bytes(b"png")
    no_tools = run_error(env, "extract", str(image), "--cache", str(tmp / "c1"))
    assert "matugen" in no_tools["error"].lower()
    assert "ffmpeg" in no_tools["error"].lower()
    assert not (tmp / "c1").exists()

    # Matugen falla y no hay ffmpeg: error JSON claro, sin traceback.
    matugen_log = sandbox["logs"] / "matugen-fail.log"
    write_fake_matugen(sandbox["bin"], matugen_log)
    env["FAKE_MATUGEN_FAIL"] = "1"
    failed = run_error(env, "extract", str(image), "--cache", str(tmp / "c2"))
    assert "ffmpeg" in failed["error"].lower()
    assert "traceback" not in failed["error"].lower()

    # Argumentos inválidos también son JSON por stderr.
    no_source = run_error(env, "extract")
    assert no_source["error"]
    bad_scheme = run_error(
        env,
        "extract",
        str(image),
        "--cache",
        str(tmp / "c3"),
        "--scheme",
        "../malo",
    )
    assert "esquema" in bad_scheme["error"].lower()


def test_extract_rejects_oversized_source(sandbox) -> None:
    tmp = sandbox["tmp"]
    source = tmp / "enorme.png"
    # Archivo disperso de más de 512 MiB: no ocupa disco ni se lee entero.
    with open(source, "wb") as handle:
        handle.truncate(512 * 1024 * 1024 + 1)
    cache = tmp / "cache-size"
    error = run_error(
        sandbox["env"],
        "extract",
        str(source),
        "--cache",
        str(cache),
    )
    assert "grande" in error["error"].lower()
    assert not cache.exists()


# ---------------------------------------------------------------------------
# ThemeStyle / MatugenPalette
# ---------------------------------------------------------------------------


def test_theme_style_persists_and_loads_palette_source() -> None:
    contents = THEME_STYLE.read_text(encoding="utf-8")

    assert 'property string paletteSource: "accent"' in contents
    assert 'readonly property var paletteSources: ["accent", "wallpaper"]' in contents
    assert 'property string paletteSource: "accent"' in contents
    assert '\\"paletteSource\\":' in contents
    assert "onPaletteSourceChanged" in contents
    assert "function setPaletteSource(value)" in contents
    assert "root.paletteSources.indexOf(value) === -1" in contents
    # Carga: un style.json antiguo sin paletteSource cae a "accent".
    assert "root.paletteSources.indexOf(adapter.paletteSource) === -1" in contents
    assert '? "accent"' in contents
    # Se conservan los contratos previos de style/auto/profile.
    assert '\\"style\\":' in contents
    assert '\\"auto\\":' in contents
    assert '\\"profile\\":' in contents
    assert "property bool auto: false" in contents
    assert "StyleProfiles.isValidId(adapter.profile)" in contents
    # El guardado sigue siendo atómico y en config/caparazon/style.json.
    assert "/.config/caparazon" in contents
    assert "style.json" in contents
    assert '> \\"$2.tmp\\" && mv \\"$2.tmp\\" \\"$2\\"' in contents


def test_theme_style_palette_file_switches_between_accent_and_wallpaper() -> None:
    contents = THEME_STYLE.read_text(encoding="utf-8")

    assert 'root.paletteSource === "wallpaper"' in contents
    assert '"colors-wallpaper-" + root.style + ".json"' in contents
    for name in (
        "colors.json",
        "colors-oled.json",
        "colors-perla.json",
        "colors-ghost.json",
        "colors-mamba-negra.json",
    ):
        assert f'"{name}"' in contents
    assert "function palettePathFor(name, source)" in contents
    assert '"/colors-wallpaper-" + safeName + ".json"' in contents
    assert "function wallpaperPalettePathFor(name)" in contents
    assert 'root.palettePathFor(name, "wallpaper")' in contents
    # En accent se conservan exactamente las cinco rutas de siempre.
    palette_block = contents[contents.index("function palettePathFor") : contents.index("function wallpaperPalettePathFor")]
    for name in (
        "colors.json",
        "colors-oled.json",
        "colors-perla.json",
        "colors-ghost.json",
        "colors-mamba-negra.json",
    ):
        assert f'"/{name}"' in palette_block
    assert 'source === "wallpaper" ? "wallpaper" : "accent"' in contents


def test_theme_style_set_palette_source_validates_and_saves() -> None:
    contents = THEME_STYLE.read_text(encoding="utf-8")
    start = contents.index("function setPaletteSource")
    end = contents.index("function setProfile", start)
    body = contents[start:end]

    assert "if (root.paletteSources.indexOf(value) === -1)" in body
    assert "return false;" in body
    assert "root.paletteSource = value;" in body
    assert "return true;" in body
    assert "root.save()" not in body  # el guardado lo dispara la señal
    assert "onPaletteSourceChanged: if (!root.syncing) root.save()" in contents


def test_matugen_palette_keeps_reading_theme_style_palette_file() -> None:
    contents = PALETTE.read_text(encoding="utf-8")

    assert "ThemeStyle.paletteFile" in contents
    assert "watchChanges: true" in contents
    assert "onPathChanged" in contents
    assert "onFileChanged: colorsFile.reload()" in contents


# ---------------------------------------------------------------------------
# frame: primer fotograma fijo para fondos animados
# ---------------------------------------------------------------------------


def test_frame_returns_static_images_unchanged(sandbox) -> None:
    image = sandbox["tmp"] / "foto.png"
    image.write_bytes(b"png")
    payload = run_ok(
        sandbox["env"], "frame", str(image), "--cache", str(sandbox["cache"])
    )
    assert payload["ok"] is True
    assert payload["path"] == str(image)
    assert payload["cached"] is False
    assert payload["kind"] == "image"


def test_frame_extracts_and_caches_first_frame_of_gif_and_video(
    sandbox,
) -> None:
    ffmpeg = write_fake_ffmpeg(sandbox["bin"], sandbox["logs"] / "ffmpeg.log")
    assert ffmpeg.is_file()
    gif = sandbox["tmp"] / "anim.gif"
    gif.write_bytes(b"GIF89a")
    video = sandbox["tmp"] / "clip.mp4"
    video.write_bytes(b"mp4")

    gif_payload = run_ok(
        sandbox["env"], "frame", str(gif), "--cache", str(sandbox["cache"])
    )
    assert gif_payload["cached"] is False
    gif_frame = Path(gif_payload["path"])
    assert gif_frame.is_file()
    assert gif_frame.name.endswith(".png")
    assert gif_frame.parent == sandbox["cache"] / "wallpapers" / "frames"
    assert gif_frame.read_bytes() == b"fake-media-frame"
    assert not any(
        path.name.endswith(".tmp") for path in gif_frame.parent.iterdir()
    )

    cached = run_ok(
        sandbox["env"], "frame", str(gif), "--cache", str(sandbox["cache"])
    )
    assert cached["cached"] is True
    assert cached["path"] == str(gif_frame)

    video_payload = run_ok(
        sandbox["env"], "frame", str(video), "--cache", str(sandbox["cache"])
    )
    video_frame = Path(video_payload["path"])
    assert video_frame.is_file()
    assert video_frame.name.endswith(".jpg")
    assert video_frame != gif_frame
    calls = [
        line.split("\t")
        for line in (sandbox["logs"] / "ffmpeg.log").read_text(
            encoding="utf-8"
        ).splitlines()
        if line.strip()
    ]
    assert len(calls) == 2
    assert "-frames:v" in calls[0]
    assert "1" in calls[0]


def test_frame_reuses_valid_cache_even_without_ffmpeg(sandbox) -> None:
    gif = sandbox["tmp"] / "cacheado.gif"
    gif.write_bytes(b"GIF89a")
    write_fake_ffmpeg(sandbox["bin"], sandbox["logs"] / "ffmpeg.log")
    first = run_ok(
        sandbox["env"], "frame", str(gif), "--cache", str(sandbox["cache"])
    )
    cached_path = Path(first["path"])
    assert cached_path.is_file()

    # Sin ffmpeg en PATH, el fotograma ya cacheado sigue siendo reutilizable:
    # una sincronización con KDE no debe fallar ni dejar el escritorio negro.
    (sandbox["bin"] / "ffmpeg").unlink()
    again = run_ok(
        sandbox["env"], "frame", str(gif), "--cache", str(sandbox["cache"])
    )
    assert again["cached"] is True
    assert again["path"] == str(cached_path)


def test_frame_reports_clear_errors_without_ffmpeg_or_on_failure(
    sandbox,
) -> None:
    gif = sandbox["tmp"] / "anim.gif"
    gif.write_bytes(b"GIF89a")
    no_tool = run_error(
        sandbox["env"], "frame", str(gif), "--cache", str(sandbox["cache"])
    )
    assert "ffmpeg" in no_tool["error"].lower()

    write_fake_ffmpeg(sandbox["bin"], sandbox["logs"] / "ffmpeg.log")
    env = dict(sandbox["env"])
    env["FAKE_FFMPEG_FAIL"] = "1"
    failed = run_error(env, "frame", str(gif), "--cache", str(sandbox["cache"]))
    assert "fotograma" in failed["error"].lower()
    assert not list((sandbox["cache"] / "wallpapers" / "frames").glob("*.png"))


def test_scan_includes_avif_and_m4v_matching_qml_kinds(sandbox) -> None:
    photo = sandbox["tmp"] / "foto.avif"
    photo.write_bytes(b"avif")
    clip = sandbox["tmp"] / "clip.m4v"
    clip.write_bytes(b"m4v")
    payload = run_ok(
        sandbox["env"],
        "scan",
        "--dir",
        str(sandbox["tmp"]),
        "--cache",
        str(sandbox["cache"]),
    )
    kinds = {Path(item["path"]).name: item["kind"] for item in payload["wallpapers"]}
    assert kinds == {"foto.avif": "image", "clip.m4v": "video"}
