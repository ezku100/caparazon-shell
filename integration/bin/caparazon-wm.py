#!/usr/bin/env python3
"""caparazon-wm — puente único de compositor para caparazon-shell.

Subcomandos estables (el QML sólo invoca estos):

  detect           imprime kwin | niri
  active-output    nombre de la pantalla activa
  primary-output   nombre de la pantalla principal
  monitors         JSON de salidas; --apply persiste los cambios
  workspaces       JSON de escritorios (shape del caché ezku-desktops)
  watch-workspaces una línea JSON por cambio, en bucle
  windows          JSON {appId, title, appIds}
  watch-windows    una línea JSON por cambio de ventana, en bucle
  window-action    ciclo del dock: enfoca / minimiza / restaura
  workspace-switch cambia al escritorio N (1-based)
  power-profile    perfil energético actual (JSON) y --set para aplicarlo
  brightness       brillo actual (JSON) y --set; servicio KDE o, sin él, panel
                   del portátil (logind) y monitores DDC/CI
  screen-lock      bloqueo automático de Plasma (JSON); --set on|off y
                   --timeout <minutos> para cambiarlo
  screenshot       captura de pantalla en ~/Pictures/Capturas (full|window|region)
  record           start|stop|pause|resume|status de GPU Screen Recorder
  open             abre un archivo local con la aplicación predeterminada
  icon-theme       tema de iconos actual (JSON) y --set para aplicarlo
  app-theme        tema de aplicaciones GTK/Qt en niri (JSON) y --set para aplicarlo
  cursor-theme     tema de cursor Xcursor actual (JSON) y --set para aplicarlo
  keyboard-layout  idioma de teclado actual (JSON) y --set para aplicarlo
  theme status     estado del tema automático publicado por accent-theme (JSON)
  kde-theme-sync   lleva a niri y a GTK los temas de iconos y cursor de KDE
  logout           cierra la sesión

Detección: NIRI_SOCKET → busctl org.kde.KWin → niri msg version → kwin.
"""

from __future__ import annotations

import hashlib
import importlib
import json
import os
import re
import shutil
import signal
import socket
import subprocess
import sys
import time
from dataclasses import dataclass
from dataclasses import replace
from datetime import datetime
from enum import StrEnum
from pathlib import Path
from typing import TYPE_CHECKING
from typing import Any
from typing import Final
from typing import Mapping
from typing import Protocol

if TYPE_CHECKING:
    from types import ModuleType

BUS_KWIN = "org.kde.KWin"


def run(cmd: list[str], *, timeout: float = 10.0) -> subprocess.CompletedProcess[str]:
    return subprocess.run(  # noqa: S603
        cmd,
        capture_output=True,
        text=True,
        timeout=timeout,
        check=False,
    )


def _discover_niri_socket() -> str:
    """El socket de niri cuando el entorno no lo trae.

    El servicio de la shell arranca al inicio de la sesión y a veces lo hace
    antes de que niri importe NIRI_SOCKET en el entorno del gestor de systemd.
    Sin esa variable el CLI se creería en KDE y devolvería el estado vacío:
    ni escritorios ni monitor principal. niri deja su socket en el runtime
    dir, así que se busca ahí. Poner la variable en os.environ hace que los
    subprocesos siguientes (niri msg ...) ya la hereden.
    """
    runtime = os.environ.get("XDG_RUNTIME_DIR") or f"/run/user/{os.getuid()}"
    try:
        candidates = sorted(
            Path(runtime).glob("niri.*.sock"),
            key=lambda path: path.stat().st_mtime,
            reverse=True,
        )
    except OSError:
        return ""
    for candidate in candidates:
        try:
            if not candidate.exists():
                continue
        except OSError:
            continue
        os.environ["NIRI_SOCKET"] = str(candidate)
        return str(candidate)
    return ""


def detect_compositor() -> str:
    if os.environ.get("NIRI_SOCKET"):
        return "niri"
    busctl = shutil.which("busctl")
    if busctl:
        probe = run(
            [
                busctl,
                "--user",
                "call",
                BUS_KWIN,
                "/KWin",
                BUS_KWIN,
                "activeOutputName",
            ],
            timeout=3.0,
        )
        if probe.returncode == 0:
            return "kwin"
    # Sin NIRI_SOCKET en el entorno: el servicio de la shell pudo arrancar
    # antes de que niri la importase. Se localiza el socket en el runtime
    # dir para no responder como si la sesión fuera de KDE.
    _discover_niri_socket()
    niri = shutil.which("niri")
    if niri:
        ver = run([niri, "msg", "version"], timeout=3.0)
        if ver.returncode == 0:
            return "niri"
    return "kwin"


def _parse_busctl_string(raw: str) -> str:
    match = re.search(r'"([^"]*)"', raw)
    return match.group(1) if match else ""


# --- pantallas ---------------------------------------------------------------


def active_output_kwin() -> str:
    busctl = shutil.which("busctl")
    if not busctl:
        return ""
    probe = run(
        [busctl, "--user", "call", BUS_KWIN, "/KWin", BUS_KWIN, "activeOutputName"]
    )
    return _parse_busctl_string(probe.stdout)


def active_output_niri() -> str:
    niri = shutil.which("niri")
    if not niri:
        return ""
    probe = run([niri, "msg", "--json", "focused-output"])
    if probe.returncode != 0:
        return ""
    try:
        data = json.loads(probe.stdout)
    except json.JSONDecodeError:
        return ""
    if isinstance(data, dict):
        return str(data.get("name") or "")
    return ""


def primary_output_kwin() -> str:
    """Principal = menor prioridad (>0) entre salidas activas (igual que ShellLayout)."""
    kscreen = shutil.which("kscreen-doctor")
    if not kscreen:
        return active_output_kwin()
    probe = run([kscreen, "--json", "-o"])
    raw = probe.stdout
    start = raw.find("{")
    end = raw.rfind("}")
    if start < 0 or end <= start:
        return active_output_kwin()
    try:
        doc = json.loads(raw[start : end + 1])
    except json.JSONDecodeError:
        return active_output_kwin()
    outs = doc.get("outputs") if isinstance(doc, dict) else None
    if not isinstance(outs, list):
        return active_output_kwin()
    best: dict[str, Any] | None = None
    for out in outs:
        if not isinstance(out, dict) or not out.get("name"):
            continue
        if out.get("enabled") is False or out.get("connected") is False:
            continue
        priority = out.get("priority")
        if not isinstance(priority, (int, float)) or priority <= 0:
            continue
        if best is None or priority < float(best["priority"]):
            best = {"name": str(out["name"]), "priority": float(priority)}
    if best:
        return str(best["name"])
    return active_output_kwin()


def _niri_outputs_map(raw: str) -> dict[str, Any]:
    """`niri msg --json outputs` imprime HashMap<String, Output> (no lista)."""
    try:
        data = json.loads(raw)
    except json.JSONDecodeError:
        return {}
    if isinstance(data, dict):
        # Puede venir envuelto {"Outputs": {...}} por si cambia el CLI.
        if "Outputs" in data and isinstance(data["Outputs"], dict):
            return data["Outputs"]
        return data
    if isinstance(data, list):
        # Compat defensivo si alguna versión imprimiera lista.
        out: dict[str, Any] = {}
        for item in data:
            if isinstance(item, dict) and item.get("name"):
                out[str(item["name"])] = item
        return out
    return {}


def _niri_output_enabled(info: Any) -> bool:
    if not isinstance(info, dict):
        return False
    if info.get("enabled") is False:
        return False
    # Output real: current_mode None ⇒ deshabilitada.
    if "current_mode" in info and info["current_mode"] is None:
        return False
    return True


def _as_float(value: Any) -> float:
    """Convierte coordenadas JSON a float; valores ausentes cuentan como cero."""
    try:
        return float(value)
    except (TypeError, ValueError):
        return 0.0


def mode_label(width: Any, height: Any, refresh_mhz: Any) -> str:
    """Etiqueta KDL con la tasa en milihz convertida a tres decimales."""
    return f"{width}x{height}@{_as_float(refresh_mhz) / 1000:.3f}"


def normalize_transform(value: str) -> str:
    """Canonicaliza la transformación de niri a minúsculas con guion."""
    text = value.strip().lower().replace(" ", "").replace("_", "-")
    aliases = {
        "flipped90": "flipped-90",
        "flipped180": "flipped-180",
        "flipped270": "flipped-270",
    }
    return aliases.get(text, text)


def _niri_output_position(info: Any) -> tuple[float, float]:
    """Posición lógica de una salida, con fallback al JSON antiguo."""
    if not isinstance(info, dict):
        return 0.0, 0.0
    logical = info.get("logical")
    if isinstance(logical, dict):
        return (
            _as_float(logical.get("x", info.get("x", 0))),
            _as_float(logical.get("y", info.get("y", 0))),
        )
    return _as_float(info.get("x", 0)), _as_float(info.get("y", 0))


def primary_output_niri_fallback(outs: dict[str, Any]) -> str:
    """Salida habilitada superior izquierda cuando no hay principal configurable."""
    candidates: list[tuple[float, float, str]] = []
    for name, info in outs.items():
        if not _niri_output_enabled(info):
            continue
        x, y = _niri_output_position(info)
        candidates.append((x, y, str(name)))
    if not candidates:
        for name, info in outs.items():
            if _niri_output_enabled(info):
                return str(name)
        return ""
    candidates.sort()
    return candidates[0][2]


def primary_output_niri() -> str:
    """Respeta el principal configurado; si no aplica, usa el superior izquierdo."""
    niri = shutil.which("niri")
    if not niri:
        return ""
    probe = run([niri, "msg", "--json", "outputs"])
    if probe.returncode != 0:
        return ""
    outs = _niri_outputs_map(probe.stdout)
    configured = configured_primary_output(outs)
    if configured and configured in outs and _niri_output_enabled(outs[configured]):
        return configured
    return primary_output_niri_fallback(outs)


def niri_event_affects_workspaces(line: str) -> bool:
    keys = (
        "WorkspacesChanged",
        "WorkspaceActivated",
        "WindowsChanged",
        "WindowFocusChanged",
        "FocusedOutputsChanged",
    )
    return any(f'"{key}"' in line for key in keys)


def niri_event_affects_windows(line: str) -> bool:
    keys = (
        "WindowsChanged",
        "WindowOpenedOrChanged",
        "WindowClosed",
        "WindowFocusChanged",
        "WorkspaceActivated",
    )
    return any(f'"{key}"' in line for key in keys)


# --- escritorios -------------------------------------------------------------


def workspaces_state_kwin() -> dict[str, Any]:
    busctl = shutil.which("busctl")
    state: dict[str, Any] = {
        "current": "",
        "desktops": [],
        "occupied": [],
        "perOutput": {},
        "focusedScreen": "",
        "occupiedPerOutput": {},
        "perOutputDesktops": {},
    }
    if not busctl:
        return state
    desks = run(
        [
            busctl,
            "--user",
            "--json=short",
            "call",
            BUS_KWIN,
            "/VirtualDesktopManager",
            "org.freedesktop.DBus.Properties",
            "Get",
            "ss",
            "org.kde.KWin.VirtualDesktopManager",
            "desktops",
        ]
    )
    current = run(
        [
            busctl,
            "--user",
            "--json=short",
            "call",
            BUS_KWIN,
            "/VirtualDesktopManager",
            "org.freedesktop.DBus.Properties",
            "Get",
            "ss",
            "org.kde.KWin.VirtualDesktopManager",
            "current",
        ]
    )
    # busctl --json=short: {"type":"v","data":[{"type":"…","data":<valor>}]}
    try:
        rows = json.loads(desks.stdout)["data"][0]["data"]
        state["desktops"] = [
            {"pos": e[0], "id": e[1], "name": e[2]} for e in rows
        ]
    except (json.JSONDecodeError, AttributeError, TypeError, IndexError, KeyError):
        pass
    try:
        state["current"] = json.loads(current.stdout)["data"][0]["data"]
    except (json.JSONDecodeError, AttributeError, TypeError, IndexError, KeyError):
        pass
    return state


def workspaces_state_niri() -> dict[str, Any]:
    """Shape del caché ezku-desktops a partir de niri msg.

    - current: workspace con is_focused (uno solo en toda la sesión).
    - occupied: ids de workspace con al menos una ventana (windows.workspace_id).
    - perOutput / occupiedPerOutput: por nombre de output del workspace.
    niri no trae window_count; se deriva de la lista de ventanas.
    """
    niri = shutil.which("niri")
    state: dict[str, Any] = {
        "current": "",
        "desktops": [],
        "occupied": [],
        "perOutput": {},
        "focusedScreen": "",
        "occupiedPerOutput": {},
        "perOutputDesktops": {},
    }
    if not niri:
        return state
    wsc = run([niri, "msg", "--json", "workspaces"])
    wins = run([niri, "msg", "--json", "windows"])
    try:
        workspaces = json.loads(wsc.stdout)
    except json.JSONDecodeError:
        workspaces = []
    try:
        windows = json.loads(wins.stdout)
    except json.JSONDecodeError:
        windows = []
    if not isinstance(workspaces, list):
        # Por si el CLI envuelve {"Workspaces": [...]}
        if isinstance(workspaces, dict) and isinstance(
            workspaces.get("Workspaces"), list
        ):
            workspaces = workspaces["Workspaces"]
        else:
            return state

    occupied_idx: set[int] = set()
    if isinstance(windows, list):
        for w in windows:
            if not isinstance(w, dict):
                continue
            wid = w.get("workspace_id")
            if isinstance(wid, int):
                occupied_idx.add(wid)

    focused_output = ""
    for i, ws in enumerate(workspaces):
        if not isinstance(ws, dict):
            continue
        ws_id = ws.get("id", ws.get("idx", i + 1))
        idx = ws.get("idx", i + 1)
        name = ws.get("name") or str(idx)
        output = str(ws.get("output") or "")
        state["desktops"].append(
            {"pos": i, "id": str(ws_id), "name": str(name)}
        )
        if ws.get("is_focused"):
            state["current"] = str(ws_id)
            focused_output = output
        elif not state["current"] and ws.get("is_active") and not focused_output:
            # Respaldo: sin is_focused, la activa del primer output.
            state["current"] = str(ws_id)
            if output:
                focused_output = output
        occupied = isinstance(ws_id, int) and ws_id in occupied_idx
        # También cuenta active_window_id si existe.
        if ws.get("active_window_id") is not None:
            occupied = True
        if occupied:
            state["occupied"].append(str(ws_id))
        if output:
            if ws.get("is_active"):
                state["perOutput"][output] = str(ws_id)
            if occupied:
                state["occupiedPerOutput"].setdefault(output, []).append(
                    str(ws_id)
                )
            state["perOutputDesktops"].setdefault(output, []).append(
                {
                    "pos": int(idx) - 1,
                    "id": str(ws_id),
                    "name": str(name),
                    "idx": int(idx),
                    "active": bool(ws.get("is_active")),
                    "occupied": bool(occupied),
                }
            )
    for desks in state["perOutputDesktops"].values():
        desks.sort(key=lambda d: d["idx"])
    state["focusedScreen"] = focused_output
    return state


def workspaces_state() -> dict[str, Any]:
    if detect_compositor() == "niri":
        return workspaces_state_niri()
    return workspaces_state_kwin()


def print_workspaces() -> int:
    json.dump(workspaces_state(), sys.stdout, ensure_ascii=False)
    sys.stdout.write("\n")
    return 0


def watch_workspaces() -> int:
    """Emite una línea JSON por evento de cambio hasta SIGTERM."""
    comp = detect_compositor()
    if comp == "niri":
        niri = shutil.which("niri")
        if not niri:
            return 1
        proc = subprocess.Popen(  # noqa: S603
            [niri, "msg", "--json", "event-stream"],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
        )
        assert proc.stdout is not None
        try:
            for line in proc.stdout:
                if niri_event_affects_workspaces(line):
                    print(json.dumps(workspaces_state_niri()), flush=True)
        finally:
            proc.terminate()
        return 0

    # kwin: dbus-monitor como antes en WorkspacesService
    monitor = shutil.which("dbus-monitor")
    if not monitor:
        return 1
    proc = subprocess.Popen(  # noqa: S603
        [
            monitor,
            "--session",
            "type='signal',interface='org.kde.KWin.VirtualDesktopManager'",
        ],
        stdout=subprocess.PIPE,
        stderr=subprocess.DEVNULL,
        text=True,
    )
    assert proc.stdout is not None
    try:
        for _line in proc.stdout:
            print(json.dumps(workspaces_state_kwin()), flush=True)
    finally:
        proc.terminate()
    return 0


# --- ventanas ----------------------------------------------------------------


def windows_cache_path() -> Path:
    return Path(os.path.expanduser("~/.cache/ezku-desktops.json")).resolve()


def windows_cache_signature(path: Path | None = None) -> str:
    target = path if path is not None else windows_cache_path()
    try:
        return hashlib.sha256(target.read_bytes()).hexdigest()
    except OSError:
        return ""


def current_boot_id() -> str:
    """Identificador del arranque actual.

    El caché vive en ~/.cache y sobrevive al reinicio. Sin esta marca, la
    primera lectura tras arrancar devolvería las ventanas de la sesión
    anterior y el dock las mostraría hasta que se abriera otra app.
    """
    try:
        return Path("/proc/sys/kernel/random/boot_id").read_text(
            encoding="utf-8"
        ).strip()
    except OSError:
        return ""


def boot_time() -> float:
    """Segundos epoch del arranque según /proc/stat (0 si no se sabe)."""
    try:
        lines = Path("/proc/stat").read_text(encoding="utf-8").splitlines()
    except OSError:
        return 0.0
    for line in lines:
        if line.startswith("btime "):
            try:
                return float(line.split()[1])
            except (IndexError, ValueError):
                return 0.0
    return 0.0


def windows_cache_is_current(data: Mapping[str, Any]) -> bool:
    """El caché pertenece a este arranque (o no se puede saber)."""
    boot_id = current_boot_id()
    cached = str(data.get("bootId") or "")
    if boot_id and cached:
        return cached == boot_id
    # Caché de un demonio anterior, sin marca de arranque: se compara la
    # fecha del archivo con la del arranque. Así una actualización con el
    # demonio viejo en marcha no deja el dock vacío, y tras reiniciar el
    # archivo viejo se descarta igualmente.
    started = boot_time()
    if started <= 0.0:
        return True
    try:
        return windows_cache_path().stat().st_mtime >= started
    except OSError:
        return False


def windows_state_kwin() -> dict[str, Any]:
    """Lee el estado que el bridge KWin publica en el caché del compositor."""
    app_id = ""
    title = ""
    app_ids: list[str] = []
    fullscreen = False
    try:
        with open(windows_cache_path(), encoding="utf-8") as fh:
            data = json.load(fh)
        if not windows_cache_is_current(data):
            # Todavía no publicó nada en este arranque: no hay ventanas que
            # mostrar. El puente reintenta y el watcher avisará del cambio.
            return {"appId": "", "title": "", "appIds": [],
                    "fullscreen": False}
        fullscreen = data.get("fullscreen") is True
        active = data.get("active") or {}
        if isinstance(active, dict):
            app_id = str(active.get("class") or "")
            title = str(active.get("caption") or "")
        windows = data.get("windows") or []
        if isinstance(windows, list):
            for w in windows:
                if isinstance(w, dict):
                    cid = str(w.get("class") or w.get("appId") or "")
                elif isinstance(w, str):
                    cid = w
                else:
                    continue
                # Sin deduplicar: el dock cuenta ventanas, no apps distintas.
                if cid:
                    app_ids.append(cid)
    except (OSError, ValueError):
        fullscreen = False
    return {"appId": app_id, "title": title, "appIds": app_ids,
            "fullscreen": fullscreen}


def windows_state_niri() -> dict[str, Any]:
    niri = shutil.which("niri")
    if not niri:
        return {"appId": "", "title": "", "appIds": []}
    focused = run([niri, "msg", "--json", "focused-window"])
    wins = run([niri, "msg", "--json", "windows"])
    app_id = ""
    title = ""
    try:
        data = json.loads(focused.stdout)
        if isinstance(data, dict):
            app_id = str(data.get("app_id") or "")
            title = str(data.get("title") or "")
    except json.JSONDecodeError:
        pass
    app_ids: list[str] = []
    fullscreen = False
    try:
        rows = json.loads(wins.stdout)
        if isinstance(rows, list):
            for w in rows:
                if not isinstance(w, dict):
                    continue
                cid = str(w.get("app_id") or "")
                if w.get("is_fullscreen") is True:
                    fullscreen = True
                # Sin deduplicar: el dock cuenta ventanas, no apps distintas.
                if cid:
                    app_ids.append(cid)
    except json.JSONDecodeError:
        pass
    return {"appId": app_id, "title": title, "appIds": app_ids,
            "fullscreen": fullscreen}


def windows_state() -> dict[str, Any]:
    if detect_compositor() == "niri":
        return windows_state_niri()
    return windows_state_kwin()


def print_windows() -> int:
    json.dump(windows_state(), sys.stdout, ensure_ascii=False)
    sys.stdout.write("\n")
    return 0


def watch_windows() -> int:
    comp = detect_compositor()
    if comp == "niri":
        niri = shutil.which("niri")
        if not niri:
            return 1
        proc = subprocess.Popen(  # noqa: S603
            [niri, "msg", "--json", "event-stream"],
            stdout=subprocess.PIPE,
            stderr=subprocess.DEVNULL,
            text=True,
        )
        assert proc.stdout is not None
        try:
            for line in proc.stdout:
                if niri_event_affects_windows(line):
                    print(json.dumps(windows_state_niri()), flush=True)
        finally:
            proc.terminate()
        return 0

    # kwin: el bridge escribe el caché; el journal ya no publica ventanas.
    cache = windows_cache_path()
    last_signature = ""
    while True:
        signature = windows_cache_signature(cache)
        if signature != last_signature:
            last_signature = signature
            state = windows_state_kwin() if signature else {
                "appId": "",
                "title": "",
                "appIds": [],
            }
            print(json.dumps(state), flush=True)
        time.sleep(0.25)


# --- acción del dock ---------------------------------------------------------


def _shell_root_candidates() -> list[Path]:
    """Carpetas donde puede vivir la shell activa.

    El CLI se instala copiado en ~/.local/bin, así que no se puede deducir la
    shell desde __file__. caparazon-shell-path conoce la unit viva; el resto
    son respaldos.
    """
    roots: list[Path] = []
    env_root = os.environ.get("CAPARAZON_SHELL_DIR")
    if env_root:
        roots.append(Path(env_root))
    helper = shutil.which("caparazon-shell-path")
    if helper is not None:
        probe = run([helper])
        value = (probe.stdout or "").strip()
        if probe.returncode == 0 and value:
            roots.append(Path(value))
    config_home = os.environ.get("XDG_CONFIG_HOME")
    base = Path(config_home) if config_home else Path.home() / ".config"
    roots.append(base / "quickshell" / "caparazon")
    return roots


def _kwin_window_action_script() -> Path | None:
    repo_root = Path(__file__).resolve().parent.parent.parent
    candidates = [repo_root / "modules" / "bar" / "KWinWindowAction.js"]
    for root in _shell_root_candidates():
        candidates.append(root / "modules" / "bar" / "KWinWindowAction.js")
    candidates.append(
        Path.home()
        / ".local"
        / "share"
        / "caparazon-shell"
        / "modules"
        / "bar"
        / "KWinWindowAction.js"
    )
    for path in candidates:
        if path.is_file():
            return path
    return None


def window_action_kwin(active: str, candidates: list[str]) -> int:
    """Camino histórico: plantilla KWinWindowAction.js + gdbus Scripting."""
    script = _kwin_window_action_script()
    if script is None:
        sys.stderr.write("caparazon-wm: no encuentro KWinWindowAction.js\n")
        return 1

    target = "|".join(candidates)
    # Sanidad idéntica al bash original del Dock.
    if target and not re.fullmatch(r"[A-Za-z0-9._|-]*", target):
        return 1
    if active and not re.fullmatch(r"[A-Za-z0-9._-]*", active):
        active = ""

    tmp = os.path.join(
        os.environ.get("XDG_RUNTIME_DIR", "/tmp"),
        f"caparazon-window-action-{os.getpid()}.js",
    )
    try:
        with open(script, encoding="utf-8") as fh:
            content = fh.read()
        content = content.replace("__TARGET__", target).replace(
            "__ACTIVE__", active
        )
        with open(tmp, "w", encoding="utf-8") as fh:
            fh.write(content)
        gdbus = shutil.which("gdbus")
        if not gdbus:
            return 1
        for method, args in (
            (
                "unloadScript",
                ["caparazon-window-action"],
            ),
            ("loadScript", [tmp, "caparazon-window-action"]),
            ("start", []),
        ):
            cmd = [
                gdbus,
                "call",
                "--session",
                "--dest",
                BUS_KWIN,
                "--object-path",
                "/Scripting",
                "--method",
                f"org.kde.kwin.Scripting.{method}",
                *args,
            ]
            run(cmd)
    finally:
        try:
            os.unlink(tmp)
        except OSError:
            pass
    return 0


def window_action_niri(active: str, candidates: list[str]) -> int:
    """Enfoca la siguiente ventana de la app.

    Con varias ventanas de la misma app, cada clic en el dock pasa el foco a la
    siguiente (en el orden de ``niri msg windows``) y vuelve a la primera al
    llegar al final. Con una sola ventana ya enfocada no hace nada: niri no
    expone minimize en su CLI.
    """
    niri = shutil.which("niri")
    if not niri:
        return 1
    wins = run([niri, "msg", "--json", "windows"])
    try:
        rows = json.loads(wins.stdout)
    except json.JSONDecodeError:
        return 1
    if not isinstance(rows, list):
        return 1

    def matches(w: dict[str, Any]) -> bool:
        app = str(w.get("app_id") or "")
        return app in candidates if candidates else False

    matched = [w for w in rows if isinstance(w, dict) and matches(w)]
    if not matched and active:
        matched = [
            w
            for w in rows
            if isinstance(w, dict) and str(w.get("app_id") or "") == active
        ]
    if not matched:
        return 0

    focused = next(
        (i for i, w in enumerate(matched) if w.get("is_focused")),
        -1,
    )
    if focused >= 0:
        # niri no puede minimizar: con una sola ventana no hay nada que hacer.
        if len(matched) == 1:
            return 0
        # Varias ventanas de la misma app: el clic pasa a la siguiente.
        target = matched[(focused + 1) % len(matched)]
    else:
        target = matched[0]

    wid = target.get("id")
    if wid is None:
        return 1
    action = run([niri, "msg", "action", "focus-window", "--id", str(wid)])
    return action.returncode


def window_action(active: str, candidates: list[str]) -> int:
    if detect_compositor() == "niri":
        return window_action_niri(active, candidates)
    return window_action_kwin(active, candidates)


# --- sesión ------------------------------------------------------------------


def qdbus_tool() -> str | None:
    """Ruta del qdbus de Qt 6, o None si no está.

    El nombre depende de la distro: `qdbus6` en Debian y Arch, `qdbus-qt6`
    en Fedora. Si están los dos, manda `qdbus6`.
    """
    return shutil.which("qdbus6") or shutil.which("qdbus-qt6")


def workspace_switch(index: int) -> int:
    """Cambia al escritorio N (1-based, como el pos+1 del pager)."""
    if index < 1:
        return 1
    if detect_compositor() == "niri":
        niri = shutil.which("niri")
        if not niri:
            return 1
        return run([niri, "msg", "action", "focus-workspace", str(index)]).returncode
    qdbus = qdbus_tool()
    if not qdbus:
        return 1
    return run(
        [
            qdbus,
            "org.kde.KWin",
            "/KWin",
            "org.kde.KWin.setCurrentDesktop",
            str(index),
        ]
    ).returncode


def logout() -> int:
    if detect_compositor() == "niri":
        niri = shutil.which("niri")
        if not niri:
            return 1
        return run([niri, "msg", "action", "quit"]).returncode
    qdbus = qdbus_tool()
    if not qdbus:
        return 1
    return run(
        [qdbus, "org.kde.Shutdown", "/Shutdown", "org.kde.Shutdown.logout"]
    ).returncode


# --- power-profile ------------------------------------------------------------


class PowerProfileBackend(StrEnum):
    """Motor que responde del perfil energético de la sesión."""

    SOLID = "solid"
    PPD = "ppd"
    NONE = "none"


@dataclass(frozen=True, slots=True)
class PowerProfileState:
    """Perfil energético activo y los perfiles que el motor ofrece."""

    profile: str | None
    choices: tuple[str, ...]
    backend: PowerProfileBackend

    def to_json(self) -> str:
        return json.dumps(
            {
                "profile": self.profile,
                "choices": list(self.choices),
                "backend": self.backend.value,
            }
        )


class PowerProfileProvider(Protocol):
    """Motor de perfiles energéticos consultable y aplicable."""

    backend: PowerProfileBackend

    def available(self) -> bool:
        """Si el motor está presente en el sistema."""
        ...

    def read(self) -> tuple[str | None, tuple[str, ...]]:
        """Perfil activo y lista de perfiles disponibles."""
        ...

    def apply(self, profile: str) -> bool:
        """Aplica un perfil; False si el motor lo rechaza."""
        ...


_PPD_PROFILE_LINE = re.compile(r"^\s*(?:\*\s*)?(?P<name>[A-Za-z0-9_-]+):\s*$")


def _ppd_choices(raw: str) -> tuple[str, ...]:
    """Nombres de perfil de `powerprofilesctl list`.

    La salida real indenta cada nombre y marca el activo con '*'; los
    detalles del perfil son líneas con contenido tras los dos puntos.
    """
    choices: list[str] = []
    for line in raw.splitlines():
        match = _PPD_PROFILE_LINE.match(line)
        if match is not None:
            choices.append(match.group("name"))
    return tuple(choices)


class PpdPowerProfile:
    """Backend sobre power-profiles-daemon (servicio D-Bus del sistema)."""

    backend = PowerProfileBackend.PPD

    def available(self) -> bool:
        return shutil.which("powerprofilesctl") is not None

    def read(self) -> tuple[str | None, tuple[str, ...]]:
        tool = shutil.which("powerprofilesctl")
        if tool is None:
            return (None, ())
        listing = run([tool, "list"])
        choices = _ppd_choices(listing.stdout)
        active = run([tool, "get"])
        profile = active.stdout.strip() if active.returncode == 0 else ""
        return (profile or None, choices)

    def apply(self, profile: str) -> bool:
        tool = shutil.which("powerprofilesctl")
        if tool is None:
            return False
        return run([tool, "set", profile]).returncode == 0


class SolidPowerProfile:
    """Backend sobre el servicio D-Bus de KDE Solid (PowerProfile)."""

    backend = PowerProfileBackend.SOLID

    SERVICE = "org.kde.Solid.PowerManagement"
    OBJECT = "/org/kde/Solid/PowerManagement/Actions/PowerProfile"
    INTERFACE = "org.kde.Solid.PowerManagement.Actions.PowerProfile"

    def available(self) -> bool:
        return qdbus_tool() is not None

    def _call(
        self,
        method: str,
        *args: str,
    ) -> subprocess.CompletedProcess[str] | None:
        tool = qdbus_tool()
        if tool is None:
            return None
        return run(
            [tool, self.SERVICE, self.OBJECT, f"{self.INTERFACE}.{method}", *args],
        )

    def read(self) -> tuple[str | None, tuple[str, ...]]:
        choices: tuple[str, ...] = ()
        listed = self._call("profileChoices")
        if listed is not None and listed.returncode == 0:
            choices = tuple(
                line.strip() for line in listed.stdout.splitlines() if line.strip()
            )
        current = self._call("currentProfile")
        profile = ""
        if current is not None and current.returncode == 0:
            profile = current.stdout.strip()
        return (profile or None, choices)

    def apply(self, profile: str) -> bool:
        result = self._call("setProfile", profile)
        return result is not None and result.returncode == 0


POWER_PROFILE_ORDER: Final[dict[str, tuple[PowerProfileBackend, ...]]] = {
    "kwin": (PowerProfileBackend.SOLID, PowerProfileBackend.PPD),
    "niri": (PowerProfileBackend.PPD, PowerProfileBackend.SOLID),
}
DEFAULT_POWER_PROFILE_ORDER: Final[tuple[PowerProfileBackend, ...]] = (
    PowerProfileBackend.PPD,
    PowerProfileBackend.SOLID,
)


def power_profile_provider(compositor: str) -> PowerProfileProvider | None:
    """Primer motor disponible que además sabe listar sus perfiles.

    Tener el binario no basta: al iniciar la sesión de Plasma la shell
    arranca antes de que PowerDevil registre org.kde.Solid.PowerManagement,
    mientras que power-profiles-daemon ya responde. Si el backend preferido
    no puede leer sus perfiles se prueba el siguiente, en vez de devolver un
    estado vacío que deja el chip del perfil muerto hasta reiniciar la shell.
    """
    providers: dict[PowerProfileBackend, PowerProfileProvider] = {
        PowerProfileBackend.SOLID: SolidPowerProfile(),
        PowerProfileBackend.PPD: PpdPowerProfile(),
    }
    order = POWER_PROFILE_ORDER.get(compositor, DEFAULT_POWER_PROFILE_ORDER)
    for backend in order:
        provider = providers[backend]
        if not provider.available():
            continue
        _, choices = provider.read()
        if choices:
            return provider
    return None


def power_profile_state() -> PowerProfileState:
    """Estado del perfil energético para el JSON del subcomando."""
    provider = power_profile_provider(detect_compositor())
    if provider is None:
        return PowerProfileState(
            profile=None,
            choices=(),
            backend=PowerProfileBackend.NONE,
        )
    profile, choices = provider.read()
    return PowerProfileState(
        profile=profile,
        choices=choices,
        backend=provider.backend,
    )


def power_profile_apply(profile: str) -> int:
    """Aplica un perfil energético; 1 con mensaje si no se pudo."""
    provider = power_profile_provider(detect_compositor())
    if provider is None:
        sys.stderr.write(
            "power-profile: no hay backend de perfil energético disponible\n",
        )
        return 1
    _, choices = provider.read()
    if not choices:
        sys.stderr.write("power-profile: no se pudo leer la lista de perfiles\n")
        return 1
    if profile not in choices:
        sys.stderr.write(
            f"power-profile: perfil desconocido: {profile} "
            f"(disponibles: {', '.join(choices)})\n",
        )
        return 1
    if not provider.apply(profile):
        sys.stderr.write(f"power-profile: no se pudo aplicar el perfil: {profile}\n")
        return 1
    return 0


# --- brillo -------------------------------------------------------------------


DDC_BRIGHTNESS_VCP: Final[str] = "10"
_DDC_DISPLAY_HEADER = re.compile(r"^\s*Display\s+\d+\s*$")
_DDC_INVALID_HEADER = re.compile(r"^\s*Invalid display\s*$")
_DDC_BUS = re.compile(r"^\s*I2C bus:\s*(\S+)")
_DDC_CONNECTOR = re.compile(r"^\s*DRM connector:\s*(\S+)")
_DDC_MODEL = re.compile(r"^\s*Model:\s*(.+?)\s*$")
_DDC_BRIGHTNESS = re.compile(
    r"current value\s*=\s*(\d+)\s*,\s*max value\s*=\s*(\d+)"
)


@dataclass(frozen=True, slots=True)
class BrightnessDisplay:
    """Monitor DDC/CI válido y su bus I2C."""

    bus: str
    connector: str

    @property
    def bus_number(self) -> str:
        name = Path(self.bus).name
        return name.removeprefix("i2c-") if name.startswith("i2c-") else name

    @property
    def label(self) -> str:
        return self.connector or self.bus


@dataclass(frozen=True, slots=True)
class BrightnessState:
    """Estado del brillo de la pantalla integrada o del monitor externo."""

    available: bool
    value: int | None
    max_value: int | None
    percent: int | None
    display: str
    backend: str
    error: str | None
    display_id: str = ""
    displays: tuple[dict[str, Any], ...] = ()

    def to_json(self) -> str:
        return json.dumps(
            {
                "available": self.available,
                "value": self.value,
                "max": self.max_value,
                "percent": self.percent,
                "display": self.display,
                "backend": self.backend,
                "error": self.error,
                "id": self.display_id,
                "displays": list(self.displays),
            }
        )


def _brightness_unavailable(
    error: str,
    display: str = "",
    backend: str = "ddcutil",
) -> BrightnessState:
    return BrightnessState(
        available=False,
        value=None,
        max_value=None,
        percent=None,
        display=display,
        backend=backend,
        error=error,
    )


def _ddc_displays(raw: str) -> list[BrightnessDisplay]:
    """Primer bloque de `ddcutil detect` con bus y sin marca de inválido."""
    blocks: list[dict[str, Any]] = []
    current: dict[str, Any] | None = None

    def flush() -> None:
        if current is None:
            return
        if current.get("bus") and not current.get("invalid"):
            blocks.append(current)

    for line in raw.splitlines():
        if _DDC_DISPLAY_HEADER.match(line) or _DDC_INVALID_HEADER.match(line):
            flush()
            current = {
                "bus": "",
                "connector": "",
                "invalid": bool(_DDC_INVALID_HEADER.match(line)),
            }
            continue
        if current is None:
            continue
        if "does not support DDC/CI" in line:
            current["invalid"] = True
            continue
        match = _DDC_BUS.match(line)
        if match is not None:
            current["bus"] = match.group(1)
            continue
        match = _DDC_CONNECTOR.match(line)
        if match is not None:
            current["connector"] = match.group(1)
            continue
        match = _DDC_MODEL.match(line)
        if match is not None and not current.get("connector"):
            current["connector"] = match.group(1).strip()
    flush()

    displays: list[BrightnessDisplay] = []
    for block in blocks:
        displays.append(
            BrightnessDisplay(
                bus=str(block["bus"]),
                connector=str(block["connector"]),
            )
        )
    return displays


def _first_ddc_display(tool: str) -> BrightnessDisplay | None:
    probe = run([tool, "detect"])
    if probe.returncode != 0:
        return None
    displays = _ddc_displays(probe.stdout)
    return displays[0] if displays else None


def _ddc_read_brightness(
    tool: str,
    display: BrightnessDisplay,
) -> tuple[int, int] | None:
    probe = run(
        [tool, "--bus", display.bus_number, "getvcp", DDC_BRIGHTNESS_VCP],
    )
    if probe.returncode != 0:
        return None
    match = _DDC_BRIGHTNESS.search(probe.stdout)
    if match is None:
        return None
    return int(match.group(1)), int(match.group(2))


@dataclass(frozen=True)
class Backlight:
    """Retroiluminación de la pantalla integrada, publicada por el kernel."""

    path: Path
    connector: str

    def read(self) -> tuple[int, int] | None:
        try:
            value = int((self.path / "brightness").read_text(encoding="ascii"))
            maximum = int((self.path / "max_brightness").read_text(encoding="ascii"))
        except (OSError, ValueError):
            return None
        return (value, maximum) if maximum > 0 else None


def _active_backlight() -> Backlight | None:
    """La retroiluminación cuya pantalla está conectada y encendida.

    En un portátil con dos gráficas hay una por cada una, y sólo la que cuelga
    del conector en uso cambia algo. Con la tapa cerrada no hay ninguna activa
    y el brillo pasa al monitor externo.
    """
    root = Path(os.environ.get("CAPARAZON_BACKLIGHT_DIR") or "/sys/class/backlight")
    # Algunos drivers cuelgan la retroiluminación de la tarjeta y no del
    # conector: no se sabe a qué pantalla va, así que es el segundo plato.
    unbound: Backlight | None = None
    try:
        entries = sorted(root.iterdir())
    except OSError:
        return None
    for entry in entries:
        connector = (entry / "device").resolve()
        backlight = Backlight(path=entry, connector=connector.name)
        if backlight.read() is None:
            continue
        try:
            status = (connector / "status").read_text(encoding="ascii").strip()
            enabled = (connector / "enabled").read_text(encoding="ascii").strip()
        except OSError:
            unbound = unbound or replace(backlight, connector=entry.name)
            continue
        if status == "connected" and enabled == "enabled":
            return backlight
    return unbound


def _backlight_state(backlight: Backlight) -> BrightnessState:
    values = backlight.read()
    if values is None:
        return _brightness_unavailable(
            "no se pudo leer el brillo de la pantalla",
            backlight.connector,
            backend="backlight",
        )
    value, max_value = values
    return BrightnessState(
        available=True,
        value=value,
        max_value=max_value,
        percent=round(value * 100 / max_value),
        display=backlight.connector,
        backend="backlight",
        error=None,
        display_id=f"backlight:{backlight.path.name}",
    )


def _backlight_apply(backlight: Backlight, percent: int) -> int:
    """Escribe por logind, que deja al usuario de la sesión sin ser root."""
    state = _backlight_state(backlight)
    if state.max_value is None:
        sys.stderr.write(f"brightness: {state.error}\n")
        return 1
    busctl = shutil.which("busctl")
    if busctl is None:
        sys.stderr.write("brightness: busctl no está instalado\n")
        return 1
    # El 0 apaga del todo algunos paneles y dejaría al usuario a oscuras.
    raw = max(1, round(percent * state.max_value / 100))
    applied = run(
        [
            busctl,
            "call",
            "org.freedesktop.login1",
            "/org/freedesktop/login1/session/auto",
            "org.freedesktop.login1.Session",
            "SetBrightness",
            "ssu",
            "backlight",
            backlight.path.name,
            str(raw),
        ],
    )
    if applied.returncode != 0:
        detail = applied.stderr.strip() or "logind rechazó el cambio"
        sys.stderr.write(f"brightness: {detail}\n")
        return 1
    after = _backlight_state(backlight)
    if after.value != raw:
        sys.stderr.write(
            "brightness: la pantalla ignoró el cambio "
            f"(leído {after.value}, esperado {raw})\n",
        )
        return 1
    print(brightness_state(after.display_id).to_json())
    return 0


def _kde_brightness_states() -> list[BrightnessState]:
    """Brillo vía el servicio de KDE (org.kde.ScreenBrightness).

    En portátiles y en distros donde ddcutil no reconoce el panel
    (reportado en CachyOS), KDE sí expone el brillo por D-Bus.
    """
    tool = shutil.which("busctl")
    if tool is None:
        return []
    names = run([
        tool, "--user", "get-property", "org.kde.ScreenBrightness",
        "/org/kde/ScreenBrightness", "org.kde.ScreenBrightness",
        "DisplaysDBusNames",
    ])
    if names.returncode != 0:
        return []
    states: list[BrightnessState] = []
    for name in re.findall(r'"(display\d+)"', names.stdout):
        path = f"/org/kde/ScreenBrightness/{name}"
        props = run([
            tool, "--user", "get-property", "org.kde.ScreenBrightness",
            path, "org.kde.ScreenBrightness.Display",
            "Brightness", "MaxBrightness", "Label",
        ])
        if props.returncode != 0:
            continue
        lines = props.stdout.splitlines()
        if len(lines) < 3:
            continue
        try:
            value = int(lines[0].split()[1])
            max_value = int(lines[1].split()[1])
        except (IndexError, ValueError):
            continue
        if max_value <= 0:
            continue
        label_match = re.search(r'"(.*)"', lines[2])
        label = label_match.group(1) if label_match else name
        states.append(BrightnessState(
            available=True,
            value=value,
            max_value=max_value,
            percent=round(value * 100 / max_value),
            display=label,
            backend="kde",
            error=None,
            display_id=f"kde:{name}",
        ))
    return states


def _brightness_displays() -> list[BrightnessState]:
    """Pantallas con brillo controlable.

    Si KDE las expone, mandan las suyas, que ya incluyen el panel integrado.
    Sin KDE (niri) son el panel del portátil y los monitores DDC/CI.
    """
    kde = _kde_brightness_states()
    if kde:
        return kde
    states: list[BrightnessState] = []
    backlight = _active_backlight()
    if backlight is not None:
        panel = _backlight_state(backlight)
        if panel.available:
            states.append(panel)
    tool = shutil.which("ddcutil")
    if tool is None:
        return states
    probe = run([tool, "detect"])
    if probe.returncode != 0:
        return states
    for display in _ddc_displays(probe.stdout):
        values = _ddc_read_brightness(tool, display)
        if values is None:
            continue
        value, max_value = values
        if max_value <= 0:
            continue
        states.append(BrightnessState(
            available=True,
            value=value,
            max_value=max_value,
            percent=round(value * 100 / max_value),
            display=display.label,
            backend="ddcutil",
            error=None,
            display_id=f"ddc:{display.bus_number}",
        ))
    return states


def brightness_state(display_id: str = "") -> BrightnessState:
    displays = _brightness_displays()
    if not displays:
        if shutil.which("ddcutil") is None:
            return _brightness_unavailable("ddcutil no está instalado")
        return _brightness_unavailable("no hay un monitor DDC/CI válido")
    chosen = next(
        (d for d in displays if d.display_id == display_id), displays[0]
    )
    listing = tuple(
        {
            "id": d.display_id,
            "label": d.display,
            "percent": d.percent,
            "backend": d.backend,
        }
        for d in displays
    )
    return replace(chosen, displays=listing)


def brightness_apply(percent_text: str, display_id: str = "") -> int:
    try:
        percent = int(percent_text)
    except ValueError:
        sys.stderr.write("brightness: porcentaje inválido\n")
        return 2
    if not 0 <= percent <= 100:
        sys.stderr.write("brightness: el porcentaje debe estar entre 0 y 100\n")
        return 2

    state = brightness_state(display_id)
    if not state.available or state.max_value is None:
        sys.stderr.write(f"brightness: {state.error or 'no disponible'}\n")
        return 1

    if state.backend == "kde":
        return _kde_brightness_apply(percent, state)
    if state.backend == "backlight":
        backlight = _active_backlight()
        if backlight is None:
            sys.stderr.write("brightness: la pantalla integrada ya no está activa\n")
            return 1
        return _backlight_apply(backlight, percent)

    tool = shutil.which("ddcutil")
    if tool is None:
        sys.stderr.write("brightness: ddcutil no está instalado\n")
        return 1
    probe = run([tool, "detect"])
    candidates = _ddc_displays(probe.stdout) if probe.returncode == 0 else []
    display = next(
        (d for d in candidates
         if f"ddc:{d.bus_number}" == state.display_id),
        candidates[0] if candidates else None,
    )
    if display is None:
        sys.stderr.write("brightness: no hay un monitor DDC/CI válido\n")
        return 1

    raw = round(percent * state.max_value / 100)
    applied = run(
        [
            tool,
            "--bus",
            display.bus_number,
            "setvcp",
            DDC_BRIGHTNESS_VCP,
            str(raw),
        ],
    )
    if applied.returncode != 0:
        sys.stderr.write("brightness: el monitor rechazó el cambio\n")
        return 1

    after = brightness_state(state.display_id)
    if not after.available or after.value is None:
        sys.stderr.write(f"brightness: {after.error or 'no se pudo verificar'}\n")
        return 1
    if after.value != raw:
        sys.stderr.write(
            "brightness: el monitor ignoró el cambio "
            f"(leído {after.value}, esperado {raw})\n",
        )
        return 1

    print(after.to_json())
    return 0


def _kde_brightness_apply(percent: int, state: BrightnessState) -> int:
    tool = shutil.which("busctl")
    if tool is None or state.max_value is None:
        sys.stderr.write("brightness: busctl no está instalado\n")
        return 1
    name = state.display_id.removeprefix("kde:")
    if not re.fullmatch(r"display\d+", name):
        sys.stderr.write("brightness: KDE no expone pantallas\n")
        return 1
    raw = round(percent * state.max_value / 100)
    applied = run([
        tool, "--user", "call", "org.kde.ScreenBrightness",
        f"/org/kde/ScreenBrightness/{name}",
        "org.kde.ScreenBrightness.Display", "SetBrightness",
        "iu", str(raw), "1",
    ])
    if applied.returncode != 0:
        sys.stderr.write("brightness: KDE rechazó el cambio\n")
        return 1
    after = brightness_state(state.display_id)
    if not after.available:
        sys.stderr.write("brightness: no se pudo verificar\n")
        return 1
    print(after.to_json())
    return 0

# --- captura de pantalla ------------------------------------------------------


def _xdg_user_dir(kind: str, fallback: Path) -> Path:
    tool = shutil.which("xdg-user-dir")
    if tool is not None:
        probe = run([tool, kind])
        value = probe.stdout.strip()
        if probe.returncode == 0 and value:
            return Path(value)
    return fallback


# ── Luz nocturna ─────────────────────────────────────────────────────

NIGHTLIGHT_LEVELS: Final[Mapping[str, int]] = {
    "soft": 4000,
    "medium": 3500,
    "strong": 3000,
}
# wlsunset exige -T > -t: con 1 K de diferencia la temperatura es constante
# y el horario manual evita depender de la ubicación.
NIGHTLIGHT_WLSUNSET_EXTRA: Final[tuple[str, ...]] = ("-S", "06:00", "-s", "18:00")


NIGHTLIGHT_UNIT_PREFIX: Final[str] = "caparazon-nightlight"


def _nightlight_unit_name() -> str:
    return f"{NIGHTLIGHT_UNIT_PREFIX}-{os.getpid()}-{int(time.time())}"


def _spawn_wlsunset(args: list[str]) -> tuple[int, str | None] | None:
    """Lanza wlsunset en una unidad propia de systemd y devuelve su pid.

    Si compartiera cgroup con la shell, al reiniciar el servicio systemd se
    lleva el proceso por delante y la luz se apaga sola. El pid lo dice el
    gestor (MainPID de la unidad): no se puede pedir al propio proceso con
    "$$" porque systemd expande los "$" de la linea de comandos.
    """
    runner = shutil.which("systemd-run")
    systemctl = shutil.which("systemctl")
    if runner is None or systemctl is None:
        return None
    unit = _nightlight_unit_name()
    try:
        result = subprocess.run(  # noqa: S603
            [runner, "--user", f"--unit={unit}", "--collect", "--quiet", "--", *args],
            capture_output=True,
            text=True,
            timeout=20,
            check=False,
        )
    except (OSError, subprocess.SubprocessError):
        return None
    if result.returncode != 0:
        return None
    deadline = time.monotonic() + 5.0
    while time.monotonic() < deadline:
        try:
            shown = subprocess.run(  # noqa: S603
                [
                    systemctl,
                    "--user",
                    "show",
                    unit,
                    "--property=MainPID",
                    "--value",
                ],
                capture_output=True,
                text=True,
                timeout=10,
                check=False,
            )
            pid = int(shown.stdout.strip())
        except (OSError, ValueError, subprocess.SubprocessError):
            pid = 0
        if pid > 0:
            return pid, unit
        time.sleep(0.05)
    return None


def _nightlight_state_path() -> Path:
    cache = os.environ.get("XDG_CACHE_HOME")
    root = Path(cache) if cache else Path.home() / ".cache"
    return root / "caparazon" / "nightlight.json"


def _read_nightlight_state() -> dict[str, Any] | None:
    try:
        raw = _nightlight_state_path().read_text(encoding="utf-8")
        state = json.loads(raw)
    except (OSError, json.JSONDecodeError):
        return None
    return state if isinstance(state, dict) else None


def _write_nightlight_state(state: Mapping[str, Any]) -> None:
    path = _nightlight_state_path()
    path.parent.mkdir(parents=True, exist_ok=True)
    # Escritura atómica: el sondeo del panel puede leer este archivo en
    # cualquier momento y nunca debe ver un JSON a medias.
    tmp = path.with_name(f"{path.name}.{os.getpid()}.tmp")
    try:
        tmp.write_text(json.dumps(dict(state)) + "\n", encoding="utf-8")
        os.replace(tmp, path)
    except OSError:
        try:
            tmp.unlink()
        except OSError:
            pass
        raise


def _clear_nightlight_state() -> None:
    try:
        _nightlight_state_path().unlink()
    except OSError:
        pass


def _nightlight_process_matches(pid: Any) -> bool:
    """El pid puede haberse reutilizado: exige que el proceso sea wlsunset."""
    if not isinstance(pid, int) or pid <= 0:
        return False
    try:
        cmdline = Path(f"/proc/{pid}/cmdline").read_bytes()
    except OSError:
        return False
    return b"wlsunset" in cmdline


def _nightlight_stop_pid(pid: Any) -> None:
    if not _nightlight_process_matches(pid):
        return
    try:
        os.kill(pid, signal.SIGTERM)
    except ProcessLookupError:
        pass


def _nightlight_level_for_temperature(temperature: int) -> str | None:
    for level, value in NIGHTLIGHT_LEVELS.items():
        if value == temperature:
            return level
    return None


@dataclass(frozen=True)
class NightLightState:
    """Estado de la luz nocturna (niri con wlsunset, KDE con kwinrc)."""

    available: bool
    enabled: bool
    level: str | None
    temperature: int
    backend: str | None
    error: str | None

    def to_json(self) -> str:
        return json.dumps(
            {
                "available": self.available,
                "enabled": self.enabled,
                "level": self.level,
                "temperature": self.temperature,
                "backend": self.backend,
                "error": self.error,
            }
        )


def _nightlight_state_niri() -> NightLightState:
    tool = shutil.which("wlsunset")
    state = _read_nightlight_state()
    if state and state.get("backend") == "wlsunset":
        pid = state.get("pid")
        if _nightlight_process_matches(pid):
            level = state.get("level")
            temperature = state.get("temperature")
            return NightLightState(
                available=True,
                enabled=True,
                level=level if isinstance(level, str) else "off",
                temperature=temperature if isinstance(temperature, int) else 0,
                backend="wlsunset",
                error=None,
            )
        # Proceso muerto (o pid reutilizado): se informa apagado, pero el
        # archivo se conserva. Borrarlo desde aquí puede pisar la escritura
        # de un "apply" que está en curso en otro proceso.
    return NightLightState(
        available=tool is not None,
        enabled=False,
        level="off",
        temperature=0,
        backend=None,
        error=None if tool else "wlsunset no está instalado",
    )


KDE_NIGHTLIGHT_GROUP: Final[str] = "NightColor"


def _nightlight_kde_read(key: str) -> str | None:
    tool = shutil.which("kreadconfig6")
    if tool is None:
        return None
    probe = run(
        [tool, "--file", "kwinrc", "--group", KDE_NIGHTLIGHT_GROUP, "--key", key]
    )
    if probe.returncode != 0:
        return None
    value = probe.stdout.strip()
    return value or None


def _nightlight_kde_write(key: str, value: str, *, notify: bool = False) -> bool:
    tool = shutil.which("kwriteconfig6")
    if tool is None:
        return False
    args = [
        tool,
        "--file",
        "kwinrc",
        "--group",
        KDE_NIGHTLIGHT_GROUP,
        "--key",
        key,
        value,
    ]
    # --notify emite la señal que KConfigWatcher escucha: KWin reparsea kwinrc
    # y aplica el cambio. Sin ella el archivo cambia pero la pantalla no.
    if notify:
        args.append("--notify")
    probe = run(args)
    return probe.returncode == 0


def _kwin_version_tuple() -> tuple[int, int] | None:
    for name in ("kwin_wayland", "kwin_x11"):
        tool = shutil.which(name)
        if tool is None:
            continue
        probe = run([tool, "--version"])
        match = re.search(r"(\d+)\.(\d+)", probe.stdout or "")
        if match:
            return int(match.group(1)), int(match.group(2))
    return None


def _kwin_constant_mode() -> str:
    """Valor de NightColor/Mode para temperatura constante.

    KWin 6.3 y anteriores usaban cuatro modos (Constant=3); desde 6.5 el
    enum se redujo a Constant=0 / DarkLight=1. Si no se puede averiguar la
    versión se asume la moderna, que es la que corre Plasma 6 actual.
    """
    version = _kwin_version_tuple()
    if version is not None and version < (6, 5):
        return "3"
    return "0"


def _nightlight_state_kde() -> NightLightState:
    writer = shutil.which("kwriteconfig6")
    active = (_nightlight_kde_read("Active") or "").strip().lower()
    enabled = active in {"true", "1"}
    raw_temperature = _nightlight_kde_read("NightTemperature") or ""
    try:
        temperature = int(raw_temperature)
    except ValueError:
        temperature = 0
    return NightLightState(
        available=writer is not None,
        enabled=enabled,
        level=_nightlight_level_for_temperature(temperature) if enabled else "off",
        temperature=temperature,
        backend="kwin" if enabled else None,
        error=None if writer else "kwriteconfig6 no está instalado",
    )


def _nightlight_apply_kde(level: str) -> int:
    if shutil.which("kwriteconfig6") is None:
        sys.stderr.write("nightlight: kwriteconfig6 no está instalado\n")
        return 1
    state = _read_nightlight_state()
    previous = state.get("previous") if state else None
    # Si ya venía de un encendido nuestro, se conserva la config original de
    # KDE en vez de sobrescribirla con el nivel filtrado actual.
    if not (
        state
        and state.get("backend") == "kwin"
        and isinstance(previous, dict)
    ):
        previous = {
            "Active": _nightlight_kde_read("Active"),
            "Mode": _nightlight_kde_read("Mode"),
            "NightTemperature": _nightlight_kde_read("NightTemperature"),
        }
    temperature = NIGHTLIGHT_LEVELS[level]
    written = (
        _nightlight_kde_write("Mode", _kwin_constant_mode())
        # La temperatura siempre cambia al cambiar de nivel, así que su
        # --notify garantiza el reparseo aunque Active ya fuera true (KWin
        # ignora la señal si el valor de Active no cambia).
        and _nightlight_kde_write("NightTemperature", str(temperature), notify=True)
        and _nightlight_kde_write("Active", "true", notify=True)
    )
    if not written:
        sys.stderr.write("nightlight: KWin rechazó la configuración\n")
        return 1
    _write_nightlight_state(
        {
            "backend": "kwin",
            "level": level,
            "temperature": temperature,
            "previous": previous,
        }
    )
    return 0


def _nightlight_off_kde() -> int:
    if shutil.which("kwriteconfig6") is None:
        sys.stderr.write("nightlight: kwriteconfig6 no está instalado\n")
        return 1
    state = _read_nightlight_state()
    previous = state.get("previous") if state else None
    # Se devuelven Mode y NightTemperature a lo que hubiera antes, pero Active
    # se fuerza a false SIEMPRE: si KDE ya la tenía encendida, restaurar el
    # valor anterior la dejaba encendida y el botón de apagar no hacía nada.
    if state and state.get("backend") == "kwin" and isinstance(previous, dict):
        mode = previous.get("Mode")
        if mode is not None:
            mode = str(mode)
            # No dejar un Mode inválido para la versión actual de KWin.
            if _kwin_constant_mode() == "0" and mode not in {"0", "1"}:
                mode = "1"
            _nightlight_kde_write("Mode", mode)
        temperature = previous.get("NightTemperature")
        if temperature is not None:
            _nightlight_kde_write("NightTemperature", str(temperature))
    _nightlight_kde_write("Active", "false", notify=True)
    _clear_nightlight_state()
    return 0


def nightlight_state() -> NightLightState:
    if detect_compositor() == "niri":
        return _nightlight_state_niri()
    return _nightlight_state_kde()


def nightlight_apply(level: str) -> int:
    if level not in NIGHTLIGHT_LEVELS:
        sys.stderr.write(
            "nightlight: nivel desconocido (soft, medium o strong)\n"
        )
        return 2
    if detect_compositor() != "niri":
        return _nightlight_apply_kde(level)
    tool = shutil.which("wlsunset")
    if tool is None:
        sys.stderr.write("nightlight: wlsunset no está instalado\n")
        return 1
    state = _read_nightlight_state()
    if state:
        _nightlight_stop_pid(state.get("pid"))
    temperature = NIGHTLIGHT_LEVELS[level]
    args = [
        tool,
        "-T",
        str(temperature + 1),
        "-t",
        str(temperature),
        *NIGHTLIGHT_WLSUNSET_EXTRA,
    ]
    spawned = _spawn_wlsunset(args)
    unit: str | None = None
    if spawned is not None:
        pid, unit = spawned
    else:
        # Respaldo sin systemd: el proceso vive en el cgroup de quien lo
        # lanza, así que un reinicio de la shell lo apagaría.
        try:
            proc = subprocess.Popen(  # noqa: S603
                args,
                stdin=subprocess.DEVNULL,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
        except OSError as exc:
            sys.stderr.write(f"nightlight: no se pudo lanzar wlsunset: {exc}\n")
            return 1
        pid = proc.pid
    state: dict[str, Any] = {
        "backend": "wlsunset",
        "pid": pid,
        "level": level,
        "temperature": temperature,
    }
    if unit is not None:
        state["unit"] = unit
    _write_nightlight_state(state)
    return 0


def nightlight_off() -> int:
    if detect_compositor() != "niri":
        return _nightlight_off_kde()
    state = _read_nightlight_state()
    if state:
        _nightlight_stop_pid(state.get("pid"))
    _clear_nightlight_state()
    return 0


# --- bloqueo automático ---------------------------------------------------------


# Valores de fábrica de kscreenlockersettings.kcfg: sin tocar nada, la clave no
# está en el archivo.
KDE_AUTOLOCK_DEFAULT: Final[str] = "true"
KDE_LOCK_TIMEOUT_DEFAULT: Final[str] = "5"


@dataclass(frozen=True, slots=True)
class ScreenLockState:
    """Bloqueo de pantalla por inactividad y sus minutos de espera."""

    available: bool
    autolock: bool
    timeout: int

    def to_json(self) -> str:
        return json.dumps(
            {
                "available": self.available,
                "autolock": self.autolock,
                "timeout": self.timeout,
            }
        )


def _screen_lock_available() -> bool:
    return (
        shutil.which("kreadconfig6") is not None
        and shutil.which("kwriteconfig6") is not None
        and detect_compositor() == "kwin"
    )


def _screen_lock_read(key: str, default: str) -> str:
    probe = run(
        [
            "kreadconfig6",
            "--file",
            "kscreenlockerrc",
            "--group",
            "Daemon",
            "--key",
            key,
            "--default",
            default,
        ]
    )
    return probe.stdout.strip() or default


def screen_lock_state() -> ScreenLockState:
    """Estado del bloqueo automático; fuera de Plasma no está disponible."""
    if not _screen_lock_available():
        return ScreenLockState(available=False, autolock=False, timeout=0)
    try:
        # KDE guarda los minutos como decimal.
        minutes = round(
            float(_screen_lock_read("Timeout", KDE_LOCK_TIMEOUT_DEFAULT))
        )
    except (ValueError, OverflowError):
        minutes = int(KDE_LOCK_TIMEOUT_DEFAULT)
    enabled = _screen_lock_read("Autolock", KDE_AUTOLOCK_DEFAULT).lower()
    return ScreenLockState(
        available=True,
        # Para KDE, cero minutos también es no bloquear nunca.
        autolock=enabled in {"true", "1", "yes", "on"} and minutes > 0,
        timeout=minutes,
    )


def screen_lock_apply(key: str, value: str) -> int:
    """Guarda una clave del bloqueador y le pide que relea su configuración."""
    if not _screen_lock_available():
        sys.stderr.write("screen-lock: sólo está disponible en Plasma\n")
        return 1
    writes = [(key, value)]
    # Encenderlo con cero minutos no bloquearía nada.
    if (key, value) == ("Autolock", "true") and screen_lock_state().timeout <= 0:
        writes.append(("Timeout", KDE_LOCK_TIMEOUT_DEFAULT))
    for name, content in writes:
        written = run(
            [
                "kwriteconfig6",
                "--file",
                "kscreenlockerrc",
                "--group",
                "Daemon",
                "--key",
                name,
                content,
            ]
        )
        if written.returncode != 0:
            sys.stderr.write("screen-lock: no se pudo guardar kscreenlockerrc\n")
            return 1
    # El bloqueador vive dentro de KWin y no vigila el archivo.
    qdbus = qdbus_tool()
    if (
        qdbus is None
        or run(
            [
                qdbus,
                "org.freedesktop.ScreenSaver",
                "/ScreenSaver",
                "org.kde.screensaver.configure",
            ]
        ).returncode
        != 0
    ):
        sys.stderr.write(
            "screen-lock: guardado, pero se aplicará al reiniciar la sesión\n"
        )
        return 1
    return 0


def _screenshot_path() -> Path:
    pictures = _xdg_user_dir("PICTURES", Path.home() / "Pictures")
    folder = pictures / "Capturas"
    folder.mkdir(parents=True, exist_ok=True)
    name = datetime.now().strftime("Captura from %Y-%m-%d %H-%M-%S.png")
    return folder / name


SCREENSHOT_MODES: Final[tuple[str, ...]] = ("full", "window", "region")

# Acción nativa de niri y bandera de Spectacle para cada tipo de captura.
_NIRI_SCREENSHOT_ACTION: Final[dict[str, str]] = {
    "full": "screenshot-screen",
    "window": "screenshot-window",
    "region": "screenshot",
}
_SPECTACLE_SCREENSHOT_FLAG: Final[dict[str, str]] = {
    "full": "-f",
    "window": "-a",
    "region": "-r",
}


def screenshot(mode: str = "full") -> int:
    if mode not in SCREENSHOT_MODES:
        sys.stderr.write(
            f"screenshot: modo inválido: {mode} (full|window|region)\n"
        )
        return 2
    compositor = detect_compositor()
    path = _screenshot_path()
    if compositor == "niri":
        niri = shutil.which("niri")
        if niri is None:
            sys.stderr.write("screenshot: niri no está instalado\n")
            return 1
        action = _NIRI_SCREENSHOT_ACTION[mode]
        result = run([niri, "msg", "action", action])
    else:
        spectacle = shutil.which("spectacle")
        if spectacle is None:
            sys.stderr.write("screenshot: spectacle no está instalado\n")
            return 1
        flag = _SPECTACLE_SCREENSHOT_FLAG[mode]
        result = run([spectacle, "-b", "-n", flag, "-o", str(path)])
    if result.returncode != 0:
        sys.stderr.write(f"screenshot: falló el capturador de {compositor}\n")
        return 1
    print(json.dumps({
        "path": str(path),
        "compositor": compositor,
        "mode": mode,
    }))
    return 0


def open_path(path: str) -> int:
    """Abre un archivo local con la aplicación predeterminada (xdg-open)."""
    target = Path(path).expanduser()
    if not target.exists():
        sys.stderr.write(f"open: no existe: {path}\n")
        return 1
    opener = shutil.which("xdg-open")
    if opener is None:
        sys.stderr.write("open: xdg-open no está instalado\n")
        return 1
    subprocess.Popen(  # noqa: S603
        [opener, str(target)],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )
    return 0


# --- grabación de pantalla ----------------------------------------------------


RECORD_APP: Final[str] = "com.dec05eba.gpu_screen_recorder"
RECORD_COMMAND: Final[str] = "gpu-screen-recorder"

# Opciones de captura que el panel de Configs rápidas deja cambiar.
RECORD_OPTION_VALUES: Final[dict[str, tuple[str, ...]]] = {
    "resolution": ("native", "1080p", "720p"),
    "fps": ("30", "60"),
    "cursor": ("yes", "no"),
    "codec": ("h264", "hevc", "vp9", "av1"),
    "audio": ("system", "microphone", "none"),
}

RECORD_OPTION_DEFAULTS: Final[dict[str, str]] = {
    "resolution": "native",
    "fps": "60",
    "cursor": "yes",
    "codec": "h264",
    "audio": "system",
}


def _record_state_path() -> Path:
    cache = os.environ.get("XDG_CACHE_HOME")
    root = Path(cache) if cache else Path.home() / ".cache"
    return root / "caparazon" / "record.json"


def _record_socket_path() -> Path:
    """Socket IPC de GPU Screen Recorder para pausar y reanudar."""
    return _record_state_path().with_suffix(".sock")


def _record_settings_path() -> Path:
    """Las opciones son configuración: van en ~/.config, no en la caché."""
    xdg = os.environ.get("XDG_CONFIG_HOME") or str(Path.home() / ".config")
    return Path(xdg) / "caparazon" / "record.json"


def record_options() -> dict[str, str]:
    """Opciones guardadas; las desconocidas o inválidas caen al valor por defecto."""
    options = dict(RECORD_OPTION_DEFAULTS)
    try:
        stored = json.loads(_record_settings_path().read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return options
    if not isinstance(stored, dict):
        return options
    for key, allowed in RECORD_OPTION_VALUES.items():
        value = stored.get(key)
        if isinstance(value, str) and value in allowed:
            options[key] = value
    return options


def _record_settings_payload() -> dict[str, Any]:
    payload: dict[str, Any] = {"available": shutil.which("flatpak") is not None}
    payload.update(record_options())
    return payload


def record_settings() -> int:
    """Imprime las opciones de grabación y si hay grabador disponible."""
    print(json.dumps(_record_settings_payload()))
    return 0


def record_set(key: str, value: str) -> int:
    """Guarda una opción de grabación; un valor inválido no se guarda."""
    allowed = RECORD_OPTION_VALUES.get(key)
    if allowed is None:
        sys.stderr.write(f"record: opción desconocida: {key}\n")
        return 2
    if value not in allowed:
        sys.stderr.write(f"record: valor inválido para {key}: {value}\n")
        return 2
    options = record_options()
    options[key] = value
    path = _record_settings_path()
    path.parent.mkdir(parents=True, exist_ok=True)
    _atomic_write_text(path, json.dumps(options) + "\n")
    print(json.dumps(_record_settings_payload()))
    return 0


def _read_record_state() -> dict[str, Any] | None:
    try:
        raw = _record_state_path().read_text(encoding="utf-8")
        state = json.loads(raw)
    except (OSError, json.JSONDecodeError):
        return None
    return state if isinstance(state, dict) else None


def _write_record_state(state: Mapping[str, Any]) -> None:
    path = _record_state_path()
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(dict(state)) + "\n", encoding="utf-8")


def _clear_record_state() -> None:
    _record_state_path().unlink(missing_ok=True)
    _record_socket_path().unlink(missing_ok=True)


def _pid_alive(pid: int) -> bool:
    try:
        os.kill(pid, 0)
    except ProcessLookupError:
        return False
    except PermissionError:
        return True
    return True


def _record_live(state: Mapping[str, Any] | None) -> bool:
    if not state:
        return False
    pid = state.get("pid")
    return isinstance(pid, int) and _pid_alive(pid)


def _record_output() -> str:
    compositor = detect_compositor()
    output = active_output_niri() if compositor == "niri" else active_output_kwin()
    return output or "portal"


def _record_option_flags(options: Mapping[str, str]) -> list[str]:
    """Flags de GPU Screen Recorder según las opciones guardadas."""
    flags: list[str] = []
    resolution = options["resolution"]
    if resolution == "1080p":
        flags += ["-s", "1920x1080"]
    elif resolution == "720p":
        flags += ["-s", "1280x720"]
    flags += ["-f", options["fps"]]
    flags += ["-cursor", options["cursor"]]
    flags += ["-k", options["codec"]]
    audio = options["audio"]
    if audio == "system":
        flags += ["-a", "default_output"]
    elif audio == "microphone":
        flags += ["-a", "default_input"]
    return flags


def _record_command(output: str, path: Path, socket_path: Path) -> list[str] | None:
    flatpak = shutil.which("flatpak")
    if flatpak is None:
        return None
    return [
        flatpak,
        "run",
        "--command=gpu-screen-recorder",
        RECORD_APP,
        "-w",
        output,
        *_record_option_flags(record_options()),
        "-ipc",
        str(socket_path),
        "-o",
        str(path),
    ]


def _spawn_record(command: list[str]) -> subprocess.Popen[bytes]:
    return subprocess.Popen(  # noqa: S603
        command,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        start_new_session=True,
    )


def record_start() -> int:
    state = _read_record_state()
    if _record_live(state):
        sys.stderr.write("record: ya hay una grabación en curso\n")
        return 1
    _clear_record_state()

    if shutil.which("flatpak") is None:
        sys.stderr.write("record: flatpak no está instalado\n")
        return 1

    videos = _xdg_user_dir("VIDEOS", Path.home() / "Videos")
    folder = videos / "Grabaciones"
    folder.mkdir(parents=True, exist_ok=True)
    path = folder / datetime.now().strftime(
        "Grabación from %Y-%m-%d %H-%M-%S.mp4"
    )

    socket_path = _record_socket_path()
    socket_path.unlink(missing_ok=True)
    socket_path.parent.mkdir(parents=True, exist_ok=True)

    output = _record_output()
    command = _record_command(output, path, socket_path)
    if command is None:
        sys.stderr.write("record: flatpak no está instalado\n")
        return 1
    process = _spawn_record(command)
    time.sleep(0.4)
    if process.poll() is not None and output != "portal":
        output = "portal"
        socket_path.unlink(missing_ok=True)
        command = _record_command(output, path, socket_path)
        if command is None:
            sys.stderr.write("record: flatpak no está instalado\n")
            return 1
        process = _spawn_record(command)
        time.sleep(0.4)
    if process.poll() is not None:
        sys.stderr.write("record: no se pudo iniciar GPU Screen Recorder\n")
        return 1

    state = {
        "pid": process.pid,
        "pgid": os.getpgid(process.pid),
        "path": str(path),
        "started": time.time(),
        "output": output,
        "socket": str(socket_path),
        "paused": False,
        "paused_total": 0.0,
    }
    _write_record_state(state)
    print(json.dumps(_record_status_document(state)))
    return 0


def record_stop() -> int:
    state = _read_record_state()
    if not _record_live(state):
        _clear_record_state()
        print(json.dumps({"recording": False}))
        return 0

    assert state is not None
    pid = int(state["pid"])
    pgid = int(state.get("pgid") or pid)
    try:
        os.killpg(pgid, signal.SIGINT)
    except ProcessLookupError:
        pass
    except PermissionError:
        os.kill(pid, signal.SIGINT)

    deadline = time.monotonic() + 5.0
    while time.monotonic() < deadline and _pid_alive(pid):
        time.sleep(0.1)
    if _pid_alive(pid):
        try:
            os.killpg(pgid, signal.SIGTERM)
        except ProcessLookupError:
            pass
        deadline = time.monotonic() + 2.0
        while time.monotonic() < deadline and _pid_alive(pid):
            time.sleep(0.1)
    if _pid_alive(pid):
        try:
            os.killpg(pgid, signal.SIGKILL)
        except ProcessLookupError:
            pass

    _clear_record_state()
    print(json.dumps({"recording": False, "path": state.get("path")}))
    return 0


def _record_elapsed(state: Mapping[str, Any]) -> float:
    """Segundos grabados, descontando los ratos en pausa."""
    try:
        started = float(state.get("started") or 0.0)
    except (TypeError, ValueError):
        return 0.0
    try:
        paused_total = float(state.get("paused_total") or 0.0)
    except (TypeError, ValueError):
        paused_total = 0.0
    if state.get("paused"):
        try:
            moment = float(state.get("paused_at") or time.time())
        except (TypeError, ValueError):
            moment = time.time()
    else:
        moment = time.time()
    return max(0.0, moment - started - paused_total)


def _record_status_document(state: Mapping[str, Any]) -> dict[str, Any]:
    return {
        "recording": True,
        "pid": state.get("pid"),
        "path": state.get("path"),
        "started": state.get("started"),
        "paused": bool(state.get("paused", False)),
        "elapsed": round(_record_elapsed(state), 2),
    }


def _record_ipc(state: Mapping[str, Any], name: str, data: Any = None) -> bool:
    """Envía una orden por el socket IPC de GPU Screen Recorder."""
    socket_path = state.get("socket")
    if not isinstance(socket_path, str) or not socket_path:
        return False
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
            # El socket puede tardar un instante en aparecer tras arrancar.
            deadline = time.monotonic() + 1.0
            while True:
                try:
                    sock.connect(socket_path)
                    break
                except (FileNotFoundError, ConnectionRefusedError):
                    if time.monotonic() >= deadline:
                        return False
                    time.sleep(0.05)
            sock.settimeout(2.0)
            request: dict[str, Any] = {"id": 1, "name": name}
            if data is not None:
                request["data"] = data
            sock.sendall((json.dumps(request) + "\n").encode("utf-8"))
            buffer = b""
            while b"\n" not in buffer:
                chunk = sock.recv(4096)
                if not chunk:
                    break
                buffer += chunk
            if not buffer:
                return False
            reply = json.loads(buffer.split(b"\n", 1)[0].decode("utf-8"))
            return isinstance(reply, dict) and reply.get("result") == "ok"
    except (OSError, ValueError, json.JSONDecodeError):
        return False


def record_pause() -> int:
    state = _read_record_state()
    if not _record_live(state):
        _clear_record_state()
        sys.stderr.write("record: no hay grabación en curso\n")
        return 1
    assert state is not None
    if state.get("paused"):
        print(json.dumps(_record_status_document(state)))
        return 0
    if not _record_ipc(state, "set-paused", True):
        sys.stderr.write("record: no se pudo pausar la grabación\n")
        return 1
    state["paused"] = True
    state["paused_at"] = time.time()
    _write_record_state(state)
    print(json.dumps(_record_status_document(state)))
    return 0


def record_resume() -> int:
    state = _read_record_state()
    if not _record_live(state):
        _clear_record_state()
        sys.stderr.write("record: no hay grabación en curso\n")
        return 1
    assert state is not None
    if not state.get("paused"):
        print(json.dumps(_record_status_document(state)))
        return 0
    if not _record_ipc(state, "set-paused", False):
        sys.stderr.write("record: no se pudo reanudar la grabación\n")
        return 1
    try:
        paused_at = float(state.get("paused_at") or time.time())
    except (TypeError, ValueError):
        paused_at = time.time()
    try:
        paused_total = float(state.get("paused_total") or 0.0)
    except (TypeError, ValueError):
        paused_total = 0.0
    state["paused_total"] = paused_total + max(0.0, time.time() - paused_at)
    state.pop("paused_at", None)
    state["paused"] = False
    _write_record_state(state)
    print(json.dumps(_record_status_document(state)))
    return 0


def record_status() -> int:
    state = _read_record_state()
    if not _record_live(state):
        _clear_record_state()
        print(json.dumps({"recording": False}))
        return 0
    assert state is not None
    print(json.dumps(_record_status_document(state)))
    return 0


# --- tema de iconos -----------------------------------------------------------

DEFAULT_ICON_THEME: Final[str] = "Papirus-Dark"
ICON_THEME_VARIABLE: Final[str] = "CAPARAZON_ICON_THEME"
QS_ICON_THEME_VARIABLE: Final[str] = "QS_ICON_THEME"
_ICON_THEME_ENTRY = re.compile(
    rf'{ICON_THEME_VARIABLE}\s+(?:"([^"]*)"|([^\s;}}]+))',
)
_QS_ICON_THEME_ENTRY = re.compile(
    rf'{QS_ICON_THEME_VARIABLE}\s+(?:"([^"]*)"|([^\s;}}]+))',
)


@dataclass(frozen=True, slots=True)
class IconThemeState:
    """Tema configurado y los temas que hay instalados."""

    current: str
    themes: tuple[str, ...]
    previews: dict[str, str]
    default: str
    configured: bool
    search: tuple[str, ...]

    def to_json(self) -> str:
        return json.dumps(
            {
                "current": self.current,
                "themes": list(self.themes),
                "previews": self.previews,
                "default": self.default,
                "configured": self.configured,
                "search": list(self.search),
            }
        )


def icon_theme_dirs() -> list[Path]:
    """Directorios donde se buscan los temas de iconos instalados."""
    home = Path.home()
    data_dirs = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
    data_home = os.environ.get("XDG_DATA_HOME") or str(home / ".local" / "share")
    dirs = [Path(entry) / "icons" for entry in data_dirs.split(":") if entry]
    dirs.append(Path(data_home) / "icons")
    dirs.append(home / ".icons")
    return dirs


def niri_config_path() -> Path:
    """El config de niri: el que usa la sesión."""
    override = os.environ.get("NIRI_CONFIG")
    if override:
        return Path(override)
    xdg = os.environ.get("XDG_CONFIG_HOME") or str(Path.home() / ".config")
    return Path(xdg) / "niri" / "config.kdl"


def _icon_theme_value(text: str) -> str:
    """El valor de la variable del tema de iconos en un trozo de KDL."""
    match = _ICON_THEME_ENTRY.search(text)
    if match is None:
        return ""
    return match.group(1) if match.group(1) is not None else match.group(2)


def read_niri_icon_theme(text: str) -> str:
    """El tema de iconos del bloque environment del config de niri; "" si no."""
    inside = False
    for line in text.splitlines():
        stripped = line.strip()
        if not inside:
            if not stripped.startswith("environment") or "{" not in stripped:
                continue
            inside = True
            value = _icon_theme_value(stripped[stripped.index("{") + 1 :])
            if value:
                return value
            if "}" in stripped:
                inside = False
            continue
        value = _icon_theme_value(stripped)
        if value:
            return value
        if "}" in stripped:
            inside = False
    return ""


def set_niri_icon_theme(text: str, name: str) -> str:
    """El config de niri con ambas variables de tema puestas; conserva el resto."""
    entries = (
        (ICON_THEME_VARIABLE, _ICON_THEME_ENTRY),
        (QS_ICON_THEME_VARIABLE, _QS_ICON_THEME_ENTRY),
    )
    lines = text.splitlines()
    start = None
    end = None
    depth = 0
    for index, line in enumerate(lines):
        stripped = line.strip()
        if start is None:
            if not stripped.startswith("environment") or "{" not in stripped:
                continue
            start = index
            depth = stripped.count("{") - stripped.count("}")
            if depth <= 0:
                end = index
                break
            continue
        depth += stripped.count("{") - stripped.count("}")
        if depth <= 0:
            end = index
            break

    if start is None:
        block = ["environment {", *(f'    {var} "{name}"' for var, _ in entries), "}"]
        if lines and lines[-1].strip():
            return "\n".join([*lines, "", *block]) + "\n"
        return "\n".join([*lines, *block]) + "\n"

    body = lines[start + 1 : end]
    if end == start:
        body = []
    updated: list[str] = list(body)
    for variable, pattern in entries:
        replacement = f'    {variable} "{name}"'
        replaced = False
        for index, line in enumerate(updated):
            if pattern.search(line):
                updated[index] = replacement
                replaced = True
        if not replaced:
            updated.append(replacement)
    return "\n".join([*lines[: start + 1], *updated, *lines[end:]]) + "\n"


def installed_icon_themes() -> list[str]:
    """Nombres de los temas instalados: los que tienen index.theme."""
    names: set[str] = set()
    for directory in icon_theme_dirs():
        try:
            entries = sorted(directory.iterdir())
        except OSError:
            continue
        for entry in entries:
            if entry.is_dir() and (entry / "index.theme").is_file():
                names.add(entry.name)
    return sorted(names)


def icon_theme_inherits(name: str) -> list[str]:
    """Temas que hereda un tema, en el orden de su index.theme."""
    for directory in icon_theme_dirs():
        index = directory / name / "index.theme"
        try:
            text = index.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        for line in text.splitlines():
            stripped = line.strip()
            if not stripped.lower().startswith("inherits="):
                continue
            value = stripped.split("=", 1)[1]
            return [part.strip() for part in value.split(",") if part.strip()]
        return []
    return []


def icon_theme_search_order(name: str) -> list[str]:
    """Tema activo, sus herencias en profundidad y hicolor al final."""
    order: list[str] = []
    seen: set[str] = set()

    def visit(theme: str) -> None:
        if not theme or theme in seen:
            return
        seen.add(theme)
        order.append(theme)
        for parent in icon_theme_inherits(theme):
            visit(parent)

    visit(name)
    visit("hicolor")
    return order


def icon_theme_preview(theme: str) -> str:
    """Ruta de una imagen del tema, para la miniatura del panel."""
    for directory in icon_theme_dirs():
        root = directory / theme
        if not root.is_dir():
            continue
        for suffix in (".png", ".svg", ".xpm"):
            candidate = root / f"{theme}{suffix}"
            if candidate.is_file():
                return str(candidate)
        try:
            images = sorted(
                path
                for path in root.iterdir()
                if path.suffix.lower() in {".png", ".svg"}
            )
        except OSError:
            continue
        if images:
            return str(images[0])
    return ""


def _kdl_lines_in_load_order(
    path: Path, seen: set[Path] | None = None
) -> list[tuple[Path, str]]:
    """Líneas del árbol KDL en orden de carga; include se expande en su sitio."""
    if seen is None:
        seen = set()
    try:
        resolved = path.resolve()
    except OSError:
        return []
    if resolved in seen:
        return []
    seen.add(resolved)
    try:
        raw = path.read_text(encoding="utf-8", errors="replace")
    except OSError:
        return []
    lines: list[tuple[Path, str]] = []
    for line in raw.splitlines():
        stripped = line.strip()
        if stripped.startswith('include "') and stripped.endswith('"'):
            relative = stripped[len('include "') : -1]
            lines.extend(_kdl_lines_in_load_order(path.parent / relative, seen))
        else:
            lines.append((path, line))
    return lines


def _find_icon_theme_file(path: Path) -> Path | None:
    """Archivo del árbol que aporta el valor efectivo (último en orden de carga)."""
    owner: Path | None = None
    inside = False
    for file, line in _kdl_lines_in_load_order(path):
        stripped = line.strip()
        if not inside:
            if not stripped.startswith("environment") or "{" not in stripped:
                continue
            inside = True
            if _ICON_THEME_ENTRY.search(stripped):
                owner = file
            if "}" in stripped:
                inside = False
            continue
        if _ICON_THEME_ENTRY.search(stripped):
            owner = file
        if "}" in stripped:
            inside = False
    return owner


def read_icon_theme_file(path: Path) -> str:
    """El tema de iconos del config de niri (include incluido); "" si no está."""
    value = ""
    chunks: list[str] = []
    current: list[str] = []
    current_owner: Path | None = None
    for file, line in _kdl_lines_in_load_order(path):
        if current_owner is None:
            current_owner = file
        if file != current_owner:
            chunks.append("\n".join(current))
            current = []
            current_owner = file
        current.append(line)
    if current:
        chunks.append("\n".join(current))
    for chunk in chunks:
        found = read_niri_icon_theme(chunk)
        if found:
            value = found
    return value


def write_icon_theme(name: str) -> Path:
    """Escribe el tema de iconos en el archivo dueño (include si vive ahí)."""
    root = niri_config_path()
    target = _find_icon_theme_file(root) or root
    try:
        raw = target.read_text(encoding="utf-8")
    except OSError:
        raw = ""
    updated = set_niri_icon_theme(raw, name)
    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = target.with_name(target.name + ".tmp")
    temporary.write_text(updated, encoding="utf-8")
    os.chmod(temporary, 0o644)
    os.replace(temporary, target)
    return target


def icon_theme_state() -> IconThemeState:
    """Estado del tema de iconos para el JSON del subcomando."""
    configured = read_icon_theme_file(niri_config_path())
    themes = installed_icon_themes()
    current = configured or DEFAULT_ICON_THEME
    return IconThemeState(
        current=current,
        themes=tuple(themes),
        previews={theme: icon_theme_preview(theme) for theme in themes},
        default=DEFAULT_ICON_THEME,
        configured=bool(configured),
        search=tuple(icon_theme_search_order(current)),
    )


def icon_theme_apply(name: str) -> int:
    """Aplica un tema de iconos; 1 con mensaje si no está instalado."""
    if name not in installed_icon_themes():
        sys.stderr.write(f"icon-theme: tema desconocido: {name}\n")
        return 1
    write_icon_theme(name)
    return 0


# --- tema de cursor -----------------------------------------------------------

DEFAULT_CURSOR_THEME: Final[str] = "breeze_cursors"
_CURSOR_THEME_ENTRY = re.compile(r'xcursor-theme\s+(?:"([^"]*)"|([^\s;}]+))')


@dataclass(frozen=True, slots=True)
class CursorThemeState:
    """Tema de cursor configurado y los Xcursor instalados."""

    current: str
    themes: tuple[str, ...]
    default: str
    configured: bool

    def to_json(self) -> str:
        return json.dumps(
            {
                "current": self.current,
                "themes": list(self.themes),
                "default": self.default,
                "configured": self.configured,
            }
        )


def _cursor_theme_value(text: str) -> str:
    """El valor de xcursor-theme al inicio de un trozo de KDL."""
    match = _CURSOR_THEME_ENTRY.match(text)
    if match is None:
        return ""
    return match.group(1) if match.group(1) is not None else match.group(2)


def cursor_theme_dirs() -> list[Path]:
    """Directorios donde se buscan los temas Xcursor instalados."""
    home = Path.home()
    data_dirs = os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share"
    data_home = os.environ.get("XDG_DATA_HOME") or str(home / ".local" / "share")
    dirs = [Path(entry) / "icons" for entry in data_dirs.split(":") if entry]
    dirs.append(Path(data_home) / "icons")
    dirs.append(home / ".icons")
    dirs.append(home / ".cursors")
    return dirs


def installed_cursor_themes() -> list[str]:
    """Nombres de temas Xcursor con directorio `cursors`, ordenados y únicos."""
    names: set[str] = set()
    for root in cursor_theme_dirs():
        try:
            entries = root.iterdir()
        except OSError:
            continue
        for entry in entries:
            if entry.is_dir() and (entry / "cursors").is_dir():
                names.add(entry.name)
    return sorted(names)


def read_niri_cursor_theme(text: str) -> str:
    """Último xcursor-theme dentro de un bloque `cursor {}`; "" si no hay."""
    value = ""
    depth = 0
    in_cursor = False
    in_string = False
    escaped = False
    index = 0
    while index < len(text):
        char = text[index]
        if in_string:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
            index += 1
            continue
        if char == '"':
            in_string = True
            index += 1
            continue
        if char == "{":
            prefix = text[max(0, index - 40) : index]
            if not in_cursor and re.search(r"\bcursor\s*$", prefix):
                depth = 1
                in_cursor = True
            elif in_cursor:
                depth += 1
            index += 1
            continue
        if char == "}" and in_cursor:
            depth -= 1
            if depth == 0:
                in_cursor = False
            index += 1
            continue
        if in_cursor and not char.isspace():
            found = _cursor_theme_value(text[index:])
            if found:
                value = found
                match = _CURSOR_THEME_ENTRY.match(text, index)
                index = match.end() if match else index + len(found)
                continue
        index += 1
    return value


def read_cursor_theme_file(path: Path) -> str:
    """Tema de cursor del config de niri (includes incluidos); "" si no está."""
    text = "\n".join(line for _, line in _kdl_lines_in_load_order(path))
    return read_niri_cursor_theme(text)


def cursor_theme_state() -> CursorThemeState:
    """Estado del tema de cursor para el JSON del subcomando."""
    configured = read_cursor_theme_file(niri_config_path())
    themes = tuple(installed_cursor_themes())
    current = configured or DEFAULT_CURSOR_THEME
    return CursorThemeState(
        current=current,
        themes=themes,
        default=DEFAULT_CURSOR_THEME,
        configured=bool(configured),
    )


def _kdl_brace_delta(text: str) -> int:
    """Saldo de llaves KDL fuera de cadenas."""
    delta = 0
    in_string = False
    escaped = False
    for char in text:
        if in_string:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
            continue
        if char == '"':
            in_string = True
        elif char == "{":
            delta += 1
        elif char == "}":
            delta -= 1
    return delta


def set_niri_cursor_theme(text: str, name: str) -> str:
    """Config con el Xcursor aplicado; conserva el resto y termina en newline."""
    lines = text.splitlines()
    replacement = f'    xcursor-theme "{name}"'
    start: int | None = None
    end: int | None = None
    depth = 0
    for index, line in enumerate(lines):
        if start is None:
            if re.search(r"\bcursor\s*\{", line) is None:
                continue
            start = index
            depth = _kdl_brace_delta(line)
            if depth <= 0:
                end = index
                break
            continue
        depth += _kdl_brace_delta(line)
        if depth <= 0:
            end = index
            break

    if start is None:
        block = ["cursor {", replacement, "}"]
        if lines and lines[-1].strip():
            return "\n".join([*lines, "", *block]) + "\n"
        return "\n".join([*lines, *block]) + "\n"

    if end == start:
        match = re.search(r"\bcursor\s*\{", lines[start])
        prefix = lines[start][: match.start()] if match else ""
        updated = [f"{prefix}cursor {{", replacement, "}"]
        return "\n".join([*lines[:start], *updated, *lines[start + 1 :]]) + "\n"

    body = lines[start + 1 : end]
    has_entry = any(_CURSOR_THEME_ENTRY.search(line) for line in body)
    if has_entry:
        body = [replacement if _CURSOR_THEME_ENTRY.search(line) else line for line in body]
    else:
        body = [*body, replacement]
    return "\n".join([*lines[: start + 1], *body, *lines[end:]]) + "\n"


def _find_cursor_theme_file(path: Path) -> Path | None:
    """Último archivo del árbol KDL que aporta un xcursor-theme efectivo."""
    owner: Path | None = None
    depth = 0
    in_cursor = False
    for file, line in _kdl_lines_in_load_order(path):
        stripped = line.strip()
        if not in_cursor:
            if re.search(r"\bcursor\s*\{", stripped) is None:
                continue
            in_cursor = True
            depth = _kdl_brace_delta(stripped)
            if depth > 0 and _CURSOR_THEME_ENTRY.search(stripped):
                owner = file
            if depth <= 0:
                in_cursor = False
            continue
        if _CURSOR_THEME_ENTRY.search(stripped):
            owner = file
        depth += _kdl_brace_delta(stripped)
        if depth <= 0:
            in_cursor = False
    return owner


def write_cursor_theme(name: str) -> Path:
    """Escribe el Xcursor en el archivo dueño (include si vive ahí)."""
    root = niri_config_path()
    target = _find_cursor_theme_file(root) or root
    try:
        raw = target.read_text(encoding="utf-8")
    except OSError:
        raw = ""
    updated = set_niri_cursor_theme(raw, name)
    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = target.with_name(target.name + ".tmp")
    temporary.write_text(updated, encoding="utf-8")
    os.chmod(temporary, 0o644)
    os.replace(temporary, target)
    return target


def reload_niri_config() -> int:
    """Recarga el config de niri; 1 si niri no está disponible."""
    niri = shutil.which("niri")
    if not niri:
        return 1
    return run([niri, "msg", "action", "load-config-file"]).returncode


def cursor_theme_apply(name: str) -> int:
    """Aplica un Xcursor instalado; 1 si no existe o falla la recarga."""
    if name not in installed_cursor_themes():
        sys.stderr.write(f"cursor-theme: tema desconocido: {name}\n")
        return 1
    write_cursor_theme(name)
    if reload_niri_config() != 0:
        sys.stderr.write("cursor-theme: no se pudo recargar niri\n")
        return 1
    return 0


# --- idioma de teclado --------------------------------------------------------


DEFAULT_KEYBOARD_LAYOUT: Final[str] = "us"

KEYBOARD_LAYOUTS: Final[tuple[dict[str, Any], ...]] = (
    {
        "label": "Español",
        "options": (
            {"layout": "es", "variant": "", "label": "España"},
            {"layout": "latam", "variant": "", "label": "Latinoamérica"},
        ),
    },
    {
        "label": "Inglés",
        "options": (
            {"layout": "us", "variant": "", "label": "EE. UU."},
            {"layout": "us", "variant": "intl", "label": "EE. UU., internacional"},
            {"layout": "gb", "variant": "", "label": "Reino Unido"},
        ),
    },
    {
        "label": "Portugués",
        "options": (
            {"layout": "br", "variant": "", "label": "Brasil"},
            {"layout": "pt", "variant": "", "label": "Portugal"},
        ),
    },
    {
        "label": "Francés",
        "options": (
            {"layout": "fr", "variant": "", "label": "Francia"},
            {"layout": "fr", "variant": "ca", "label": "Canadá"},
        ),
    },
    {"label": "Alemán", "options": ({"layout": "de", "variant": "", "label": "Alemania"},)},
    {"label": "Italiano", "options": ({"layout": "it", "variant": "", "label": "Italia"},)},
    {"label": "Japonés", "options": ({"layout": "jp", "variant": "", "label": "Japón"},)},
)


@dataclass(frozen=True, slots=True)
class KeyboardLayoutState:
    """Idioma de teclado configurado y catálogo disponible."""

    layout: str
    variant: str
    label: str
    configured: bool
    languages: tuple[dict[str, Any], ...]

    def to_json(self) -> str:
        return json.dumps(
            {
                "layout": self.layout,
                "variant": self.variant,
                "label": self.label,
                "configured": self.configured,
                "languages": list(self.languages),
            }
        )


def keyboard_layout_catalog() -> tuple[dict[str, Any], ...]:
    """Catálogo curado de idiomas y variantes comunes."""
    return KEYBOARD_LAYOUTS


def keyboard_layout_label(layout: str, variant: str) -> str:
    """Etiqueta legible de una combinación layout/variant."""
    for language in KEYBOARD_LAYOUTS:
        for option in language["options"]:
            if option["layout"] == layout and option["variant"] == variant:
                return f'{language["label"]} · {option["label"]}'
    if variant:
        return f"Personalizada: {layout}/{variant}"
    return f"Personalizada: {layout}"


def keyboard_layout_known(layout: str, variant: str) -> bool:
    """True si la combinación exacta está en el catálogo."""
    return any(
        option["layout"] == layout and option["variant"] == variant
        for language in KEYBOARD_LAYOUTS
        for option in language["options"]
    )


_XKB_BLOCK = re.compile(r"\bxkb\s*\{")
_XKB_LAYOUT_ENTRY = re.compile(r'\blayout\s+"([^"]*)"')
_XKB_VARIANT_ENTRY = re.compile(r'\bvariant\s+"([^"]*)"')
_INPUT_BLOCK = re.compile(r"\binput\s*\{")
_KEYBOARD_BLOCK = re.compile(r"\bkeyboard\s*\{")


def _strip_kdl_comment(line: str) -> str:
    in_string = False
    escaped = False
    for index, char in enumerate(line):
        if in_string:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
            continue
        if char == '"':
            in_string = True
        elif char == "/" and index + 1 < len(line) and line[index + 1] == "/":
            return line[:index]
    return line


def _find_kdl_block(
    lines: list[str], pattern: re.Pattern[str]
) -> tuple[int, int] | None:
    start: int | None = None
    depth = 0
    for index, line in enumerate(lines):
        clean = _strip_kdl_comment(line)
        if start is None:
            if pattern.search(clean) is None:
                continue
            start = index
            depth = _kdl_brace_delta(clean)
            if depth <= 0:
                return (index, index)
            continue
        depth += _kdl_brace_delta(clean)
        if depth <= 0:
            return (start, index)
    return None


def _indent_of(line: str) -> str:
    return line[: len(line) - len(line.lstrip())]


def _xkb_entry_lines(indent: str, layout: str, variant: str) -> list[str]:
    entries = [f'{indent}layout "{layout}"']
    if variant:
        entries.append(f'{indent}variant "{variant}"')
    return entries


def read_niri_keyboard_layout(text: str) -> tuple[str, str]:
    """Layout y variante activos del bloque xkb; "" si no están configurados."""
    layout = ""
    variant = ""
    in_xkb = False
    depth = 0
    for raw in text.splitlines():
        line = _strip_kdl_comment(raw)
        if not in_xkb:
            match = _XKB_BLOCK.search(line)
            if match is None:
                continue
            in_xkb = True
            depth = _kdl_brace_delta(line)
            tail = line[match.end() :]
            for entry in _XKB_LAYOUT_ENTRY.finditer(tail):
                layout = entry.group(1)
            for entry in _XKB_VARIANT_ENTRY.finditer(tail):
                variant = entry.group(1)
            if depth <= 0:
                in_xkb = False
            continue
        for entry in _XKB_LAYOUT_ENTRY.finditer(line):
            layout = entry.group(1)
        for entry in _XKB_VARIANT_ENTRY.finditer(line):
            variant = entry.group(1)
        depth += _kdl_brace_delta(line)
        if depth <= 0:
            in_xkb = False
    return layout, variant


def read_keyboard_layout_file(path: Path) -> tuple[str, str]:
    """Layout y variante efectivos del config de niri, con includes."""
    layout = ""
    variant = ""
    chunks: list[str] = []
    current: list[str] = []
    current_owner: Path | None = None
    for file, line in _kdl_lines_in_load_order(path):
        if current_owner is None:
            current_owner = file
        if file != current_owner:
            chunks.append("\n".join(current))
            current = []
            current_owner = file
        current.append(line)
    if current:
        chunks.append("\n".join(current))
    for chunk in chunks:
        found_layout, found_variant = read_niri_keyboard_layout(chunk)
        if found_layout:
            layout = found_layout
        if found_variant:
            variant = found_variant
    return layout, variant


def _find_keyboard_layout_file(path: Path) -> Path | None:
    owner: Path | None = None
    in_xkb = False
    depth = 0
    for file, raw in _kdl_lines_in_load_order(path):
        line = _strip_kdl_comment(raw)
        if not in_xkb:
            match = _XKB_BLOCK.search(line)
            if match is None:
                continue
            in_xkb = True
            depth = _kdl_brace_delta(line)
            if _XKB_LAYOUT_ENTRY.search(line) or _XKB_VARIANT_ENTRY.search(line):
                owner = file
            if depth <= 0:
                in_xkb = False
            continue
        if _XKB_LAYOUT_ENTRY.search(line) or _XKB_VARIANT_ENTRY.search(line):
            owner = file
        depth += _kdl_brace_delta(line)
        if depth <= 0:
            in_xkb = False
    return owner


def _replace_existing_xkb(
    lines: list[str], start: int, end: int, layout: str, variant: str
) -> list[str]:
    xkb_indent = _indent_of(lines[start])
    if end == start:
        match = _XKB_BLOCK.search(_strip_kdl_comment(lines[start]))
        prefix = lines[start][: match.start()] if match else xkb_indent
        updated = [
            f"{prefix}xkb {{",
            *_xkb_entry_lines(xkb_indent + "    ", layout, variant),
            f"{prefix}}}",
        ]
        return [*lines[:start], *updated, *lines[start + 1 :]]

    body = lines[start + 1 : end]
    inner_indent = xkb_indent + "    "
    for raw in body:
        clean = _strip_kdl_comment(raw)
        if clean.strip():
            if _XKB_LAYOUT_ENTRY.search(clean) or _XKB_VARIANT_ENTRY.search(clean):
                inner_indent = _indent_of(raw)
                break
            inner_indent = _indent_of(raw)
    layout_line = f'{inner_indent}layout "{layout}"'
    variant_line = f'{inner_indent}variant "{variant}"' if variant else None
    replacement: list[str] = []
    layout_done = False
    variant_done = False
    for raw in body:
        clean = _strip_kdl_comment(raw)
        if _XKB_LAYOUT_ENTRY.search(clean):
            if not layout_done:
                replacement.append(layout_line)
                layout_done = True
            continue
        if _XKB_VARIANT_ENTRY.search(clean):
            if variant_line is not None and not variant_done:
                replacement.append(variant_line)
                variant_done = True
            continue
        replacement.append(raw)
    if not layout_done:
        replacement.insert(0, layout_line)
    if variant_line is not None and not variant_done:
        position = replacement.index(layout_line)
        replacement.insert(position + 1, variant_line)
    return [*lines[: start + 1], *replacement, *lines[end:]]


def _insert_new_xkb(lines: list[str], layout: str, variant: str) -> list[str]:
    keyboard = _find_kdl_block(lines, _KEYBOARD_BLOCK)
    if keyboard is not None:
        start, end = keyboard
        indent = _indent_of(lines[start]) + "    "
        block = [
            f"{indent}xkb {{",
            *_xkb_entry_lines(indent + "    ", layout, variant),
            f"{indent}}}",
        ]
        if end == start:
            match = _KEYBOARD_BLOCK.search(_strip_kdl_comment(lines[start]))
            prefix = lines[start][: match.start()] if match else _indent_of(lines[start])
            updated = [f"{prefix}keyboard {{", *block, f"{prefix}}}"]
            return [*lines[:start], *updated, *lines[start + 1 :]]
        return [*lines[:end], *block, *lines[end:]]

    input_block = _find_kdl_block(lines, _INPUT_BLOCK)
    if input_block is not None:
        start, end = input_block
        indent = _indent_of(lines[start]) + "    "
        block = [
            f"{indent}keyboard {{",
            f"{indent}    xkb {{",
            *_xkb_entry_lines(indent + "        ", layout, variant),
            f"{indent}    }}",
            f"{indent}}}",
        ]
        if end == start:
            match = _INPUT_BLOCK.search(_strip_kdl_comment(lines[start]))
            prefix = lines[start][: match.start()] if match else _indent_of(lines[start])
            updated = [f"{prefix}input {{", *block, f"{prefix}}}"]
            return [*lines[:start], *updated, *lines[start + 1 :]]
        return [*lines[:end], *block, *lines[end:]]

    block = [
        "input {",
        "    keyboard {",
        "        xkb {",
        *_xkb_entry_lines("            ", layout, variant),
        "        }",
        "    }",
        "}",
    ]
    if lines and lines[-1].strip():
        return [*lines, "", *block]
    return [*lines, *block]


def set_niri_keyboard_layout(text: str, layout: str, variant: str) -> str:
    """Config con el idioma aplicado; conserva opciones y líneas ajenas."""
    lines = text.splitlines()
    xkb = _find_kdl_block(lines, _XKB_BLOCK)
    if xkb is not None:
        lines = _replace_existing_xkb(lines, xkb[0], xkb[1], layout, variant)
    else:
        lines = _insert_new_xkb(lines, layout, variant)
    return "\n".join(lines) + "\n"


def write_keyboard_layout(layout: str, variant: str) -> Path:
    """Escribe el layout en el archivo dueño (include si vive ahí)."""
    root = niri_config_path()
    target = _find_keyboard_layout_file(root) or root
    try:
        raw = target.read_text(encoding="utf-8")
    except OSError:
        raw = ""
    updated = set_niri_keyboard_layout(raw, layout, variant)
    target.parent.mkdir(parents=True, exist_ok=True)
    temporary = target.with_name(target.name + ".tmp")
    temporary.write_text(updated, encoding="utf-8")
    os.chmod(temporary, 0o644)
    os.replace(temporary, target)
    return target


def keyboard_layout_state() -> KeyboardLayoutState:
    """Estado del idioma de teclado para el JSON del subcomando."""
    configured_layout, configured_variant = read_keyboard_layout_file(niri_config_path())
    layout = configured_layout or DEFAULT_KEYBOARD_LAYOUT
    label = keyboard_layout_label(layout, configured_variant)
    return KeyboardLayoutState(
        layout=layout,
        variant=configured_variant,
        label=label,
        configured=bool(configured_layout),
        languages=keyboard_layout_catalog(),
    )


def keyboard_layout_apply(layout: str, variant: str) -> int:
    """Valida, persiste y recarga niri; 1 si la combinación o la recarga falla."""
    if not keyboard_layout_known(layout, variant):
        sys.stderr.write(f"keyboard-layout: combinación desconocida: {layout}/{variant}\n")
        return 1
    write_keyboard_layout(layout, variant)
    if reload_niri_config() != 0:
        sys.stderr.write("keyboard-layout: no se pudo recargar niri\n")
        return 1
    return 0


# --- ventanas y comportamiento (niri) ---------------------------------------

WINDOW_STYLE_INCLUDE: Final[str] = 'include "config.d/26-shell-window-style.kdl"'
_WINDOW_STYLE_FILENAME: Final[str] = "26-shell-window-style.kdl"
_DEFAULT_CORNER_RADIUS: Final[int] = 12
_DEFAULT_GAPS: Final[int] = 16
_DEFAULT_BORDER_WIDTH: Final[int] = 2
_FOCUS_FOLLOWS_LINE: Final[str] = 'focus-follows-mouse max-scroll-amount="0%"'
_HEX_COLOR: Final[re.Pattern[str]] = re.compile(r"^#[0-9a-fA-F]{6}$")
_LAYOUT_BLOCK = re.compile(r"\blayout\s*\{")
_BORDER_BLOCK = re.compile(r"\bborder\s*\{")
_INPUT_BLOCK = re.compile(r"\binput\s*\{")
_WINDOW_RULE_BLOCK = re.compile(r"\bwindow-rule\s*\{")
_GAPS_ENTRY = re.compile(r"^\s*gaps\s+(-?\d+)\s*$")
_CORNER_RADIUS_ENTRY = re.compile(
    r"^\s*geometry-corner-radius\s+(\d+(?:\.\d+)?)\s*$"
)
_BORDER_WIDTH_ENTRY = re.compile(r"^\s*width\s+(\d+)\s*$")
_BORDER_ACTIVE_ENTRY = re.compile(
    r'^\s*active-color\s+"(#[0-9a-fA-F]{6})"\s*$'
)
_FOCUS_FOLLOWS_ENTRY = re.compile(r"^\s*focus-follows-mouse(?:\s|$)")
_CENTER_SINGLE_ENTRY = re.compile(r"^\s*always-center-single-column\s*$")
_CENTER_FOCUSED_ENTRY = re.compile(
    r'^\s*center-focused-column\s+"(always|never|on-overflow)"\s*$'
)


@dataclass(frozen=True, slots=True)
class WindowStyleState:
    """Ajustes visuales de las ventanas que niri guarda en su config."""

    corner_radius: int
    gaps: int
    border_width: int
    border_auto: bool
    border_color: str
    error: str

    def as_dict(self) -> dict[str, Any]:
        return {
            "cornerRadius": self.corner_radius,
            "gaps": self.gaps,
            "borderWidth": self.border_width,
            "borderAuto": self.border_auto,
            "borderColor": self.border_color,
            "error": self.error,
        }

    def to_json(self) -> str:
        return json.dumps(self.as_dict())


@dataclass(frozen=True, slots=True)
class WindowBehaviorState:
    """Ajustes de comportamiento de las ventanas que niri guarda en su config."""

    focus_follows_mouse: bool
    center_windows: bool
    error: str

    def as_dict(self) -> dict[str, Any]:
        return {
            "focusFollowsMouse": self.focus_follows_mouse,
            "centerWindows": self.center_windows,
            "error": self.error,
        }

    def to_json(self) -> str:
        return json.dumps(self.as_dict())


def _kdl_file_chunks(path: Path) -> list[tuple[Path, list[str]]]:
    """Líneas del árbol agrupadas por archivo dueño, en orden de carga."""
    chunks: list[tuple[Path, list[str]]] = []
    current_owner: Path | None = None
    current: list[str] = []
    for file, line in _kdl_lines_in_load_order(path):
        if current_owner is None:
            current_owner = file
        if file != current_owner:
            chunks.append((current_owner, current))
            current = []
            current_owner = file
        current.append(line)
    if current_owner is not None:
        chunks.append((current_owner, current))
    return chunks


def _block_spans(
    lines: list[str],
    pattern: re.Pattern[str],
    *,
    start: int = 0,
    stop: int | None = None,
) -> list[tuple[int, int]]:
    """Pares (inicio, fin) de bloques KDL que abren con `pattern`."""
    limit = len(lines) if stop is None else stop
    spans: list[tuple[int, int]] = []
    index = start
    while index < limit:
        clean = _strip_kdl_comment(lines[index])
        if pattern.search(clean) is None:
            index += 1
            continue
        begin = index
        depth = _kdl_brace_delta(clean)
        index += 1
        if depth <= 0:
            spans.append((begin, begin))
            continue
        while index < limit and depth > 0:
            depth += _kdl_brace_delta(_strip_kdl_comment(lines[index]))
            index += 1
        spans.append((begin, index - 1))
    return spans


def _top_level_entries(
    lines: list[str], begin: int, end: int
) -> list[tuple[int, str]]:
    """Líneas de un bloque sin contar las de bloques anidados."""
    entries: list[tuple[int, str]] = []
    depth = 0
    for index in range(begin + 1, end):
        clean = _strip_kdl_comment(lines[index])
        if depth == 0:
            entries.append((index, clean))
        depth += _kdl_brace_delta(clean)
    return entries


def _chunk_layout_values(
    lines: list[str],
) -> tuple[int | None, int | None, str, str, str]:
    """gaps, ancho de borde y colores de borde que aporta un archivo."""
    gaps: int | None = None
    width: int | None = None
    active = ""
    inactive = ""
    urgent = ""
    active_entry = re.compile(r'^\s*active-color\s+"(#[0-9a-fA-F]{6})"\s*$')
    inactive_entry = re.compile(r'^\s*inactive-color\s+"(#[0-9a-fA-F]{6})"\s*$')
    urgent_entry = re.compile(r'^\s*urgent-color\s+"(#[0-9a-fA-F]{6})"\s*$')
    for layout_start, layout_end in _block_spans(lines, _LAYOUT_BLOCK):
        if layout_start == layout_end:
            continue
        for index, clean in _top_level_entries(lines, layout_start, layout_end):
            gaps_match = _GAPS_ENTRY.match(clean)
            if gaps_match:
                gaps = int(gaps_match.group(1))
        for border_start, border_end in _block_spans(
            lines, _BORDER_BLOCK, start=layout_start + 1, stop=layout_end
        ):
            if border_start == border_end:
                continue
            for index, clean in _top_level_entries(lines, border_start, border_end):
                width_match = _BORDER_WIDTH_ENTRY.match(clean)
                if width_match:
                    width = int(width_match.group(1))
                active_match = active_entry.match(clean)
                if active_match:
                    active = active_match.group(1)
                inactive_match = inactive_entry.match(clean)
                if inactive_match:
                    inactive = inactive_match.group(1)
                urgent_match = urgent_entry.match(clean)
                if urgent_match:
                    urgent = urgent_match.group(1)
    return gaps, width, active, inactive, urgent


def _read_window_style_values(
    chunks: list[tuple[Path, list[str]]],
) -> tuple[int | None, int | None, int | None, str]:
    """Radio, gaps, ancho y color activo efectivos (gana el último archivo)."""
    corner: int | None = None
    gaps: int | None = None
    width: int | None = None
    active = ""
    for _owner, lines in chunks:
        for start, end in _block_spans(lines, _WINDOW_RULE_BLOCK):
            if start == end:
                continue
            for index, clean in _top_level_entries(lines, start, end):
                match = _CORNER_RADIUS_ENTRY.match(clean)
                if match:
                    corner = int(round(float(match.group(1))))
        chunk_gaps, chunk_width, chunk_active, _inactive, _urgent = (
            _chunk_layout_values(lines)
        )
        if chunk_gaps is not None:
            gaps = chunk_gaps
        if chunk_width is not None:
            width = chunk_width
        if chunk_active:
            active = chunk_active
    return corner, gaps, width, active


def _read_behavior_values(
    chunks: list[tuple[Path, list[str]]],
) -> tuple[bool, bool]:
    focus = False
    center = False
    for _owner, lines in chunks:
        for start, end in _block_spans(lines, _INPUT_BLOCK):
            if start == end:
                continue
            if any(
                _FOCUS_FOLLOWS_ENTRY.match(clean)
                for _index, clean in _top_level_entries(lines, start, end)
            ):
                focus = True
        for start, end in _block_spans(lines, _LAYOUT_BLOCK):
            if start == end:
                continue
            for _index, clean in _top_level_entries(lines, start, end):
                if _CENTER_SINGLE_ENTRY.match(clean):
                    center = True
                else:
                    match = _CENTER_FOCUSED_ENTRY.match(clean)
                    if match:
                        center = match.group(1) == "always"
    return focus, center


def window_style_config_path(root: Path) -> Path:
    """Snippet propio del CLI que fija ancho y color del borde de niri."""
    return root.parent / "config.d" / _WINDOW_STYLE_FILENAME


def _border_override_active(path: Path) -> bool:
    """True si el snippet propio impone un color manual de borde."""
    try:
        raw = path.read_text(encoding="utf-8")
    except OSError:
        return False
    lines = raw.splitlines()
    for layout_start, layout_end in _block_spans(lines, _LAYOUT_BLOCK):
        if layout_start == layout_end:
            continue
        for border_start, border_end in _block_spans(
            lines, _BORDER_BLOCK, start=layout_start + 1, stop=layout_end
        ):
            if border_start == border_end:
                continue
            if any(
                _BORDER_ACTIVE_ENTRY.match(clean)
                for _index, clean in _top_level_entries(
                    lines, border_start, border_end
                )
            ):
                return True
    return False


def window_style_state() -> WindowStyleState:
    """Estado de ventanas de niri para el panel."""
    if detect_compositor() != "niri":
        return WindowStyleState(
            _DEFAULT_CORNER_RADIUS,
            _DEFAULT_GAPS,
            _DEFAULT_BORDER_WIDTH,
            True,
            "",
            "ventanas: sólo niri",
        )
    root = niri_config_path()
    chunks = _kdl_file_chunks(root)
    corner, gaps, width, active = _read_window_style_values(chunks)
    manual = _border_override_active(window_style_config_path(root))
    return WindowStyleState(
        corner_radius=corner if corner is not None else _DEFAULT_CORNER_RADIUS,
        gaps=gaps if gaps is not None else _DEFAULT_GAPS,
        border_width=width if width is not None else _DEFAULT_BORDER_WIDTH,
        border_auto=not manual,
        border_color=active,
        error="",
    )


def window_behavior_state() -> WindowBehaviorState:
    """Estado de comportamiento de ventanas de niri para el panel."""
    if detect_compositor() != "niri":
        return WindowBehaviorState(False, False, "comportamiento: sólo niri")
    chunks = _kdl_file_chunks(niri_config_path())
    focus, center = _read_behavior_values(chunks)
    return WindowBehaviorState(focus, center, "")


def _entry_owner(
    chunks: list[tuple[Path, list[str]]],
    block_pattern: re.Pattern[str],
    entry_pattern: re.Pattern[str],
    *,
    exclude: Path | None = None,
) -> Path | None:
    """Último archivo que aporta una entrada dentro de un bloque."""
    owner: Path | None = None
    for file, lines in chunks:
        if file == exclude:
            continue
        for start, end in _block_spans(lines, block_pattern):
            if start == end:
                continue
            if any(
                entry_pattern.match(clean)
                for _index, clean in _top_level_entries(lines, start, end)
            ):
                owner = file
    return owner


def _last_block_owner(
    chunks: list[tuple[Path, list[str]]],
    block_pattern: re.Pattern[str],
    *,
    exclude: Path | None = None,
) -> Path | None:
    owner: Path | None = None
    for file, lines in chunks:
        if file == exclude:
            continue
        if _block_spans(lines, block_pattern):
            owner = file
    return owner


def _body_indent(lines: list[str], begin: int, end: int) -> str:
    base = _indent_of(lines[begin])
    for index in range(begin + 1, end):
        raw = lines[index]
        stripped = raw.strip()
        if stripped and not stripped.startswith("//"):
            return _indent_of(raw)
    return base + "    "


def _replace_entry(
    lines: list[str],
    begin: int,
    end: int,
    pattern: re.Pattern[str],
    replacement: str,
) -> bool:
    replaced = False
    for index, clean in _top_level_entries(lines, begin, end):
        if pattern.match(clean):
            lines[index] = f"{_indent_of(lines[index])}{replacement}"
            replaced = True
    return replaced


def _remove_entries(
    lines: list[str],
    begin: int,
    end: int,
    pattern: re.Pattern[str],
) -> bool:
    indices = [
        index
        for index, clean in _top_level_entries(lines, begin, end)
        if pattern.match(clean)
    ]
    for index in reversed(indices):
        del lines[index]
    return bool(indices)


def _expand_inline_block(lines: list[str], index: int, entry: str) -> None:
    line = lines[index]
    brace = line.find("{")
    if brace < 0:
        return
    indent = _indent_of(line)
    opening = line[: brace + 1]
    lines[index : index + 1] = [opening, f"{indent}    {entry}", f"{indent}}}"]


def _insert_entry(
    lines: list[str], begin: int, end: int, entry: str
) -> None:
    indent = _body_indent(lines, begin, end)
    lines.insert(end, f"{indent}{entry}")


def set_niri_gaps(text: str, value: int) -> str:
    """Config con `layout.gaps` actualizado; crea el bloque si falta."""
    lines = text.splitlines()
    spans = _block_spans(lines, _LAYOUT_BLOCK)
    if not spans:
        if lines and lines[-1].strip():
            lines.append("")
        lines.extend(["layout {", f"    gaps {value}", "}"])
        return "\n".join(lines) + "\n"
    start, end = spans[-1]
    if start == end:
        _expand_inline_block(lines, start, f"gaps {value}")
        return "\n".join(lines) + "\n"
    if not _replace_entry(lines, start, end, _GAPS_ENTRY, f"gaps {value}"):
        _insert_entry(lines, start, end, f"gaps {value}")
    return "\n".join(lines) + "\n"


def set_niri_corner_radius(text: str, value: int) -> str:
    """Config con `geometry-corner-radius` actualizado en las reglas dadas."""
    lines = text.splitlines()
    spans = _block_spans(lines, _WINDOW_RULE_BLOCK)
    if not spans:
        if lines and lines[-1].strip():
            lines.append("")
        lines.extend(
            [
                "window-rule {",
                f"    geometry-corner-radius {value}",
                "}",
            ]
        )
        return "\n".join(lines) + "\n"
    replaced = False
    for start, end in spans:
        if start != end and _replace_entry(
            lines,
            start,
            end,
            _CORNER_RADIUS_ENTRY,
            f"geometry-corner-radius {value}",
        ):
            replaced = True
    if not replaced:
        start, end = spans[0]
        if start == end:
            _expand_inline_block(lines, start, f"geometry-corner-radius {value}")
        else:
            _insert_entry(
                lines, start, end, f"geometry-corner-radius {value}"
            )
    return "\n".join(lines) + "\n"


def set_niri_focus_follows_mouse(text: str, enabled: bool) -> str:
    """Config con `input.focus-follows-mouse` activo o retirado."""
    lines = text.splitlines()
    spans = _block_spans(lines, _INPUT_BLOCK)
    if not spans:
        if not enabled:
            return text if text.endswith("\n") or not text else f"{text}\n"
        if lines and lines[-1].strip():
            lines.append("")
        lines.extend(["input {", f"    {_FOCUS_FOLLOWS_LINE}", "}"])
        return "\n".join(lines) + "\n"
    if not enabled:
        for start, end in spans:
            if start != end:
                _remove_entries(lines, start, end, _FOCUS_FOLLOWS_ENTRY)
        return "\n".join(lines) + "\n"
    replaced = False
    for start, end in spans:
        if start != end and _replace_entry(
            lines,
            start,
            end,
            _FOCUS_FOLLOWS_ENTRY,
            _FOCUS_FOLLOWS_LINE,
        ):
            replaced = True
    if not replaced:
        start, end = spans[-1]
        if start == end:
            _expand_inline_block(lines, start, _FOCUS_FOLLOWS_LINE)
        else:
            _insert_entry(lines, start, end, _FOCUS_FOLLOWS_LINE)
    return "\n".join(lines) + "\n"


def set_niri_center_windows(text: str, enabled: bool) -> str:
    """Config con el centrado de columnas activo o en `never`."""
    lines = text.splitlines()
    spans = _block_spans(lines, _LAYOUT_BLOCK)
    if not spans:
        if not enabled:
            return text if text.endswith("\n") or not text else f"{text}\n"
        if lines and lines[-1].strip():
            lines.append("")
        lines.extend(
            [
                "layout {",
                '    center-focused-column "always"',
                "    always-center-single-column",
                "}",
            ]
        )
        return "\n".join(lines) + "\n"
    if not enabled:
        for start, end in spans:
            if start == end:
                continue
            _remove_entries(lines, start, end, _CENTER_SINGLE_ENTRY)
            if not _replace_entry(
                lines,
                start,
                end,
                _CENTER_FOCUSED_ENTRY,
                'center-focused-column "never"',
            ):
                _insert_entry(
                    lines,
                    start,
                    end,
                    'center-focused-column "never"',
                )
        return "\n".join(lines) + "\n"
    replaced_center = False
    replaced_single = False
    for start, end in spans:
        if start == end:
            continue
        if _replace_entry(
            lines,
            start,
            end,
            _CENTER_FOCUSED_ENTRY,
            'center-focused-column "always"',
        ):
            replaced_center = True
        if _replace_entry(
            lines,
            start,
            end,
            _CENTER_SINGLE_ENTRY,
            "always-center-single-column",
        ):
            replaced_single = True
    if not replaced_center or not replaced_single:
        start, end = spans[-1]
        if start == end:
            if not replaced_center:
                _expand_inline_block(
                    lines, start, 'center-focused-column "always"'
                )
            if not replaced_single:
                # La línea de cierre quedó al final tras expandir el bloque.
                _insert_entry(
                    lines,
                    start,
                    len(lines) - 1,
                    "always-center-single-column",
                )
        else:
            if not replaced_center:
                _insert_entry(
                    lines,
                    start,
                    end,
                    'center-focused-column "always"',
                )
                end += 1
            if not replaced_single:
                _insert_entry(
                    lines,
                    start,
                    end,
                    "always-center-single-column",
                )
    return "\n".join(lines) + "\n"


def _dim_hex(color: str, factor: float = 0.4) -> str:
    red = round(int(color[1:3], 16) * factor)
    green = round(int(color[3:5], 16) * factor)
    blue = round(int(color[5:7], 16) * factor)
    return f"#{red:02x}{green:02x}{blue:02x}"


def render_window_style_config(
    width: int, border_auto: bool, color: str
) -> str:
    """Snippet con ancho de borde y, si toca, color manual fijo."""
    lines = [
        "// Generado por caparazon-wm: ancho y color del borde de niri.",
        "// Se carga despues de 25-border-accent.kdl para conservar estos ajustes.",
        "layout {",
        "    border {",
        f"        width {width}",
    ]
    if not border_auto:
        active = color if _HEX_COLOR.fullmatch(color) else "#ffffff"
        lines.extend(
            [
                f'        active-color "{active}"',
                f'        inactive-color "{_dim_hex(active)}"',
                '        urgent-color "#cc4444"',
            ]
        )
    lines.extend(["    }", "}"])
    return "\n".join(lines) + "\n"


def ensure_window_style_include(root: Path) -> None:
    """Incluye el snippet de ventanas una vez, después del borde acentuado."""
    try:
        raw = root.read_text(encoding="utf-8")
    except OSError:
        raw = ""
    clean_lines = strip_kdl_comments(raw).splitlines()
    if any(line.strip() == WINDOW_STYLE_INCLUDE for line in clean_lines):
        return
    lines = raw.splitlines()
    anchors = (
        'include "config.d/25-border-accent.kdl"',
        'include "config.d/20-layout-and-overview.kdl"',
        'include "config.d/15-outputs.kdl"',
        'include "config.d/10-input-and-cursor.kdl"',
    )
    insert_at = len(lines)
    for anchor in anchors:
        for index, line in enumerate(clean_lines):
            if line.strip() == anchor:
                insert_at = index + 1
                break
        if insert_at != len(lines):
            break
    lines.insert(insert_at, WINDOW_STYLE_INCLUDE)
    trailing = "\n" if raw.endswith("\n") or not raw else ""
    _atomic_write_text(root, "\n".join(lines) + trailing)


def write_window_style_config(
    root: Path, width: int, border_auto: bool, color: str
) -> Path:
    """Persiste el snippet de ventanas y deja su include activo."""
    target = window_style_config_path(root)
    _atomic_write_text(
        target, render_window_style_config(width, border_auto, color)
    )
    ensure_window_style_include(root)
    return target


def _read_owner(target: Path) -> str:
    try:
        return target.read_text(encoding="utf-8")
    except OSError:
        return ""


def _parse_assignments(assignments: list[str]) -> dict[str, str]:
    pairs: dict[str, str] = {}
    for item in assignments:
        key, separator, raw = item.partition("=")
        if not separator or not key:
            raise ValueError(f"asignación inválida: {item}")
        pairs[key] = raw
    return pairs


def _parse_bool(value: str, key: str) -> bool:
    if value.lower() in {"true", "1", "yes", "on"}:
        return True
    if value.lower() in {"false", "0", "no", "off"}:
        return False
    raise ValueError(f"{key} debe ser true o false")


def _parse_int(value: str, key: str, minimum: int, maximum: int) -> int:
    try:
        number = int(value)
    except ValueError as exc:
        raise ValueError(f"{key} debe ser un entero") from exc
    if number < minimum or number > maximum:
        raise ValueError(f"{key} fuera de rango ({minimum}–{maximum})")
    return number


def window_style_apply(assignments: list[str]) -> int:
    """Valida, persiste y recarga los ajustes de ventanas de niri."""
    if not assignments:
        sys.stderr.write(
            "uso: caparazon-wm window-style --set clave=valor...\n"
        )
        return 2
    if detect_compositor() != "niri":
        sys.stderr.write("ventanas: sólo niri\n")
        return 1
    try:
        pairs = _parse_assignments(assignments)
        state = window_style_state()
        corner = state.corner_radius
        gaps = state.gaps
        width = state.border_width
        border_auto = state.border_auto
        color = state.border_color
        border_touched = False
        for key, raw in pairs.items():
            if key == "cornerRadius":
                corner = _parse_int(raw, key, 0, 64)
            elif key == "gaps":
                gaps = _parse_int(raw, key, 0, 256)
            elif key == "borderWidth":
                width = _parse_int(raw, key, 0, 32)
                border_touched = True
            elif key == "borderAuto":
                border_auto = _parse_bool(raw, key)
                border_touched = True
            elif key == "borderColor":
                if not _HEX_COLOR.fullmatch(raw):
                    raise ValueError(f"borderColor inválido: {raw}")
                color = raw
                border_auto = False
                border_touched = True
            else:
                raise ValueError(f"clave desconocida: {key}")
    except ValueError as exc:
        sys.stderr.write(f"window-style: {exc}\n")
        return 1
    root = niri_config_path()
    chunks = _kdl_file_chunks(root)
    if "cornerRadius" in pairs:
        owner = (
            _entry_owner(chunks, _WINDOW_RULE_BLOCK, _CORNER_RADIUS_ENTRY)
            or _last_block_owner(chunks, _WINDOW_RULE_BLOCK)
            or root
        )
        _atomic_write_text(
            owner, set_niri_corner_radius(_read_owner(owner), corner)
        )
    if "gaps" in pairs:
        owner = (
            _entry_owner(chunks, _LAYOUT_BLOCK, _GAPS_ENTRY)
            or _last_block_owner(chunks, _LAYOUT_BLOCK)
            or root
        )
        _atomic_write_text(owner, set_niri_gaps(_read_owner(owner), gaps))
    if border_touched:
        if not border_auto and not color:
            color = "#ffffff"
        if border_auto:
            color = ""
        write_window_style_config(root, width, border_auto, color)
    if reload_niri_config() != 0:
        sys.stderr.write("window-style: no se pudo recargar niri\n")
        return 1
    return 0


def window_behavior_apply(assignments: list[str]) -> int:
    """Valida, persiste y recarga el comportamiento de ventanas de niri."""
    if not assignments:
        sys.stderr.write(
            "uso: caparazon-wm window-behavior --set clave=valor...\n"
        )
        return 2
    if detect_compositor() != "niri":
        sys.stderr.write("comportamiento: sólo niri\n")
        return 1
    try:
        pairs = _parse_assignments(assignments)
        focus: bool | None = None
        center: bool | None = None
        for key, raw in pairs.items():
            if key == "focusFollowsMouse":
                focus = _parse_bool(raw, key)
            elif key == "centerWindows":
                center = _parse_bool(raw, key)
            else:
                raise ValueError(f"clave desconocida: {key}")
    except ValueError as exc:
        sys.stderr.write(f"window-behavior: {exc}\n")
        return 1
    root = niri_config_path()
    chunks = _kdl_file_chunks(root)
    if focus is not None:
        owner = (
            _entry_owner(chunks, _INPUT_BLOCK, _FOCUS_FOLLOWS_ENTRY)
            or _last_block_owner(chunks, _INPUT_BLOCK)
            or root
        )
        _atomic_write_text(
            owner,
            set_niri_focus_follows_mouse(_read_owner(owner), focus),
        )
    if center is not None:
        # El snippet generado del borde se reescribe al tocar estilo: el
        # centrado debe vivir en un layout persistente (config.d/20 o raíz).
        generated = window_style_config_path(root)
        owner = (
            _entry_owner(
                chunks, _LAYOUT_BLOCK, _CENTER_SINGLE_ENTRY, exclude=generated
            )
            or _entry_owner(
                chunks, _LAYOUT_BLOCK, _CENTER_FOCUSED_ENTRY, exclude=generated
            )
            or _last_block_owner(chunks, _LAYOUT_BLOCK, exclude=generated)
            or root
        )
        _atomic_write_text(
            owner,
            set_niri_center_windows(_read_owner(owner), center),
        )
    if reload_niri_config() != 0:
        sys.stderr.write("window-behavior: no se pudo recargar niri\n")
        return 1
    return 0


# --- configuración de outputs -------------------------------------------------


@dataclass(frozen=True, slots=True)
class OutputBlock:
    """Bloque `output` persistido en config.d/15-outputs.kdl."""

    name: str
    mode: str
    scale: float
    transform: str
    x: int
    y: int
    primary: bool
    vrr: bool


OUTPUTS_INCLUDE: Final[str] = 'include "config.d/15-outputs.kdl"'
_VALID_TRANSFORMS: Final[frozenset[str]] = frozenset(
    {"normal", "90", "180", "270", "flipped", "flipped-90", "flipped-180", "flipped-270"}
)
_OUTPUT_START = re.compile(r'^\s*output\s+"([^"]+)"\s*\{')
_MODE_ENTRY = re.compile(r'\bmode\s+"([^"]*)"')
_SCALE_ENTRY = re.compile(r"\bscale\s+(-?\d+(?:\.\d+)?)")
_TRANSFORM_ENTRY = re.compile(r'\btransform\s+"([^"]*)"')
_POSITION_ENTRY = re.compile(r"\bposition\s+x=(-?\d+)\s+y=(-?\d+)")
_FOCUS_ENTRY = re.compile(r"\bfocus-at-startup\b")
_VRR_ENTRY = re.compile(r"\bvariable-refresh-rate\b")


def output_config_path(root: Path) -> Path:
    """Archivo propio de outputs, hermano del config principal."""
    return root.parent / "config.d" / "15-outputs.kdl"


def strip_kdl_comments(text: str) -> str:
    """Comenta fuera del KDL conservando saltos y contenido entre comillas."""
    chars = list(text)
    index = 0
    in_string = False
    escaped = False
    while index < len(chars):
        char = chars[index]
        if in_string:
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                in_string = False
            index += 1
            continue
        if char == '"':
            in_string = True
            index += 1
            continue
        if char == "/" and index + 1 < len(chars):
            following = chars[index + 1]
            if following == "/":
                while index < len(chars) and chars[index] != "\n":
                    chars[index] = " "
                    index += 1
                continue
            if following == "-":
                while index < len(chars) and chars[index] != "\n":
                    chars[index] = " "
                    index += 1
                continue
            if following == "*":
                chars[index] = " "
                chars[index + 1] = " "
                index += 2
                while (
                    index < len(chars)
                    and not (chars[index] == "*" and index + 1 < len(chars) and chars[index + 1] == "/")
                ):
                    if chars[index] != "\n":
                        chars[index] = " "
                    index += 1
                if index + 1 < len(chars):
                    chars[index] = " "
                    chars[index + 1] = " "
                    index += 2
                continue
        index += 1
    return "".join(chars)


def find_output_blocks(text: str) -> list[tuple[str, str]]:
    """Bloques `output` activos: [(nombre, texto del bloque)]."""
    clean = strip_kdl_comments(text)
    lines = clean.splitlines()
    blocks: list[tuple[str, str]] = []
    index = 0
    while index < len(lines):
        match = _OUTPUT_START.match(lines[index])
        if match is None:
            index += 1
            continue
        depth = _kdl_brace_delta(lines[index])
        body = [lines[index]]
        index += 1
        while index < len(lines) and depth > 0:
            depth += _kdl_brace_delta(lines[index])
            body.append(lines[index])
            index += 1
        blocks.append((match.group(1), "\n".join(body)))
    return blocks


def read_output_configs(path: Path) -> dict[str, OutputBlock]:
    """Outputs guardados en un archivo KDL; archivo ausente equivale a vacío."""
    try:
        text = path.read_text(encoding="utf-8")
    except OSError:
        return {}
    blocks: dict[str, OutputBlock] = {}
    for name, body in find_output_blocks(text):
        mode_match = _MODE_ENTRY.search(body)
        scale_match = _SCALE_ENTRY.search(body)
        transform_match = _TRANSFORM_ENTRY.search(body)
        position_match = _POSITION_ENTRY.search(body)
        try:
            scale = float(scale_match.group(1)) if scale_match else 1.0
        except ValueError:
            scale = 1.0
        try:
            x = int(position_match.group(1)) if position_match else 0
            y = int(position_match.group(2)) if position_match else 0
        except ValueError:
            x, y = 0, 0
        blocks[name] = OutputBlock(
            name=name,
            mode=mode_match.group(1) if mode_match else "",
            scale=scale,
            transform=transform_match.group(1) if transform_match else "normal",
            x=x,
            y=y,
            primary=_FOCUS_ENTRY.search(body) is not None,
            vrr=_VRR_ENTRY.search(body) is not None,
        )
    return blocks


def configured_primary_output(outs: dict[str, Any]) -> str:
    """Monitor con `focus-at-startup` que sigue conectado; "" si no hay."""
    blocks = read_output_configs(output_config_path(niri_config_path()))
    for name, block in blocks.items():
        if block.primary and name in outs:
            return name
    return ""


def format_scale(value: float) -> str:
    """`1` para escalas enteras; decimal compacto para el resto."""
    number = float(value)
    return str(int(number)) if number.is_integer() else str(number)


def render_output_configs(blocks: dict[str, OutputBlock]) -> str:
    """Texto KDL de los bloques en el orden recibido."""
    lines: list[str] = []
    for name, block in blocks.items():
        lines.extend(
            [
                f'output "{name}" {{',
                f'    mode "{block.mode}"',
                f"    scale {format_scale(block.scale)}",
                f'    transform "{block.transform}"',
                f"    position x={block.x} y={block.y}",
            ]
        )
        if block.primary:
            lines.append("    focus-at-startup")
        if block.vrr:
            lines.append("    variable-refresh-rate")
        lines.append("}")
    if not lines:
        return ""
    return "\n".join(lines) + "\n"


def _atomic_write_text(path: Path, text: str) -> Path:
    """Escritura atómica con permisos 0644, igual que temas e iconos."""
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".tmp")
    temporary.write_text(text, encoding="utf-8")
    os.chmod(temporary, 0o644)
    os.replace(temporary, path)
    return path


def ensure_outputs_include(root: Path) -> None:
    """Añade el include de outputs una sola vez al config principal."""
    try:
        raw = root.read_text(encoding="utf-8")
    except OSError:
        raw = ""
    clean_lines = strip_kdl_comments(raw).splitlines()
    if any(line.strip() == OUTPUTS_INCLUDE for line in clean_lines):
        return
    lines = raw.splitlines()
    insert_at = len(lines)
    for index, line in enumerate(clean_lines):
        if line.strip() == 'include "config.d/10-input-and-cursor.kdl"':
            insert_at = index + 1
            break
    lines.insert(insert_at, OUTPUTS_INCLUDE)
    trailing = "\n" if raw.endswith("\n") or not raw else ""
    _atomic_write_text(root, "\n".join(lines) + trailing)


def write_output_configs(root: Path, blocks: dict[str, OutputBlock]) -> Path:
    """Persiste los bloques y deja el include activo en config.kdl."""
    target = output_config_path(root)
    _atomic_write_text(target, render_output_configs(blocks))
    ensure_outputs_include(root)
    return target


def foreign_output_files(root: Path) -> list[Path]:
    """Archivos del árbol KDL con bloques `output` fuera del propio archivo."""
    own = output_config_path(root).resolve()
    grouped: dict[Path, list[str]] = {}
    order: list[Path] = []
    for file, line in _kdl_lines_in_load_order(root):
        try:
            resolved = file.resolve()
        except OSError:
            resolved = file
        if resolved == own:
            continue
        if resolved not in grouped:
            grouped[resolved] = []
            order.append(resolved)
        grouped[resolved].append(line)
    return [path for path in order if find_output_blocks("\n".join(grouped[path]))]


@dataclass(frozen=True, slots=True)
class MonitorOutputState:
    """Estado serializable de una salida conectada."""

    name: str
    label: str
    make: str
    model: str
    serial: str
    primary: bool
    primary_configured: bool
    mode: str
    modes: tuple[dict[str, Any], ...]
    transform: str
    x: int
    y: int

    def as_dict(self) -> dict[str, Any]:
        return {
            "name": self.name,
            "label": self.label,
            "make": self.make,
            "model": self.model,
            "serial": self.serial,
            "primary": self.primary,
            "primary_configured": self.primary_configured,
            "mode": self.mode,
            "modes": [dict(item) for item in self.modes],
            "transform": self.transform,
            "x": self.x,
            "y": self.y,
        }

    def to_json(self) -> str:
        return json.dumps(self.as_dict())


@dataclass(frozen=True, slots=True)
class MonitorState:
    """Estado completo del subcomando `monitors`."""

    outputs: tuple[MonitorOutputState, ...]
    configured: bool
    error: str

    def as_dict(self) -> dict[str, Any]:
        return {
            "outputs": [output.as_dict() for output in self.outputs],
            "configured": self.configured,
            "error": self.error,
        }

    def to_json(self) -> str:
        return json.dumps(self.as_dict())


def _niri_mode_entries(raw: Any, current: Any) -> tuple[tuple[dict[str, Any], ...], str]:
    """Modos disponibles y etiqueta del modo actual."""
    entries: list[dict[str, Any]] = []
    current_label = ""
    modes = raw if isinstance(raw, list) else []
    for index, item in enumerate(modes):
        mode = item if isinstance(item, dict) else {}
        label = mode_label(
            mode.get("width", 0),
            mode.get("height", 0),
            mode.get("refresh_rate", 0),
        )
        is_current = current == index or (isinstance(current, dict) and current is mode)
        entries.append(
            {
                "label": label,
                "preferred": bool(mode.get("is_preferred", False)),
                "current": is_current,
            }
        )
        if is_current:
            current_label = label
    return tuple(entries), current_label


def monitor_state() -> MonitorState:
    """Estado de monitores de niri; error contractual si el compositor es KDE."""
    if detect_compositor() != "niri":
        return MonitorState((), False, "monitores: sólo niri")
    niri = shutil.which("niri")
    if not niri:
        return MonitorState((), False, "monitores: niri no disponible")
    probe = run([niri, "msg", "--json", "outputs"])
    if probe.returncode != 0:
        return MonitorState((), False, "monitores: no se pudo consultar niri")
    outs = _niri_outputs_map(probe.stdout)
    configured_primary = configured_primary_output(outs)
    primary = configured_primary or primary_output_niri_fallback(outs)
    configured = output_config_path(niri_config_path()).is_file()
    outputs: list[MonitorOutputState] = []
    for name, info in outs.items():
        if not _niri_output_enabled(info):
            continue
        source = info if isinstance(info, dict) else {}
        logical_value = source.get("logical")
        logical: dict[str, Any] = logical_value if isinstance(logical_value, dict) else {}
        make = str(source.get("make") or "")
        model = str(source.get("model") or "")
        serial = str(source.get("serial") or "")
        label = f"{model} ({make})" if make else model
        if not label:
            label = str(name)
        modes, current_mode_label = _niri_mode_entries(
            source.get("modes", []), source.get("current_mode")
        )
        transform = normalize_transform(
            str(logical.get("transform") or source.get("transform") or "normal")
        )
        x, y = _niri_output_position(source)
        outputs.append(
            MonitorOutputState(
                name=str(name),
                label=label,
                make=make,
                model=model,
                serial=serial,
                primary=str(name) == primary,
                primary_configured=str(name) == configured_primary,
                mode=current_mode_label,
                modes=modes,
                transform=transform,
                x=int(x),
                y=int(y),
            )
        )
    return MonitorState(tuple(outputs), configured, "")


def build_monitor_blocks(
    payload: Any,
    outs: dict[str, Any],
    existing: dict[str, OutputBlock],
) -> dict[str, OutputBlock]:
    """Valida el payload del panel y construye los bloques en orden estable."""
    if not isinstance(payload, dict):
        raise ValueError("payload debe ser un objeto")
    primary = payload.get("primary")
    if not isinstance(primary, str) or not primary:
        raise ValueError("falta primary")
    requested = payload.get("outputs")
    if not isinstance(requested, list):
        raise ValueError("outputs debe ser una lista")
    requested_names: set[str] = set()
    blocks: dict[str, OutputBlock] = {}
    for item in requested:
        if not isinstance(item, dict):
            raise ValueError("cada salida debe ser un objeto")
        name = item.get("name")
        if not isinstance(name, str) or not name:
            raise ValueError("falta el nombre de la salida")
        if name in requested_names:
            raise ValueError(f"nombre de salida duplicado: {name}")
        requested_names.add(name)
        info = outs.get(name)
        if not isinstance(info, dict) or not _niri_output_enabled(info):
            raise ValueError(f"salida desconocida o desconectada: {name}")
        mode = item.get("mode")
        if not isinstance(mode, str) or not mode:
            raise ValueError(f"falta el modo de {name}")
        available = {
            mode_label(
                entry.get("width", 0),
                entry.get("height", 0),
                entry.get("refresh_rate", 0),
            )
            for entry in (info.get("modes") or [])
            if isinstance(entry, dict)
        }
        if mode not in available:
            raise ValueError(f"modo no disponible: {mode}")
        raw_transform = item.get("transform")
        if not isinstance(raw_transform, str):
            raise ValueError(f"transformación no válida: {raw_transform}")
        transform = normalize_transform(raw_transform)
        if transform not in _VALID_TRANSFORMS:
            raise ValueError(f"transformación no válida: {raw_transform}")
        x = item.get("x")
        y = item.get("y")
        if (
            not isinstance(x, int)
            or isinstance(x, bool)
            or not isinstance(y, int)
            or isinstance(y, bool)
        ):
            raise ValueError(f"x e y deben ser enteros: {name}")
        logical_value = info.get("logical")
        logical = logical_value if isinstance(logical_value, dict) else {}
        scale_value = logical.get("scale", info.get("scale", 1.0))
        scale = _as_float(scale_value)
        if scale <= 0:
            scale = 1.0
        blocks[name] = OutputBlock(
            name=name,
            mode=mode,
            scale=scale,
            transform=transform,
            x=x,
            y=y,
            primary=name == primary,
            vrr=bool(info.get("vrr_enabled", False)),
        )
    if primary not in requested_names:
        raise ValueError(f"primary ausente en outputs: {primary}")
    ordered: dict[str, OutputBlock] = {}
    if primary in blocks:
        ordered[primary] = blocks[primary]
    for name, block in blocks.items():
        if name != primary:
            ordered[name] = block
    for name, block in existing.items():
        if name not in requested_names:
            ordered[name] = replace(block, primary=False)
    return ordered


def monitor_apply(payload_json: str) -> int:
    """Persiste, recarga y enfoca la salida principal elegida en el panel."""
    if detect_compositor() != "niri":
        sys.stderr.write("monitores: sólo niri\n")
        return 1
    try:
        payload = json.loads(payload_json)
    except json.JSONDecodeError as exc:
        sys.stderr.write(f"monitores: JSON inválido: {exc}\n")
        return 1
    niri = shutil.which("niri")
    if not niri:
        sys.stderr.write("monitores: niri no disponible\n")
        return 1
    probe = run([niri, "msg", "--json", "outputs"])
    if probe.returncode != 0:
        sys.stderr.write("monitores: no se pudo consultar niri\n")
        return 1
    outs = _niri_outputs_map(probe.stdout)
    root = niri_config_path()
    foreign = foreign_output_files(root)
    if foreign:
        paths = ", ".join(str(path) for path in foreign)
        sys.stderr.write(
            f"monitores: bloques output fuera de config.d/15-outputs.kdl: {paths}\n"
        )
        return 1
    existing = read_output_configs(output_config_path(root))
    try:
        blocks = build_monitor_blocks(payload, outs, existing)
    except ValueError as exc:
        sys.stderr.write(f"monitores: {exc}\n")
        return 1
    primary = str(payload["primary"])
    write_output_configs(root, blocks)
    if reload_niri_config() != 0:
        sys.stderr.write("monitores: no se pudo recargar niri\n")
        return 1
    focus = run([niri, "msg", "action", "focus-monitor", primary])
    if focus.returncode != 0:
        sys.stderr.write(f"monitores: no se pudo enfocar {primary}\n")
        return 1
    return 0


APP_THEME_TOKENS: Final[tuple[tuple[str, str], ...]] = (
    ("surface", "surface"),
    ("surfaceContainerLowest", "surface_container_lowest"),
    ("surfaceContainerLow", "surface_container_low"),
    ("surfaceContainer", "surface_container"),
    ("surfaceContainerHigh", "surface_container_high"),
    ("surfaceContainerHighest", "surface_container_highest"),
    ("fgSurface", "on_surface"),
    ("fgSurfaceVariant", "on_surface_variant"),
    ("outline", "outline"),
    ("outlineVariant", "outline_variant"),
    ("primary", "primary"),
    ("fgPrimary", "on_primary"),
    ("secondary", "secondary"),
    ("tertiary", "tertiary"),
    ("error", "error"),
    ("errorContainer", "error_container"),
    ("fgErrorContainer", "on_error_container"),
)

APP_THEME_STYLES: Final[tuple[str, ...]] = (
    "material",
    "oled",
    "perla",
    "ghost",
    "mamba-negra",
    "liquid-glass",
    "comic",
    "vidrio-mamba",
    "tinta-mamba",
    "cristal-anime",
    "mamba-anime",
    "pixel",
    "pixel-mamba",
    "neon",
    "acuarela",
    "acuarela-mamba",
    "crt",
    "tela",
    "tela-mamba",
    "nebula",
    "nebula-mamba",
    "nevada",
    "nevada-mamba",
)
# Los hex pueden venir en mayúsculas: las paletas con superficies fijas
# (#FAF9F6, #0F0F0F...) las escribe el motor tal cual.
APP_THEME_HEX_RE: Final[re.Pattern[str]] = re.compile(r"^#[0-9a-fA-F]{6}$")
APP_THEME_OWN_OUTPUTS: Final[dict[str, str]] = {
    "caparazon-app-gtk3": ".config/gtk-3.0/colors.css",
    "caparazon-app-gtk4": ".config/gtk-4.0/colors.css",
    "caparazon-app-qt5ct": ".config/qt5ct/colors/matugen.conf",
    "caparazon-app-qt6ct": ".config/qt6ct/colors/matugen.conf",
    "caparazon-app-kvantum-config": ".config/Kvantum/matugen/matugen.kvconfig",
    "caparazon-app-kvantum-svg": ".config/Kvantum/matugen/matugen.svg",
}
APP_THEME_APP_OUTPUTS: Final[dict[str, str]] = {
    "cava-matugen": ".cache/matugen-cava-snippet",
    "ghostty-matugen": ".config/ghostty/theme",
    "heroic-matugen": ".config/heroic/themes/dinamico.css",
    "kate-matugen": ".local/share/org.kde.syntax-highlighting/themes/dinamico.theme",
    "kitty-matugen": ".config/kitty/theme.conf",
    "konsole-matugen": ".local/share/konsole/Dinamico.colorscheme",
    "steam-matugen": (
        ".local/share/Steam/millennium/themes/Material-Theme/css/main/colors/"
        "matugen.css"
    ),
    "zen-matugen": ".cache/matugen-zen-kde-accent.css",
}


@dataclass(frozen=True, slots=True)
class AppThemePaths:
    home: Path
    config_home: Path
    cache_home: Path
    data_home: Path
    style_file: Path
    palette_file: Path
    selection_file: Path
    templates_dir: Path
    descriptors_dir: Path
    matugen_config: Path
    engine_source: Path


def app_theme_paths(environ: Mapping[str, str]) -> AppThemePaths:
    home = Path(environ.get("HOME", Path.home()))
    config_home = Path(environ.get("XDG_CONFIG_HOME", home / ".config"))
    cache_home = Path(environ.get("XDG_CACHE_HOME", home / ".cache"))
    data_home = Path(environ.get("XDG_DATA_HOME", home / ".local/share"))
    style = app_theme_read_style(config_home / "caparazon" / "style.json")
    palette_name = {
        "material": "colors.json",
        "oled": "colors-oled.json",
        "perla": "colors-perla.json",
        "ghost": "colors-ghost.json",
        "mamba-negra": "colors-mamba-negra.json",
        "liquid-glass": "colors-liquid-glass.json",
        "comic": "colors-comic.json",
        "vidrio-mamba": "colors-vidrio-mamba.json",
        "tinta-mamba": "colors-tinta-mamba.json",
        "cristal-anime": "colors-cristal-anime.json",
        "mamba-anime": "colors-mamba-anime.json",
        "pixel": "colors-pixel.json",
        "pixel-mamba": "colors-pixel-mamba.json",
        "neon": "colors-neon.json",
        "acuarela": "colors-acuarela.json",
        "acuarela-mamba": "colors-acuarela-mamba.json",
        "crt": "colors-crt.json",
        "tela": "colors-tela.json",
        "tela-mamba": "colors-tela-mamba.json",
        "nebula": "colors-nebula.json",
        "nebula-mamba": "colors-nebula-mamba.json",
        "nevada": "colors-nevada.json",
        "nevada-mamba": "colors-nevada-mamba.json",
    }[style]
    return AppThemePaths(
        home=home,
        config_home=config_home,
        cache_home=cache_home,
        data_home=data_home,
        style_file=config_home / "caparazon" / "style.json",
        palette_file=cache_home / "caparazon" / palette_name,
        selection_file=config_home / "caparazon" / "app-theme.json",
        templates_dir=config_home / "caparazon" / "app-theme" / "templates",
        descriptors_dir=config_home / "caparazon" / "app-theme" / "templates.d",
        matugen_config=cache_home / "caparazon" / "app-theme" / "matugen.toml",
        engine_source=Path(
            environ.get("ACCENT_THEME_SOURCE", data_home / "accent-theme" / "source")
        ),
    )


def app_theme_read_style(path: Path) -> str:
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError, TypeError):
        return "material"
    style = payload.get("style") if isinstance(payload, dict) else None
    return style if style in APP_THEME_STYLES else "material"


def app_theme_read_palette(path: Path) -> tuple[dict[str, str], str]:
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError, TypeError) as error:
        return {}, f"paleta no disponible: {error}"
    if not isinstance(payload, dict):
        return {}, "paleta inválida: se esperaba un objeto JSON"
    errors: list[str] = []
    palette: dict[str, str] = {}
    for name, _ in APP_THEME_TOKENS:
        value = payload.get(name)
        if not isinstance(value, str) or APP_THEME_HEX_RE.fullmatch(value) is None:
            errors.append(f"{name} inválido")
        else:
            palette[name] = value.lower()
    return palette, ("paleta inválida: " + ", ".join(errors)) if errors else ""


def app_theme_read_selection(path: Path) -> tuple[str, str]:
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
    except (OSError, ValueError, TypeError):
        return "", "selección no disponible"
    token = payload.get("token") if isinstance(payload, dict) else None
    if not isinstance(token, str) or token not in dict(APP_THEME_TOKENS):
        return "", "selección inválida"
    return token, ""


class AppThemeError(RuntimeError):
    pass


@dataclass(frozen=True, slots=True)
class AppThemeEngine:
    accent: ModuleType
    matugen: ModuleType
    registry: ModuleType
    apps: ModuleType
    live: ModuleType


def load_app_theme_engine(paths: AppThemePaths) -> AppThemeEngine:
    source = paths.engine_source / "src"
    if not source.is_dir():
        raise AppThemeError("motor accent-theme no disponible")
    source_text = str(source)
    if source_text not in sys.path:
        sys.path.insert(0, source_text)
    for name in tuple(sys.modules):
        if name == "accent_theme" or name.startswith("accent_theme."):
            del sys.modules[name]
    importlib.invalidate_caches()
    try:
        accent = importlib.import_module("accent_theme.accent")
        matugen = importlib.import_module("accent_theme.matugen")
        registry = importlib.import_module("accent_theme.registry")
        apps = importlib.import_module("accent_theme.apps")
        live = importlib.import_module("accent_theme.live")
    except (ImportError, OSError, AttributeError) as error:
        raise AppThemeError(f"motor accent-theme no disponible: {error}") from error
    return AppThemeEngine(
        accent=accent,
        matugen=matugen,
        registry=registry,
        apps=apps,
        live=live,
    )


def app_theme_engine_available(paths: AppThemePaths, environ: Mapping[str, str]) -> bool:
    try:
        engine = load_app_theme_engine(paths)
        return engine.matugen.find_matugen(environ) is not None
    except (AppThemeError, ImportError, OSError, AttributeError):
        return False


def app_theme_load_registrations(
    engine: AppThemeEngine, paths: AppThemePaths
) -> tuple[Any, ...]:
    registrations: list[Any] = []
    names: dict[str, Path] = {}
    own_root = paths.templates_dir.resolve(strict=False)
    for descriptor_path in sorted(paths.descriptors_dir.glob("*.toml")):
        descriptor = engine.registry.parse_descriptor(descriptor_path)
        name = descriptor.name
        relative_output = APP_THEME_OWN_OUTPUTS.get(name)
        if relative_output is None:
            raise AppThemeError(f"descriptor propio no permitido: {name}")
        input_path = engine.registry.expand_home_path(descriptor.input_path, paths.home)
        output_path = engine.registry.expand_home_path(descriptor.output_path, paths.home)
        expected_output = (paths.home / relative_output).resolve(strict=False)
        if output_path != expected_output:
            raise AppThemeError(f"salida no permitida: {name}")
        if not input_path.is_file() or not input_path.is_relative_to(own_root):
            raise AppThemeError(f"input no válido: {name}")
        if name in names:
            raise AppThemeError(f"descriptor duplicado: {name}")
        names[name] = descriptor_path
        registrations.append(
            engine.registry.TemplateRegistration(
                name=name,
                input_path=input_path,
                output_path=output_path,
                saturation=descriptor.saturation,
            )
        )
    external_dir = paths.config_home / "accent-theme" / "templates.d"
    for descriptor_path in sorted(external_dir.glob("*.toml")):
        descriptor = engine.registry.parse_descriptor(descriptor_path)
        name = descriptor.name
        relative_output = APP_THEME_APP_OUTPUTS.get(name)
        if relative_output is None:
            continue
        input_path = engine.registry.expand_home_path(descriptor.input_path, paths.home)
        output_path = engine.registry.expand_home_path(descriptor.output_path, paths.home)
        expected_output = (paths.home / relative_output).resolve(strict=False)
        if output_path != expected_output:
            raise AppThemeError(f"salida no permitida: {name}")
        if not input_path.is_file():
            raise AppThemeError(f"input no válido: {name}")
        if name in names:
            raise AppThemeError(f"descriptor duplicado: {name}")
        names[name] = descriptor_path
        registrations.append(
            engine.registry.TemplateRegistration(
                name=name,
                input_path=input_path,
                output_path=output_path,
                saturation=descriptor.saturation,
            )
        )
    return tuple(registrations)


def app_theme_render_config(
    registrations: tuple[Any, ...], paths: AppThemePaths, engine: AppThemeEngine
) -> str:
    rendered = engine.registry.render_matugen_config(registrations)
    _atomic_write_text(paths.matugen_config, rendered)
    return rendered


@dataclass(frozen=True, slots=True)
class AppThemeToken:
    name: str
    hex: str

    def to_json(self) -> dict[str, str]:
        return {"name": self.name, "hex": self.hex}


@dataclass(frozen=True, slots=True)
class AppThemeState:
    style: str
    selected: str
    engineAvailable: bool
    tokens: tuple[AppThemeToken, ...]
    error: str

    def to_json(self) -> str:
        return json.dumps(
            {
                "style": self.style,
                "selected": self.selected,
                "engineAvailable": self.engineAvailable,
                "tokens": [token.to_json() for token in self.tokens],
                "error": self.error,
            },
            ensure_ascii=False,
        )


def app_theme_accent(hex_value: str, engine: AppThemeEngine) -> Any:
    return engine.accent.Accent(
        red=int(hex_value[1:3], 16),
        green=int(hex_value[3:5], 16),
        blue=int(hex_value[5:7], 16),
    )


def app_theme_publish_outputs(registrations: tuple[Any, ...]) -> tuple[str, ...]:
    staging_paths = [registration.staging_path for registration in registrations]
    missing = [str(path) for path in staging_paths if not path.is_file()]
    if missing:
        raise AppThemeError("faltan salidas: " + ", ".join(missing))
    published: list[str] = []
    try:
        for registration in registrations:
            output = registration.output_path
            output.parent.mkdir(parents=True, exist_ok=True)
            os.replace(registration.staging_path, output)
            published.append(str(output))
    finally:
        for path in staging_paths:
            path.unlink(missing_ok=True)
    return tuple(published)


def app_theme_serialize_results(items: object) -> list[dict[str, str]]:
    if not isinstance(items, (list, tuple)):
        return []
    return [
        {
            "app": str(getattr(item, "app", "")),
            "status": str(getattr(item, "status", "")),
            "detail": str(getattr(item, "detail", "")),
        }
        for item in items
    ]


def app_theme_apply(token: str, environ: Mapping[str, str] | None = None) -> int:
    env = dict(os.environ if environ is None else environ)
    if detect_compositor() != "niri":
        sys.stderr.write("app-theme: sólo niri\n")
        return 1
    if token not in dict(APP_THEME_TOKENS):
        sys.stderr.write(f"app-theme: token inválido: {token}\n")
        return 1
    paths = app_theme_paths(env)
    palette, error = app_theme_read_palette(paths.palette_file)
    if error:
        sys.stderr.write(f"app-theme: {error}\n")
        return 1
    hex_value = palette[token]
    if APP_THEME_HEX_RE.fullmatch(hex_value) is None:
        sys.stderr.write(f"app-theme: paleta inválida: {token}\n")
        return 1
    if not app_theme_engine_available(paths, env):
        sys.stderr.write("app-theme: motor accent-theme no disponible\n")
        return 1
    registrations: tuple[Any, ...] = ()
    try:
        engine = load_app_theme_engine(paths)
        binary = engine.matugen.find_matugen(dict(env))
        if binary is None:
            raise AppThemeError("matugen no disponible")
        registrations = app_theme_load_registrations(engine, paths)
        _ = app_theme_render_config(registrations, paths, engine)
        tokens = engine.matugen.invoke_matugen(binary, hex_value, paths.matugen_config)
        outputs = app_theme_publish_outputs(registrations)
        accent = app_theme_accent(hex_value, engine)
        app_paths = engine.apps.AppPaths.from_environment(dict(env))
        apps = engine.apps.apply_app_integrations(
            app_paths, accent, tokens.app_environment()
        )
        live_paths = engine.live.LivePaths.from_environment(dict(env))
        live = engine.live.apply_live_integrations(live_paths, hex_value, dict(env))
        _atomic_write_text(
            paths.selection_file, json.dumps({"token": token}) + "\n"
        )
    except (
        AppThemeError,
        ImportError,
        OSError,
        ValueError,
        TypeError,
        AttributeError,
        RuntimeError,
    ) as failure:
        for registration in registrations:
            registration.staging_path.unlink(missing_ok=True)
        sys.stderr.write(f"app-theme: {failure}\n")
        return 1
    print(
        json.dumps(
            {
                "style": app_theme_read_style(paths.style_file),
                "token": token,
                "hex": hex_value,
                "outputs": list(outputs),
                "apps": app_theme_serialize_results(apps),
                "live": app_theme_serialize_results(live),
            },
            ensure_ascii=False,
        )
    )
    return 0


def app_theme_state(environ: Mapping[str, str] | None = None) -> AppThemeState:
    env = dict(os.environ if environ is None else environ)
    paths = app_theme_paths(env)
    palette, error = app_theme_read_palette(paths.palette_file)
    selected, _ = app_theme_read_selection(paths.selection_file)
    tokens = tuple(
        AppThemeToken(name, palette.get(name, "") if not error else "")
        for name, _ in APP_THEME_TOKENS
    )
    return AppThemeState(
        style=app_theme_read_style(paths.style_file),
        selected=selected,
        engineAvailable=app_theme_engine_available(paths, env),
        tokens=tokens,
        error=error,
    )


# --- theme status (sólo lectura) ---------------------------------------------


def theme_state_path(environ: Mapping[str, str]) -> Path:
    """Ruta del estado que publica el motor accent-theme."""
    home = Path(environ.get("HOME", str(Path.home()))).expanduser()
    cache_home = Path(environ.get("XDG_CACHE_HOME", home / ".cache")).expanduser()
    return cache_home / "accent-theme" / "niri-state.json"


def theme_status(environ: Mapping[str, str]) -> str:
    """Devuelve el estado del tema automático sin modificar nada.

    Nunca lanza: si el motor aún no publicó estado responde
    ``status: missing`` y si el archivo está corrupto ``status: invalid``.
    """
    path = theme_state_path(environ)
    try:
        raw = path.read_text(encoding="utf-8")
    except OSError:
        return json.dumps({"source": None, "status": "missing", "path": str(path)})
    try:
        decoded = json.loads(raw)
    except json.JSONDecodeError:
        return json.dumps({"source": None, "status": "invalid", "path": str(path)})
    if not isinstance(decoded, dict):
        return json.dumps({"source": None, "status": "invalid", "path": str(path)})
    state: dict[str, object] = {str(key): value for key, value in decoded.items()}
    state.setdefault("status", "ok")
    state["path"] = str(path)
    return json.dumps(state)


# --- sincronización con KDE ---------------------------------------------------


def _config_home() -> Path:
    """El directorio de configuración del usuario."""
    xdg = os.environ.get("XDG_CONFIG_HOME")
    if xdg:
        return Path(xdg)
    return Path.home() / ".config"


def _ini_value(text: str, section: str, key: str) -> str:
    """Valor de una clave dentro de una sección de un INI."""
    current = ""
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            current = line[1:-1].strip().lower()
            continue
        if current != section.lower():
            continue
        name, separator, value = line.partition("=")
        if separator and name.strip().lower() == key.lower():
            return value.strip()
    return ""


def read_kde_themes(path: Path) -> tuple[str, str]:
    """Tema de iconos y de cursor que KDE tiene escritos."""
    try:
        text = path.read_text(encoding="utf-8")
    except OSError:
        return ("", "")
    return (
        _ini_value(text, "icons", "theme"),
        _ini_value(text, "cursor", "theme"),
    )


def write_gtk_setting(path: Path, key: str, value: str) -> None:
    """Escribe una clave del apartado [Settings] de GTK sin tocar el resto."""
    try:
        raw = path.read_text(encoding="utf-8")
    except OSError:
        raw = ""
    lines = raw.splitlines()
    section_index = -1
    for index, line in enumerate(lines):
        stripped = line.strip()
        if stripped.startswith("[") and stripped.endswith("]"):
            if stripped[1:-1].strip().lower() == "settings":
                section_index = index
                break
    if section_index < 0:
        lines = ["[Settings]"]
        section_index = 0
    replaced = False
    for index in range(section_index + 1, len(lines)):
        stripped = lines[index].strip()
        if stripped.startswith("[") and stripped.endswith("]"):
            break
        name, separator, _ = stripped.partition("=")
        if separator and name.strip() == key:
            lines[index] = f"{key}={value}"
            replaced = True
            break
    if not replaced:
        lines.insert(section_index + 1, f"{key}={value}")
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + ".tmp")
    temporary.write_text("\n".join(lines) + "\n", encoding="utf-8")
    os.chmod(temporary, 0o644)
    os.replace(temporary, path)


def write_gtk_themes(key: str, value: str) -> None:
    """Propaga un tema a GTK 3 y GTK 4."""
    config_home = _config_home()
    for version in ("gtk-3.0", "gtk-4.0"):
        write_gtk_setting(config_home / version / "settings.ini", key, value)


def kde_theme_sync() -> int:
    """Lleva a niri y a GTK los temas de iconos y cursor que pone KDE."""
    config_home = _config_home()
    icons, cursor = read_kde_themes(config_home / "kdeglobals")
    niri_session = detect_compositor() == "niri"
    if icons:
        if niri_session:
            _ = write_icon_theme(icons)
        write_gtk_themes("gtk-icon-theme-name", icons)
    if cursor:
        if niri_session:
            _ = write_cursor_theme(cursor)
            _ = reload_niri_config()
        write_gtk_themes("gtk-cursor-theme-name", cursor)
    return 0


# --- main --------------------------------------------------------------------


def main(argv: list[str] | None = None) -> int:
    args = list(sys.argv[1:] if argv is None else argv)
    if not args:
        sys.stderr.write(
            "uso: caparazon-wm {detect|active-output|primary-output|monitors|"
            "workspaces|watch-workspaces|windows|watch-windows|"
            "window-action|workspace-switch|power-profile|brightness|nightlight|screen-lock|screenshot|"
            "record|open|icon-theme|app-theme|cursor-theme|keyboard-layout|"
            "window-style|window-behavior|theme|logout} [args]\n"
        )
        return 2
    cmd, rest = args[0], args[1:]
    if cmd == "detect":
        print(detect_compositor())
        return 0
    if cmd == "active-output":
        out = (
            active_output_niri()
            if detect_compositor() == "niri"
            else active_output_kwin()
        )
        print(out)
        return 0
    if cmd == "primary-output":
        out = (
            primary_output_niri()
            if detect_compositor() == "niri"
            else primary_output_kwin()
        )
        print(out)
        return 0
    if cmd == "monitors":
        if not rest:
            print(monitor_state().to_json())
            return 0
        if rest[0] == "--apply":
            if len(rest) < 2:
                sys.stderr.write("uso: caparazon-wm monitors --apply <json>\n")
                return 2
            return monitor_apply(rest[1])
        sys.stderr.write("uso: caparazon-wm monitors [--apply <json>]\n")
        return 2
    if cmd == "workspaces":
        return print_workspaces()
    if cmd == "watch-workspaces":
        return watch_workspaces()
    if cmd == "windows":
        return print_windows()
    if cmd == "watch-windows":
        return watch_windows()
    if cmd == "window-action":
        if len(rest) < 1:
            sys.stderr.write("uso: caparazon-wm window-action <active> [candidatos...]\n")
            return 2
        active = rest[0]
        candidates = rest[1:]
        return window_action(active, candidates)
    if cmd == "workspace-switch":
        if len(rest) < 1:
            sys.stderr.write("uso: caparazon-wm workspace-switch <indice-1-based>\n")
            return 2
        try:
            index = int(rest[0])
        except ValueError:
            sys.stderr.write("workspace-switch: índice inválido\n")
            return 2
        return workspace_switch(index)
    if cmd == "power-profile":
        if not rest:
            print(power_profile_state().to_json())
            return 0
        if rest[0] == "--set":
            if len(rest) < 2:
                sys.stderr.write("uso: caparazon-wm power-profile --set <perfil>\n")
                return 2
            return power_profile_apply(rest[1])
        sys.stderr.write("uso: caparazon-wm power-profile [--set <perfil>]\n")
        return 2
    if cmd == "brightness":
        display_id = ""
        args_b = list(rest)
        if "--display" in args_b:
            idx = args_b.index("--display")
            if idx + 1 >= len(args_b):
                sys.stderr.write("uso: caparazon-wm brightness --display <id>\n")
                return 2
            display_id = args_b[idx + 1]
            del args_b[idx:idx + 2]
        if not args_b:
            print(brightness_state(display_id).to_json())
            return 0
        if args_b[0] == "--set" and len(args_b) >= 2:
            return brightness_apply(args_b[1], display_id)
        sys.stderr.write(
            "uso: caparazon-wm brightness [--display <id>] [--set <0-100>]\n"
        )
        return 2
    if cmd == "nightlight":
        if not rest:
            print(nightlight_state().to_json())
            return 0
        if rest[0] == "--level":
            if len(rest) < 2:
                sys.stderr.write(
                    "uso: caparazon-wm nightlight [--level soft|medium|strong|--off]\n"
                )
                return 2
            return nightlight_apply(rest[1])
        if rest[0] == "--off":
            return nightlight_off()
        sys.stderr.write(
            "uso: caparazon-wm nightlight [--level soft|medium|strong|--off]\n"
        )
        return 2
    if cmd == "screen-lock":
        if not rest:
            print(screen_lock_state().to_json())
            return 0
        if len(rest) == 2 and rest[0] == "--set" and rest[1] in {"on", "off"}:
            return screen_lock_apply("Autolock", str(rest[1] == "on").lower())
        if len(rest) == 2 and rest[0] == "--timeout":
            if re.fullmatch(r"[1-9][0-9]{0,3}", rest[1]) is None:
                sys.stderr.write("screen-lock: los minutos van de 1 a 9999\n")
                return 2
            return screen_lock_apply("Timeout", rest[1])
        sys.stderr.write(
            "uso: caparazon-wm screen-lock [--set on|off | --timeout <minutos>]\n"
        )
        return 2
    if cmd == "screenshot":
        if len(rest) > 1:
            sys.stderr.write(
                "uso: caparazon-wm screenshot [full|window|region]\n"
            )
            return 2
        return screenshot(rest[0] if rest else "full")
    if cmd == "open":
        if len(rest) != 1:
            sys.stderr.write("uso: caparazon-wm open <ruta>\n")
            return 2
        return open_path(rest[0])
    if cmd == "record":
        if not rest or rest[0] not in {
            "start", "stop", "pause", "resume", "status", "settings", "set"
        }:
            sys.stderr.write(
                "uso: caparazon-wm record "
                "start|stop|pause|resume|status|settings|set <clave> <valor>\n"
            )
            return 2
        if rest[0] == "start":
            return record_start()
        if rest[0] == "stop":
            return record_stop()
        if rest[0] == "pause":
            return record_pause()
        if rest[0] == "resume":
            return record_resume()
        if rest[0] == "settings":
            return record_settings()
        if rest[0] == "set":
            if len(rest) < 3:
                sys.stderr.write("uso: caparazon-wm record set <clave> <valor>\n")
                return 2
            return record_set(rest[1], rest[2])
        return record_status()
    if cmd == "icon-theme":
        if not rest:
            print(icon_theme_state().to_json())
            return 0
        if rest[0] == "--set":
            if len(rest) < 2:
                sys.stderr.write("uso: caparazon-wm icon-theme --set <tema>\n")
                return 2
            return icon_theme_apply(rest[1])
        sys.stderr.write("uso: caparazon-wm icon-theme [--set <tema>]\n")
        return 2
    if cmd == "app-theme":
        if not rest:
            print(app_theme_state().to_json())
            return 0
        if rest[0] == "--set":
            if len(rest) < 2:
                sys.stderr.write("uso: caparazon-wm app-theme --set <token>\n")
                return 2
            return app_theme_apply(rest[1])
        sys.stderr.write("uso: caparazon-wm app-theme [--set <token>]\n")
        return 2
    if cmd == "kde-theme-sync":
        return kde_theme_sync()
    if cmd == "theme":
        if rest == ["status"]:
            print(theme_status(os.environ))
            return 0
        sys.stderr.write("uso: caparazon-wm theme status\n")
        return 2
    if cmd == "cursor-theme":
        if not rest:
            print(cursor_theme_state().to_json())
            return 0
        if rest[0] == "--set":
            if len(rest) < 2:
                sys.stderr.write("uso: caparazon-wm cursor-theme --set <tema>\n")
                return 2
            return cursor_theme_apply(rest[1])
        sys.stderr.write("uso: caparazon-wm cursor-theme [--set <tema>]\n")
        return 2
    if cmd == "keyboard-layout":
        if not rest:
            print(keyboard_layout_state().to_json())
            return 0
        if rest[0] == "--set":
            if not 2 <= len(rest) <= 3:
                sys.stderr.write(
                    "uso: caparazon-wm keyboard-layout --set <layout> [variant]\n"
                )
                return 2
            return keyboard_layout_apply(rest[1], rest[2] if len(rest) == 3 else "")
        sys.stderr.write("uso: caparazon-wm keyboard-layout [--set <layout> [variant]]\n")
        return 2
    if cmd == "window-style":
        if not rest:
            print(window_style_state().to_json())
            return 0
        if rest[0] == "--set":
            return window_style_apply(rest[1:])
        sys.stderr.write(
            "uso: caparazon-wm window-style [--set clave=valor...]\n"
        )
        return 2
    if cmd == "window-behavior":
        if not rest:
            print(window_behavior_state().to_json())
            return 0
        if rest[0] == "--set":
            return window_behavior_apply(rest[1:])
        sys.stderr.write(
            "uso: caparazon-wm window-behavior [--set clave=valor...]\n"
        )
        return 2
    if cmd == "logout":
        return logout()
    sys.stderr.write(f"comando desconocido: {cmd}\n")
    return 2


if __name__ == "__main__":
    sys.exit(main())
