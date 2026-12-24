"""Instalación de cava real en espacio de usuario y conservación del shim."""

from __future__ import annotations

import os
import shutil
import stat
import subprocess
from pathlib import Path

import pytest

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
USER_CAVA = REPOSITORY_ROOT / "packaging" / "user-cava.sh"
STEAMOS_RUNTIME = REPOSITORY_ROOT / "packaging" / "steamos-runtime.sh"
DOCS = REPOSITORY_ROOT / "docs" / "cava.md"
SYSTEM_CAVA = [Path("/usr/bin/cava"), Path("/usr/local/bin/cava")]


def _no_system_cava() -> bool:
    return not any(path.exists() for path in SYSTEM_CAVA)


def _write_executable(path: Path, content: str) -> None:
    path.write_text(content, encoding="utf-8")
    path.chmod(path.stat().st_mode | stat.S_IXUSR | stat.S_IXGRP | stat.S_IXOTH)


def _base_env(home: Path, path: str) -> dict[str, str]:
    return {
        "HOME": str(home),
        "PATH": path,
        "XDG_CACHE_HOME": str(home / ".cache"),
        "XDG_CONFIG_HOME": str(home / ".config"),
        "XDG_DATA_HOME": str(home / ".local" / "share"),
    }


def _run_script(script: str, env: dict[str, str], timeout: int = 60):
    bash = shutil.which("bash") or "/bin/bash"
    return subprocess.run(
        [bash, "-c", script],
        capture_output=True,
        text=True,
        env=env,
        timeout=timeout,
        check=False,
    )


def test_user_cava_script_exists_and_never_uses_privileges() -> None:
    assert USER_CAVA.is_file()
    assert os.access(USER_CAVA, os.X_OK)
    contents = USER_CAVA.read_text(encoding="utf-8")
    for token in (
        "pacman -Sp cava",
        "apt-get download cava",
        "dnf download",
        "CAPARAZON_CAVA_PREFIX",
        "cava.shim",
        "user_cava_install_from_root",
        "user_cava_real_present",
    ):
        assert token in contents, token
    assert "sudo" not in contents
    assert "systemctl" not in contents
    assert "steamos-readonly" not in contents


def test_steamos_runtime_detects_shim_and_reuses_user_cava() -> None:
    runtime = STEAMOS_RUNTIME.read_text(encoding="utf-8")
    bootstrap = (
        REPOSITORY_ROOT / "packaging" / "user-bootstrap.sh"
    ).read_text(encoding="utf-8")

    assert "user-cava.sh" in runtime
    assert "user_cava_real_present" in runtime
    assert "user_cava_install_from_root" in runtime
    assert "user-cava.sh" in bootstrap
    assert "user_cava_install" in bootstrap


def test_detection_distinguishes_shim_from_real_cava(tmp_path: Path) -> None:
    if not _no_system_cava():
        pytest.skip("el host ya tiene cava real en /usr")
    home = tmp_path / "home"
    bindir = home / ".local" / "bin"
    bindir.mkdir(parents=True)
    _write_executable(
        bindir / "cava",
        "#!/usr/bin/env python3\nprint('shim ascii')\n",
    )
    env = _base_env(home, f"{bindir}:/usr/bin:/bin")

    result = _run_script(
        f'source "{USER_CAVA}"; '
        "if user_cava_real_present; then echo REAL; else echo SHIM; fi",
        env,
    )
    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == "SHIM"

    real = home / ".local" / "opt" / "cava" / "bin" / "cava"
    real.parent.mkdir(parents=True)
    real.write_bytes(b"\x7fELF" + b"\0" * 32)
    real.chmod(0o755)
    result = _run_script(
        f'source "{USER_CAVA}"; '
        "if user_cava_real_present; then echo REAL; else echo SHIM; fi",
        env,
    )
    assert result.returncode == 0, result.stderr
    assert result.stdout.strip() == "REAL"


def test_install_from_root_backs_up_shim_and_writes_wrapper(tmp_path: Path) -> None:
    home = tmp_path / "home"
    bindir = home / ".local" / "bin"
    bindir.mkdir(parents=True)
    shim_text = "#!/usr/bin/env python3\nprint('shim ascii')\n"
    shim = bindir / "cava"
    _write_executable(shim, shim_text)

    root = tmp_path / "root"
    (root / "usr" / "bin").mkdir(parents=True)
    (root / "usr" / "lib").mkdir(parents=True)
    _write_executable(root / "usr" / "bin" / "cava", "#!/bin/sh\nexit 0\n")
    (root / "usr" / "lib" / "libiniparser.so.0").write_text("dummy\n", encoding="utf-8")
    env = _base_env(home, f"{bindir}:/usr/bin:/bin")

    result = _run_script(
        f'source "{USER_CAVA}"; '
        f'user_cava_install_from_root "{root}" "{home}/.local/opt/cava" "{bindir}"',
        env,
    )
    assert result.returncode == 0, result.stderr
    wrapper = (bindir / "cava").read_text(encoding="utf-8")
    assert wrapper.startswith("#!/bin/sh")
    assert "# caparazon-cava-wrapper" in wrapper
    assert "LD_LIBRARY_PATH" in wrapper
    assert (home / ".local" / "opt" / "cava" / "bin" / "cava").is_file()
    assert (home / ".local" / "opt" / "cava" / "lib" / "libiniparser.so.0").is_file()
    assert (bindir / "cava.shim").read_text(encoding="utf-8") == shim_text

    # Una segunda pasada no pisa el respaldo original.
    result = _run_script(
        f'source "{USER_CAVA}"; '
        f'user_cava_install_from_root "{root}" "{home}/.local/opt/cava" "{bindir}"',
        env,
    )
    assert result.returncode == 0, result.stderr
    assert (bindir / "cava.shim").read_text(encoding="utf-8") == shim_text


def test_failed_source_build_keeps_the_shim_intact(tmp_path: Path) -> None:
    if not _no_system_cava():
        pytest.skip("el host ya tiene cava real en /usr")
    home = tmp_path / "home"
    bindir = home / ".local" / "bin"
    bindir.mkdir(parents=True)
    shim_text = "#!/usr/bin/env python3\nprint('shim ascii')\n"
    _write_executable(bindir / "cava", shim_text)
    env = _base_env(home, str(bindir))

    result = _run_script(
        f'source "{USER_CAVA}"; CAPARAZON_CAVA_FORCE_SOURCE=1 user_cava_install',
        env,
    )
    assert result.returncode == 1
    assert "faltan dependencias" in result.stderr
    assert (bindir / "cava").read_text(encoding="utf-8") == shim_text
    assert not (bindir / "cava.shim").exists()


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
    reason="hace falta tar con zstd para construir el paquete de prueba",
)
def test_pacman_extraction_installs_real_cava_over_shim(tmp_path: Path) -> None:
    if not _no_system_cava():
        pytest.skip("el host ya tiene cava real en /usr")
    fixtures = tmp_path / "fixtures"
    fixtures.mkdir()
    _make_pkg(
        fixtures / "cava.pkg.tar.zst",
        {
            "usr/bin/cava": "#!/bin/sh\necho cava 1.0.0\n",
            "usr/lib/libiniparser.so.0": "dummy\n",
        },
    )
    fakebin = tmp_path / "fakebin"
    fakebin.mkdir()
    _write_executable(fakebin / "pacman", "#!/bin/sh\necho https://fake.invalid/cava.pkg.tar.zst\n")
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
    bindir = home / ".local" / "bin"
    bindir.mkdir(parents=True)
    shim_text = "#!/usr/bin/env python3\nprint('shim ascii')\n"
    _write_executable(bindir / "cava", shim_text)
    env = _base_env(home, f"{fakebin}:{bindir}:/usr/bin:/bin")

    result = _run_script(f'source "{USER_CAVA}"; user_cava_install', env)
    assert result.returncode == 0, result.stderr
    assert (home / ".local" / "opt" / "cava" / "bin" / "cava").is_file()
    assert (home / ".local" / "opt" / "cava" / "lib" / "libiniparser.so.0").is_file()
    assert (bindir / "cava.shim").read_text(encoding="utf-8") == shim_text
    assert "# caparazon-cava-wrapper" in (bindir / "cava").read_text(encoding="utf-8")
    assert "cava real" in result.stdout


def test_cava_guide_documents_install_and_verification() -> None:
    assert DOCS.is_file()
    text = DOCS.read_text(encoding="utf-8")
    lowered = text.lower()
    for token in (
        "user-cava.sh",
        "cava -p",
        "waves.json",
        ".local/opt/cava",
        "cava.shim",
        "requisitos",
        "límites",
    ):
        assert token in lowered, token
