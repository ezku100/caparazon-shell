# Opciones de grabación — plan de implementación

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** La tile Grabación de Configs rápidas gana un bloque desplegable con las opciones de captura (resolución, FPS, cursor, códec y audio), guardadas por el CLI y aplicadas al iniciar la grabación.

**Architecture:** El CLI `caparazon-wm` es la fuente de verdad de las opciones (las lee, las valida y las guarda en `~/.config/caparazon/record.json`); `record start` las traduce a los flags de GPU Screen Recorder. El panel QML es cliente: lee las opciones al abrirse con `caparazon-wm record settings` y guarda cada cambio con `caparazon-wm record set <clave> <valor>`.

**Tech Stack:** Python 3 (CLI, sin dependencias), QML/Quickshell (panel), pytest (`uv run pytest`), GPU Screen Recorder 7.0.0 (Flatpak `com.dec05eba.gpu_screen_recorder`).

**Spec:** `docs/superpowers/specs/2026-11-29-opciones-de-grabacion-design.md`

## Global Constraints

- Idioma del producto: español. Los mensajes de commit van sin acentos, como los del repo.
- Todo comando git se ejecuta con el prefijo `GIT_MASTER=1`.
- TDD: cada tarea escribe su test rojo, lo ve fallar, implementa lo mínimo, lo ve pasar y commitea.
- El panel invoca la **copia instalada** del CLI (`~/.local/bin/caparazon-wm`), no el del repo: tras tocar `integration/bin/caparazon-wm.py` hay que reinstalarlo antes de la prueba en vivo.
- Sin capturas de pantalla ni movimiento del mouse: el QA visual es del usuario (DESIGN.md).
- Python con tipos explícitos; nada de suprimir errores ni `Any` salvajes.
- Los valores por defecto reproducen el comportamiento actual del comando: `-f 60`, sin `-s`, `-a default_output`, cursor capturado.
- Los tests se ejecutan con `uv run pytest` (el pytest del venv, no el del sistema).

## Review Focus

1. **JSON de configuración corrupto o escrito a mano** (clave desconocida o valor fuera del conjunto): la CLI lo ignora y usa el valor por defecto; la grabación no debe romperse.
2. **JSON ilegible o con permisos raros**: `record settings` responde con los valores por defecto en vez de fallar.
3. **Flatpak ausente**: `record settings` responde `"available": false`, el panel muestra el bloque atenuado y sin respuesta, y `record start` falla con un mensaje claro.
4. **Opciones cambiadas con una grabación en marcha**: se aplican al siguiente inicio, no a la grabación en curso.
5. **Resolución pedida mayor que la del monitor**: GSR escala conservando la relación de aspecto (`-s` es un límite, no un estiramiento).

---

### Task 1: El CLI guarda y devuelve las opciones de grabación

**Files:**
- Modify: `integration/bin/caparazon-wm.py` (sección "grabación de pantalla", a partir de la línea ~1650)
- Test: `tests/test_caparazon_wm.py`

**Interfaces:**
- Consumes: `RECORD_APP` (constante existente), `_atomic_write_text(path: Path, text: str) -> Path` (existente, línea ~2990).
- Produces:
  - `RECORD_OPTION_VALUES: dict[str, tuple[str, ...]]` con las claves `resolution`, `fps`, `cursor`, `codec`, `audio`.
  - `RECORD_OPTION_DEFAULTS: dict[str, str]`.
  - `record_options() -> dict[str, str]` — opciones guardadas completadas con los valores por defecto.
  - `record_settings() -> int` — imprime `{"available": bool, **opciones}` y devuelve 0.
  - `record_set(key: str, value: str) -> int` — valida, guarda e imprime el JSON; devuelve 2 con error si la clave o el valor no valen.

- [ ] **Step 1: Escribe el test rojo**

En `tests/test_caparazon_wm.py`, junto a los tests de grabación:

```python
def test_record_settings_returns_the_defaults(tmp_path: Path) -> None:
    environ = {"HOME": str(tmp_path)}

    result = _run_cli(["record", "settings"], env_extra=environ)

    assert result.returncode == 0, result.stderr
    doc = json.loads(result.stdout)
    assert doc["resolution"] == "native"
    assert doc["fps"] == "60"
    assert doc["cursor"] == "yes"
    assert doc["codec"] == "h264"
    assert doc["audio"] == "system"


def test_record_set_saves_one_option(tmp_path: Path) -> None:
    environ = {"HOME": str(tmp_path)}

    result = _run_cli(["record", "set", "fps", "30"], env_extra=environ)

    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout)["fps"] == "30"
    stored = json.loads(
        (tmp_path / ".config" / "caparazon" / "record.json").read_text(encoding="utf-8")
    )
    assert stored["fps"] == "30"
    assert stored["resolution"] == "native"


def test_record_set_rejects_an_unknown_value(tmp_path: Path) -> None:
    environ = {"HOME": str(tmp_path)}

    result = _run_cli(["record", "set", "fps", "120"], env_extra=environ)

    assert result.returncode == 2
    assert not (tmp_path / ".config" / "caparazon" / "record.json").exists()


def test_record_settings_ignores_a_corrupted_file(tmp_path: Path) -> None:
    """Un JSON roto o escrito a mano cae a los valores por defecto."""
    config = tmp_path / ".config" / "caparazon"
    config.mkdir(parents=True)
    (config / "record.json").write_text("{no es json", encoding="utf-8")
    environ = {"HOME": str(tmp_path)}

    result = _run_cli(["record", "settings"], env_extra=environ)

    assert result.returncode == 0, result.stderr
    doc = json.loads(result.stdout)
    assert doc["fps"] == "60"
    assert doc["resolution"] == "native"


def test_record_settings_ignores_unknown_keys_and_values(tmp_path: Path) -> None:
    config = tmp_path / ".config" / "caparazon"
    config.mkdir(parents=True)
    (config / "record.json").write_text(
        json.dumps({"fps": "120", "inventada": "x", "codec": "vp9"}),
        encoding="utf-8",
    )
    environ = {"HOME": str(tmp_path)}

    result = _run_cli(["record", "settings"], env_extra=environ)

    assert result.returncode == 0, result.stderr
    doc = json.loads(result.stdout)
    assert doc["fps"] == "60"
    assert doc["codec"] == "vp9"
    assert "inventada" not in doc


def test_record_settings_reports_when_flatpak_is_missing(tmp_path: Path) -> None:
    environ = {"HOME": str(tmp_path), "PATH": str(tmp_path / "vacio")}

    result = _run_cli(["record", "settings"], env_extra=environ)

    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout)["available"] is False
```

- [ ] **Step 2: Ejecuta los tests y comprueba que fallan**

Run: `uv run pytest tests/test_caparazon_wm.py -k "record_settings or record_set" -v`
Expected: FAIL — `caparazon-wm record settings` devuelve error de uso (código 2), porque el dispatcher sólo acepta `start|stop|status`.

- [ ] **Step 3: Implementa el almacenamiento en `integration/bin/caparazon-wm.py`**

Junto a la sección de grabación, añade:

```python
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
```

Y estas funciones:

```python
def _record_settings_path() -> Path:
    xdg = os.environ.get("XDG_CONFIG_HOME") or str(Path.home() / ".config")
    return Path(xdg) / "caparazon" / "record.json"


def record_options() -> dict[str, str]:
    """Opciones guardadas; las unknown o inválidas caen al valor por defecto."""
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


def record_settings() -> int:
    """Imprime las opciones de grabación y si hay grabador disponible."""
    payload: dict[str, Any] = {"available": shutil.which("flatpak") is not None}
    payload.update(record_options())
    print(json.dumps(payload))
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
    payload: dict[str, Any] = {"available": shutil.which("flatpak") is not None}
    payload.update(options)
    print(json.dumps(payload))
    return 0
```

En el dispatcher (`if cmd == "record":`), añade `"settings"` y `"set"` al conjunto aceptado, actualiza el mensaje de uso a `caparazon-wm record start|stop|status|settings|set <clave> <valor>` y enrutiza:

- `rest[0] == "settings"` → `return record_settings()`
- `rest[0] == "set"`: si `len(rest) < 3` → mensaje de uso y `return 2`; si no → `return record_set(rest[1], rest[2])`

- [ ] **Step 4: Ejecuta los tests y comprueba que pasan**

Run: `uv run pytest tests/test_caparazon_wm.py -k "record" -v`
Expected: PASS (los tres nuevos y los dos de grabación que ya existían).

- [ ] **Step 5: Commitea**

```bash
GIT_MASTER=1 git add integration/bin/caparazon-wm.py tests/test_caparazon_wm.py
GIT_MASTER=1 git commit -m "CLI: las opciones de grabacion se guardan y se leen"
```

---

### Task 2: La grabación arranca con las opciones guardadas

**Files:**
- Modify: `integration/bin/caparazon-wm.py` (`_record_command`, línea ~1702)
- Test: `tests/test_caparazon_wm.py`

**Interfaces:**
- Consumes: `record_options() -> dict[str, str]` (Task 1).
- Produces: `_record_option_flags(options: Mapping[str, str]) -> list[str]` — flags de GPU Screen Recorder.

- [ ] **Step 1: Escribe el test rojo**

```python
def test_record_start_uses_the_saved_options(tmp_path: Path) -> None:
    videos = tmp_path / "Videos"
    cache = tmp_path / "cache"
    log = tmp_path / "flatpak.log"
    environ = {
        "HOME": str(tmp_path),
        "XDG_CACHE_HOME": str(cache),
        "FAKE_VIDEOS": str(videos),
        "FAKE_FLATPAK_LOG": str(log),
    }
    fake_bin = {
        "busctl": FAKE_BUSCTL_KWIN_OK,
        "niri": FAKE_NIRI_FAIL,
        "xdg-user-dir": FAKE_XDG_USER_DIR,
        "flatpak": FAKE_FLATPAK,
    }

    _run_cli(["record", "set", "resolution", "1080p"], env_extra=environ)
    _run_cli(["record", "set", "cursor", "no"], env_extra=environ)
    _run_cli(["record", "set", "codec", "vp9"], env_extra=environ)
    _run_cli(["record", "set", "audio", "none"], env_extra=environ)
    started = _run_cli(["record", "start"], env_extra=environ, fake_bin=fake_bin)

    assert started.returncode == 0, started.stderr
    args = log.read_text(encoding="utf-8")
    assert "-s 1920x1080" in args
    assert "-cursor no" in args
    assert "-k vp9" in args
    assert "-a default_output" not in args

    _run_cli(["record", "stop"], env_extra=environ)


def test_record_start_keeps_the_options_of_the_running_recording(tmp_path: Path) -> None:
    """Cambiar una opción con la grabación en marcha no la altera."""
    videos = tmp_path / "Videos"
    cache = tmp_path / "cache"
    log = tmp_path / "flatpak.log"
    environ = {
        "HOME": str(tmp_path),
        "XDG_CACHE_HOME": str(cache),
        "FAKE_VIDEOS": str(videos),
        "FAKE_FLATPAK_LOG": str(log),
    }
    fake_bin = {
        "busctl": FAKE_BUSCTL_KWIN_OK,
        "niri": FAKE_NIRI_FAIL,
        "xdg-user-dir": FAKE_XDG_USER_DIR,
        "flatpak": FAKE_FLATPAK,
    }

    _run_cli(["record", "start"], env_extra=environ, fake_bin=fake_bin)
    _run_cli(["record", "set", "codec", "av1"], env_extra=environ)

    args = log.read_text(encoding="utf-8")
    assert "-k h264" in args
    assert "-k av1" not in args

    _run_cli(["record", "stop"], env_extra=environ)
```

- [ ] **Step 2: Ejecuta el test y comprueba que falla**

Run: `uv run pytest tests/test_caparazon_wm.py::test_record_start_uses_the_saved_options -v`
Expected: FAIL — el comando no lleva `-s 1920x1080` (hoy `_record_command` fija `-f 60` y `-a default_output`).

- [ ] **Step 3: Implementa el mapeo a flags**

En `integration/bin/caparazon-wm.py`:

```python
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
```

Y reescribe `_record_command(output: str, path: Path) -> list[str] | None` para usar `record_options()`:

```python
def _record_command(output: str, path: Path) -> list[str] | None:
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
        "-o",
        str(path),
    ]
```

- [ ] **Step 4: Ejecuta los tests y comprueba que pasan**

Run: `uv run pytest tests/test_caparazon_wm.py -k "record" -v`
Expected: PASS — incluido `test_record_start_status_and_stop`, que sigue encontrando `-f 60` y `-a default_output` (los valores por defecto).

- [ ] **Step 5: Commitea**

```bash
GIT_MASTER=1 git add integration/bin/caparazon-wm.py tests/test_caparazon_wm.py
GIT_MASTER=1 git commit -m "CLI: la grabacion arranca con las opciones guardadas"
```

---

### Task 3: La tile admite un chevron sin cambiar las demás

**Files:**
- Modify: `modules/secondmenu/QuickTile.qml`
- Test: `tests/test_quick_settings_qml.py`

**Interfaces:**
- Consumes: `Theme.iconTint`, `Theme.chip`, `Theme.text` (del tema).
- Produces: en `QuickTile`, `property bool expandable: false`, `property bool expanded: false`, `property string chevronSource: ""` y `signal toggled()`.

- [ ] **Step 1: Escribe el test rojo**

```python
def test_a_tile_can_have_a_chevron() -> None:
    contents = TILE.read_text(encoding="utf-8")

    assert "property bool expandable: false" in contents
    assert "property bool expanded: false" in contents
    assert "property string chevronSource" in contents
    assert "signal toggled()" in contents
    assert "root.expanded ? 180 : 0" in contents
```

- [ ] **Step 2: Ejecuta el test y comprueba que falla**

Run: `uv run pytest tests/test_quick_settings_qml.py::test_a_tile_can_have_a_chevron -v`
Expected: FAIL — la tile no tiene chevron.

- [ ] **Step 3: Implementa el chevron en `QuickTile.qml`**

Añade las cuatro propiedades nuevas junto a las existentes. Añade el icono del chevron dentro del `Rectangle` raíz:

```qml
    IconImage {
        id: chevron
        visible: root.expandable
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: parent.verticalCenter
        implicitSize: 14
        source: root.chevronSource
        rotation: root.expanded ? 180 : 0
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
            colorizationColor: Theme.iconTint
        }

        Behavior on rotation {
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }
    }
```

La columna de texto deja sitio al chevron: cambia su `anchors.rightMargin` a `root.expandable ? 34 : 10`.

Y **después** del `MouseArea` del cuerpo (para que quede encima y no dispare `activated`), añade:

```qml
    MouseArea {
        anchors.fill: chevron
        anchors.margins: -6
        visible: root.expandable
        enabled: root.enabled
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggled()
    }
```

- [ ] **Step 4: Ejecuta los tests y comprueba que pasan**

Run: `uv run pytest tests/test_quick_settings_qml.py -v`
Expected: PASS (49 tests + el nuevo).

- [ ] **Step 5: Commitea**

```bash
GIT_MASTER=1 git add modules/secondmenu/QuickTile.qml tests/test_quick_settings_qml.py
GIT_MASTER=1 git commit -m "Configs rapidas: la tile admite un chevron"
```

---

### Task 4: El bloque de opciones de grabación en el panel

**Files:**
- Modify: `modules/secondmenu/QuickSettingsPanel.qml`
- Test: `tests/test_quick_settings_qml.py`

**Interfaces:**
- Consumes: `QuickTile` con chevron (Task 3), `SegmentedChoice` (existente), `ToggleRow` (existente), `root.chevronIcon` (existente en el panel).
- Produces: en el panel, `property var recordOptions`, `property bool recordOptionsOpen`, `property bool recordAvailable`, `function setRecordOption(key: string, value: string)`.

- [ ] **Step 1: Escribe el test rojo**

```python
def test_the_recording_tile_opens_its_options() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    assert 'command: ["caparazon-wm", "record", "settings"]' in contents
    assert '["caparazon-wm", "record", "set", key, value]' in contents
    assert "recordOptionsOpen" in contents
    assert "Opciones de grabación" in contents


def test_the_recording_options_cover_the_agreed_choices() -> None:
    contents = PANEL.read_text(encoding="utf-8")

    for label in ("Nativa", "1080p", "720p", "H.264", "HEVC", "VP9", "AV1",
                  "Sistema", "Micrófono", "Sin audio"):
        assert label in contents
    assert "root.setRecordOption(\"cursor\"" in contents
```

- [ ] **Step 2: Ejecuta los tests y comprueba que fallan**

Run: `uv run pytest tests/test_quick_settings_qml.py -k "recording" -v`
Expected: FAIL — el panel no tiene bloque de opciones ni llama a `record settings`.

- [ ] **Step 3: Implementa el bloque en `QuickSettingsPanel.qml`**

Propiedades nuevas (junto a las de la luz nocturna):

```qml
    // Opciones de grabación: las guarda el CLI, el panel sólo las pinta.
    property var recordOptions: ({
        resolution: "native",
        fps: "60",
        cursor: "yes",
        codec: "h264",
        audio: "system"
    })
    property bool recordOptionsOpen: false
    property bool recordAvailable: false
```

Funciones:

```qml
    function setRecordOption(key, value) {
        recordSet.command = ["caparazon-wm", "record", "set", key, value];
        recordSet.running = true;
    }

    function applyRecordSettings(payload) {
        if (!payload || typeof payload !== "object")
            return;
        root.recordAvailable = payload.available === true;
        const options = {};
        for (const key of ["resolution", "fps", "cursor", "codec", "audio"]) {
            if (typeof payload[key] === "string")
                options[key] = payload[key];
        }
        if (Object.keys(options).length > 0)
            root.recordOptions = options;
    }
```

Procesos (junto a los de la luz nocturna):

```qml
    Process {
        id: recordSettingsQuery
        command: ["caparazon-wm", "record", "settings"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                if (raw.length === 0)
                    return;
                try {
                    root.applyRecordSettings(JSON.parse(raw));
                } catch (e) {
                    root.setStatus("No se pudieron leer las opciones de grabación", true);
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.setStatus(message, true);
            }
        }
    }

    Process {
        id: recordSet
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = String(text || "").trim();
                if (raw.length === 0)
                    return;
                try {
                    root.applyRecordSettings(JSON.parse(raw));
                } catch (e) {
                    root.setStatus("No se pudo guardar la opción", true);
                }
            }
        }
        stderr: StdioCollector {
            onStreamFinished: {
                const message = String(text || "").trim();
                if (message.length > 0)
                    root.setStatus(message, true);
            }
        }
    }
```

En `refresh()`, añade `recordSettingsQuery.running = true;`.

La tile de grabación (la que hoy sólo arranca y para) gana el chevron:

```qml
                QuickTile {
                    width: (tileGrid.width - tileGrid.spacing) / 2
                    iconSource: IconResolver.firstOf(["media-record", "record"])
                    title: "Grabación"
                    subtitle: root.recording ? "Grabando…" : "Iniciar"
                    active: root.recording
                    expandable: true
                    expanded: root.recordOptionsOpen
                    chevronSource: root.chevronIcon
                    onToggled: root.recordOptionsOpen = !root.recordOptionsOpen
                    onActivated: root.toggleRecording()
                }
```

Y **después** de la `Grid` de tiles, el bloque (a ancho completo):

```qml
            // ── Opciones de grabación ────────────────────────────────
            Column {
                id: recordOptionsBlock
                width: parent.width
                spacing: 8
                visible: root.recordOptionsOpen
                height: visible ? implicitHeight : 0

                Behavior on height {
                    NumberAnimation {
                        duration: Theme.durFast
                        easing.type: Easing.OutCubic
                    }
                }

                Text {
                    width: parent.width
                    text: "Opciones de grabación"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                }

                Text {
                    width: parent.width
                    text: "Resolución"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                SegmentedChoice {
                    width: parent.width
                    options: [
                        { key: "native", label: "Nativa" },
                        { key: "1080p", label: "1080p" },
                        { key: "720p", label: "720p" }
                    ]
                    value: root.recordOptions.resolution
                    onPicked: (key) => root.setRecordOption("resolution", key)
                }

                Text {
                    width: parent.width
                    text: "Fotogramas por segundo"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                SegmentedChoice {
                    width: parent.width
                    options: [
                        { key: "30", label: "30" },
                        { key: "60", label: "60" }
                    ]
                    value: root.recordOptions.fps
                    onPicked: (key) => root.setRecordOption("fps", key)
                }

                ToggleRow {
                    width: parent.width
                    label: "Capturar el cursor"
                    value: root.recordOptions.cursor === "yes"
                    onToggled: root.setRecordOption(
                        "cursor", root.recordOptions.cursor === "yes" ? "no" : "yes")
                }

                Text {
                    width: parent.width
                    text: "Códec"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                SegmentedChoice {
                    width: parent.width
                    options: [
                        { key: "h264", label: "H.264" },
                        { key: "hevc", label: "HEVC" },
                        { key: "vp9", label: "VP9" },
                        { key: "av1", label: "AV1" }
                    ]
                    value: root.recordOptions.codec
                    onPicked: (key) => root.setRecordOption("codec", key)
                }

                Text {
                    width: parent.width
                    text: "Audio"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                    font.weight: Font.DemiBold
                }

                SegmentedChoice {
                    width: parent.width
                    options: [
                        { key: "system", label: "Sistema" },
                        { key: "microphone", label: "Micrófono" },
                        { key: "none", label: "Sin audio" }
                    ]
                    value: root.recordOptions.audio
                    onPicked: (key) => root.setRecordOption("audio", key)
                }
            }
```

Si GPU Screen Recorder no está instalado, el bloque sale atenuado y sin respuesta: envuelve las filas en un `Item` con `opacity: root.recordAvailable ? 1 : 0.5` y un `MouseArea { anchors.fill: parent; enabled: !root.recordAvailable }` que se traga los clics.

- [ ] **Step 4: Ejecuta los tests y comprueba que pasan**

Run: `uv run pytest tests/test_quick_settings_qml.py -v`
Expected: PASS.

- [ ] **Step 5: Commitea**

```bash
GIT_MASTER=1 git add modules/secondmenu/QuickSettingsPanel.qml tests/test_quick_settings_qml.py
GIT_MASTER=1 git commit -m "Configs rapidas: la grabacion tiene sus opciones"
```

---

### Task 5: Prueba en vivo, suite completa y publicación

**Files:**
- Modify: nada (verificación y publicación)

**Interfaces:**
- Consumes: todo lo anterior.

- [ ] **Step 1: Instala la copia del CLI que usa el panel**

```bash
install -m755 integration/bin/caparazon-wm.py ~/.local/bin/caparazon-wm
```

- [ ] **Step 2: Comprueba el CLI en vivo**

```bash
caparazon-wm record settings
caparazon-wm record set fps 30
cat ~/.config/caparazon/record.json
```

Expected: el primero imprime el JSON con `available: true` y los valores por defecto; el segundo cambia `fps` a `30`; el fichero existe con las cinco claves.

- [ ] **Step 3: Mira el journal de la shell**

```bash
journalctl --user -u caparazon-shell.service --since "5 minutes ago" --no-pager | grep -i "qml\|error"
```

Expected: sin errores de QML (la shell recarga sola al cambiar los ficheros).

- [ ] **Step 4: Pide al usuario el QA visual**

El bloque, el chevron y el aspecto de las opciones los comprueba el usuario (DESIGN.md: el QA visual es manual). No se capturan pantallas.

- [ ] **Step 5: Ejecuta la suite completa**

Run: `uv run pytest -q`
Expected: todo en verde (el skip de `power-profiles-daemon` es preexistente).

- [ ] **Step 6: Publica**

```bash
GIT_MASTER=1 git push origin main
```

- [ ] **Step 7: Actualiza el spec con el estado final**

En `docs/superpowers/specs/2026-11-29-opciones-de-grabacion-design.md`, cambia `Estado: propuesto` por `Estado: implementado` y añade una sección `## Estado (2026-11-29)` con lo que seimplemented, como en el spec de la luz nocturna. Commitea y vuelve a subir.
