"""Contrato del runtime de SteamOS en espacio de usuario."""

from __future__ import annotations

import os
import shutil
import stat
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
RUNTIME = REPOSITORY_ROOT / "packaging" / "steamos-runtime.sh"
BOOTSTRAP = REPOSITORY_ROOT / "packaging" / "user-bootstrap.sh"
INSTALLER = REPOSITORY_ROOT / "install.sh"
SHORTCUT_TEMPLATE = (
    REPOSITORY_ROOT / "integration" / "shortcuts" / "caparazon-menu.desktop.in"
)


def test_steamos_runtime_never_installs_system_packages() -> None:
    contents = RUNTIME.read_text(encoding="utf-8")
    assert "pacman -Sp" in contents
    assert "steamos-readonly disable" not in contents
    assert "pacman -S " not in contents
    assert "sudo" not in contents
    for package in (
        "quickshell",
        "matugen",
        "inotify-tools",
        "wl-clipboard",
        "go",
        "mpv",
        "cava",
        "papirus-icon-theme",
        "tela-circle-icon-theme-black",
    ):
        assert package in contents, package
    assert "QML_IMPORT_PATH" in contents
    assert "LD_LIBRARY_PATH" in contents


def test_user_bootstrap_uses_the_steamos_runtime() -> None:
    contents = BOOTSTRAP.read_text(encoding="utf-8")
    assert "steamos-runtime.sh" in contents
    assert "steamos_stage_runtime" in contents
    assert 'DISTRO_FAMILY:-unknown}" = "steamos"' in contents


def test_installer_resolves_quickshell_and_persists_the_plasma_path() -> None:
    template = SHORTCUT_TEMPLATE.read_text(encoding="utf-8")
    assert "Exec=@BIN_DIR@/caparazon-shell-ipc menu toggle" in template
    assert "@QUICKSHELL_BIN@" not in template
    assert "@SHELL_PATH@" not in template
    installer = INSTALLER.read_text(encoding="utf-8")
    assert "command -v quickshell" in installer
    assert "caparazon-shell-ipc" in installer
    assert "install_plasma_path" in installer
    assert "10-caparazon-path.sh" in installer
    assert "steamos-gaming-mode.desktop" in installer
    gaming = (
        REPOSITORY_ROOT
        / "integration"
        / "shortcuts"
        / "steamos-gaming-mode.desktop"
    )
    assert gaming.is_file()
    assert "steamosctl switch-to-game-mode" in gaming.read_text(encoding="utf-8")


def _write_executable(path: Path, content: str) -> None:
    path.write_text(content, encoding="utf-8")
    path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def _make_pkg(destination: Path, files: dict[str, str]) -> None:
    stage = destination.with_suffix("")
    for relative, content in files.items():
        path = stage / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        if relative.startswith("usr/bin/"):
            _write_executable(path, content)
        else:
            path.write_text(content, encoding="utf-8")
    subprocess.run(
        ["tar", "--zstd", "-cf", str(destination), "-C", str(stage), "usr"],
        check=True,
        capture_output=True,
    )
    shutil.rmtree(stage)


@pytest.mark.skipif(
    shutil.which("tar") is None or shutil.which("zstd") is None,
    reason="hace falta tar con zstd para construir los paquetes de prueba",
)
def test_steamos_stage_runtime_extracts_user_space_files(tmp_path: Path) -> None:
    fixtures = tmp_path / "fixtures"
    fixtures.mkdir()
    _make_pkg(
        fixtures / "quickshell.pkg.tar.zst",
        {
            "usr/bin/quickshell": "#!/bin/sh\necho Quickshell 0.3.0\n",
            "usr/lib/qt6/qml/Quickshell/qmldir": "module Quickshell\n",
            "usr/share/applications/org.quickshell.desktop": "[Desktop Entry]\n",
            "usr/share/icons/hicolor/scalable/apps/org.quickshell.svg": "<svg/>\n",
        },
    )
    _make_pkg(
        fixtures / "cpptrace.pkg.tar.zst",
        {"usr/lib/libcpptrace.so.1": "dummy\n"},
    )
    _make_pkg(
        fixtures / "libdwarf.pkg.tar.zst",
        {"usr/lib/libdwarf.so.2": "dummy\n"},
    )
    _make_pkg(
        fixtures / "matugen.pkg.tar.zst",
        {"usr/bin/matugen": "#!/bin/sh\necho 4.1.0\n"},
    )
    _make_pkg(
        fixtures / "inotify-tools.pkg.tar.zst",
        {
            "usr/bin/inotifywait": "#!/bin/sh\nexit 0\n",
            "usr/lib/libinotifytools.so.0": "dummy\n",
        },
    )
    _make_pkg(
        fixtures / "wl-clipboard.pkg.tar.zst",
        {
            "usr/bin/wl-paste": "#!/bin/sh\nexit 0\n",
            "usr/bin/wl-copy": "#!/bin/sh\nexit 0\n",
        },
    )
    _make_pkg(
        fixtures / "go.pkg.tar.zst",
        {"usr/bin/go": "#!/bin/sh\necho go version go1.22\n"},
    )
    mpv_bytes = b"#!/bin/sh\n# /usr/lib/libmujs.so\x00\nexit 0\n"
    stage = tmp_path / "mpv-stage"
    (stage / "usr/bin").mkdir(parents=True)
    (stage / "usr/lib").mkdir(parents=True)
    mpv_binary = stage / "usr/bin/mpv"
    mpv_binary.write_bytes(mpv_bytes)
    mpv_binary.chmod(0o755)
    (stage / "usr/lib/libmujs.so").write_text("dummy\n", encoding="utf-8")
    subprocess.run(
        [
            "tar",
            "--zstd",
            "-cf",
            str(fixtures / "mpv.pkg.tar.zst"),
            "-C",
            str(stage),
            "usr",
        ],
        check=True,
        capture_output=True,
    )
    _make_pkg(
        fixtures / "cava.pkg.tar.zst",
        {
            "usr/bin/cava": "#!/bin/sh\nexit 0\n",
            "usr/lib/libiniparser.so.0": "dummy\n",
        },
    )
    _make_pkg(
        fixtures / "papirus-icon-theme.pkg.tar.zst",
        {
            "usr/share/icons/Papirus/index.theme": "[Icon Theme]\n",
            "usr/share/icons/Papirus-Dark/index.theme": "[Icon Theme]\n",
        },
    )
    _make_pkg(
        fixtures / "tela-circle-icon-theme-black.pkg.tar.zst",
        {
            "usr/share/icons/Tela-circle-black-dark/index.theme":
                "[Icon Theme]\nName=Tela circle black dark\nInherits=hicolor,Adwaita,breeze\n",
            "usr/share/icons/Tela-circle-black/index.theme": "[Icon Theme]\n",
        },
    )

    fakebin = tmp_path / "fakebin"
    fakebin.mkdir()
    _write_executable(
        fakebin / "pacman",
        """#!/bin/sh
case "$2" in
  quickshell)
    printf '%s\\n' https://fake.invalid/quickshell.pkg.tar.zst \\
      https://fake.invalid/cpptrace.pkg.tar.zst \\
      https://fake.invalid/libdwarf.pkg.tar.zst ;;
  matugen) echo https://fake.invalid/matugen.pkg.tar.zst ;;
  inotify-tools) echo https://fake.invalid/inotify-tools.pkg.tar.zst ;;
  wl-clipboard) echo https://fake.invalid/wl-clipboard.pkg.tar.zst ;;
  go) echo https://fake.invalid/go.pkg.tar.zst ;;
  mpv) echo https://fake.invalid/mpv.pkg.tar.zst ;;
  cava) echo https://fake.invalid/cava.pkg.tar.zst ;;
  papirus-icon-theme)
    echo https://fake.invalid/papirus-icon-theme.pkg.tar.zst ;;
  tela-circle-icon-theme-black)
    echo https://fake.invalid/tela-circle-icon-theme-black.pkg.tar.zst ;;
  *) exit 1 ;;
esac
""",
    )
    _write_executable(
        fakebin / "curl",
        f"""#!/bin/sh
out=""
url=""
while [ "$#" -gt 0 ]; do
  case "$1" in
    -o) shift; out="$1" ;;
    http*) url="$1" ;;
  esac
  shift
done
[ -n "$out" ] && [ -n "$url" ] || exit 1
cp "{fixtures}/$(basename "$url")" "$out"
""",
    )

    home = tmp_path / "home"
    home.mkdir()
    env = {
        "HOME": str(home),
        "PATH": f"{fakebin}:/usr/bin:/bin",
        "XDG_DATA_HOME": str(home / ".local" / "share"),
        "XDG_CONFIG_HOME": str(home / ".config"),
    }
    result = subprocess.run(
        [
            "bash",
            "-c",
            f'source "{RUNTIME}"; steamos_stage_runtime',
        ],
        capture_output=True,
        text=True,
        env=env,
        timeout=120,
        check=False,
    )
    assert result.returncode == 0, result.stderr

    bin_dir = home / ".local" / "bin"
    runtime = home / ".local" / "opt" / "caparazon-steamos"
    assert (bin_dir / "quickshell").is_file()
    wrapper = (bin_dir / "quickshell").read_text(encoding="utf-8")
    assert "QML_IMPORT_PATH" in wrapper
    assert (runtime / "qml" / "Quickshell" / "qmldir").is_file()
    assert (runtime / "lib" / "libcpptrace.so.1").is_file()
    assert (runtime / "lib" / "libdwarf.so.2").is_file()
    assert (bin_dir / "matugen").is_file()
    assert (bin_dir / "inotifywait").is_file()
    assert (bin_dir / "wl-paste").is_file()
    assert (bin_dir / "wl-copy").is_file()
    assert (runtime / "bin" / "mpv").is_file()
    assert b"/usr/lib/libmujs.so\x00" not in (runtime / "bin" / "mpv").read_bytes()
    assert b"libmujs.so\x00" in (runtime / "bin" / "mpv").read_bytes()
    assert (bin_dir / "cava").read_text(encoding="utf-8").startswith("#!/bin/sh")
    assert (
        home / ".local" / "share" / "icons" / "Papirus-Dark" / "index.theme"
    ).is_file()
    tela_index = (
        home / ".local" / "share" / "icons" / "Tela-circle-black-dark" / "index.theme"
    )
    assert tela_index.is_file()
    assert "Inherits=Papirus-Dark,breeze-dark,hicolor,Adwaita,breeze" in tela_index.read_text(
        encoding="utf-8"
    )
    assert (
        home / ".local" / "share" / "applications" / "org.quickshell.desktop"
    ).is_file()
    assert (bin_dir / "go").is_file()
    go_version = subprocess.run(
        [str(bin_dir / "go"), "version"],
        capture_output=True,
        text=True,
        env=env,
        check=False,
    )
    assert go_version.returncode == 0, go_version.stderr
    assert "go version go1.22" in go_version.stdout
