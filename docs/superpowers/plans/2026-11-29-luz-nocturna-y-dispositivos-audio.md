# Plan: luz nocturna y dispositivos de audio

Spec: `docs/superpowers/specs/2026-11-29-luz-nocturna-y-dispositivos-audio-design.md`

## Goal

Añadir a Configs rápidas: (1) tile de luz nocturna con 3 niveles y apagado,
respaldado por `caparazon-wm nightlight` (wlsunset en niri, kwinrc en KDE);
(2) chevron en los sliders de audio que despliega la lista de dispositivos
inline y cambia el default vía `Pipewire.preferredDefaultAudioSink/Source`.

## Tech stack

Python 3 (CLI con `subprocess`, sin dependencias), QML/Quickshell 0.3.2,
pytest.

## Global constraints

- Todo el texto de UI y mensajes del CLI en español.
- Nada de iconos por glifo: siempre `IconResolver`/`IconImage` por nombre de tema.
- Sin `qdbus6` ni `org.kde` desde QML: sólo desde el CLI.
- **No hacer commits** salvo petición explícita del usuario (AGENTS.md).
- `wlsunset` exige `-T > -t`: usar `-T temp+1 -t temp`.
- Niveles: `soft` 4000 K, `medium` 3500 K, `strong` 3000 K.

## Review focus

1. Sin dispositivos de audio → la lista muestra "No hay dispositivos" y el
   chevron sigue abriendo/cerrando.
2. Dispositivo desconectado con la lista abierta → la lista se actualiza y
   seleccionar un nodo desaparecido no rompe nada.
3. Dos pantallas → dos paneles; sólo el activo consulta y actúa.
4. PID del estado reutilizado por otro proceso → `status` verifica
   `/proc/<pid>/comm` antes de dar el proceso por bueno.
5. `wlsunset` muere solo (p. ej. reinicio del compositor) → `status` limpia el
   estado huérfano y el tile pasa a apagado.

---

### Task 1: CLI `nightlight` — niri (wlsunset)

**Files:**
- Modify: `integration/bin/caparazon-wm.py` (nuevas funciones + dispatch en `main`)
- Test: `tests/test_caparazon_wm.py`

**Interfaces:**
- Produce: `NIGHTLIGHT_LEVELS: Final[Mapping[str, int]]`,
  `nightlight_state_path() -> Path`,
  `nightlight_state() -> NightLightState` (`.to_json()`),
  `nightlight_apply(level: str) -> int`, `nightlight_off() -> int`.
- JSON de `nightlight` (status):
  `{"available": bool, "enabled": bool, "level": "off"|"soft"|"medium"|"strong"|null,
    "temperature": int, "backend": "wlsunset"|"kwin"|null, "error": str|null}`

- [x] **Step 1: Tests que fallan**

```python
def test_nightlight_status_without_state_is_off(tmp_path):
    # PATH con wlsunset falso; sin archivo de estado
    # -> available True, enabled False, level "off", temperature 0, backend None

def test_nightlight_level_starts_wlsunset_with_the_temperature(tmp_path):
    # wlsunset falso escribe argv a un archivo; caparazon-wm nightlight --level medium
    # -> argv == ["-T","3501","-t","3500","-S","06:00","-s","18:00"]
    # -> estado con level "medium", temperature 3500, backend "wlsunset"

def test_nightlight_off_kills_the_process_and_clears_state(tmp_path):
    # estado con pid de un `sleep 30` real -> tras --off el proceso ya no vive
    # y el archivo de estado no existe

def test_nightlight_status_cleans_a_dead_pid(tmp_path):
    # estado con pid inexistente -> status apagado y estado borrado

def test_nightlight_unavailable_without_wlsunset(tmp_path):
    # PATH sólo con python3 -> available False, error menciona wlsunset,
    # y --level soft devuelve rc != 0
```

- [x] **Step 2: Ejecutar y ver fallar**
  `uv run pytest tests/test_caparazon_wm.py -k nightlight -q` → FAIL (comando desconocido).

- [x] **Step 3: Implementar**

```python
NIGHTLIGHT_LEVELS: Final[Mapping[str, int]] = {
    "soft": 4000, "medium": 3500, "strong": 3000,
}
NIGHTLIGHT_WLSUNSET_ARGS = ("-S", "06:00", "-s", "18:00")

@dataclass(frozen=True)
class NightLightState:
    available: bool
    enabled: bool
    level: str
    temperature: int
    backend: str | None
    error: str | None
    def to_json(self) -> str: ...
```

- `nightlight_state_path()` → `Path(os.environ.get("XDG_CACHE_HOME", "~/.cache")).expanduser() / "caparazon" / "nightlight.json"`.
- `_nightlight_pid_alive(pid)` → `/proc/<pid>/comm` == `"wlsunset"` (protege contra pid reutilizado).
- `nightlight_state()`: sin archivo → apagado; pid muerto → borra y apagado;
  `available` = `shutil.which("wlsunset")` (niri) / `kreadconfig6` (kwin).
- `nightlight_apply(level)`: valida nivel; mata el pid previo; `Popen(["wlsunset","-T",str(t+1),"-t",str(t),*NIGHTLIGHT_WLSUNSET_ARGS], start_new_session=True, stdout=DEVNULL, stderr=DEVNULL)`; escribe `{"backend":"wlsunset","pid":...,"level":...,"temperature":...}`.
- `nightlight_off()`: `SIGTERM` al pid si vive; borra el estado.
- `main`: añadir `nightlight` al uso y al dispatch (`status` | `--level X` | `--off`).

- [x] **Step 4: Verdes**
  `uv run pytest tests/test_caparazon_wm.py -k nightlight -q` → PASS.

---

### Task 2: CLI `nightlight` — KDE (kwinrc)

**Files:** Modify `integration/bin/caparazon-wm.py`; Test `tests/test_caparazon_wm.py`.

**Interfaces:** mismas firmas; `backend: "kwin"`; estado extra `previous`:
`{"Active": "true"|"false"|None, "Mode": str|None, "NightTemperature": str|None}`.

- [x] **Step 1: Tests que fallan** (fakes de `kreadconfig6`/`kwriteconfig6`/`qdbus6`
  que registran argv, y `detect_compositor` simulado devolviendo `"kwin"`):
  - `--level strong` → tres `kwriteconfig6` (`Active true`, `Mode 3`,
    `NightTemperature 3000`) + `qdbus6 org.kde.KWin /KWin reconfigure`.
  - `--off` → restaura `previous` y reconfigura.
  - `status` → lee `Active`/`NightTemperature` y deduce el nivel.

- [x] **Step 2: Rojo** → `-k nightlight` falla en los nuevos.

- [x] **Step 3: Implementar** rama `detect_compositor() == "kwin"` en
  `nightlight_state`/`nightlight_apply`/`nightlight_off`; guardar `previous`
  antes de escribir; sin `kwriteconfig6` → `available: false`.

- [x] **Step 4: Verdes** → `-k nightlight` PASS.

---

### Task 3: `QuickSlider` — chevron de despliegue

**Files:** Modify `modules/secondmenu/QuickSlider.qml`; Test `tests/test_quick_settings_qml.py`.

**Interfaces (produce):**
- `property bool expandable: false`, `property bool expanded: false`,
  `property string chevronSource: ""`, `signal toggled()`.
- El porcentaje se ancla al chevron cuando `expandable`; el chevron rota 180°
  con `expanded`.

- [x] **Step 1: Tests que fallan**: el archivo contiene `property bool expandable`,
  `property bool expanded`, `signal toggled()`, `chevronSource`, y un `MouseArea`
  que emite `toggled()`; el porcentaje usa `expandable ? ... : ...`.

- [x] **Step 2: Rojo** → `-k slider` (o el nombre de los tests) falla.

- [x] **Step 3: Implementar** el chevron (`IconImage` 14 px, `rotation: expanded ? 180 : 0`,
  `Behavior on rotation`) con su `MouseArea` encima; `percentText.anchors.right`
  condicional.

- [x] **Step 4: Verdes**.

---

### Task 4: lista de dispositivos de audio

**Files:** Create `modules/secondmenu/AudioDeviceMenu.qml`; Modify
`modules/secondmenu/QuickSettingsPanel.qml`; Test `tests/test_quick_settings_qml.py`.

**Interfaces:**
- `AudioDeviceMenu { property var devices; property string defaultName;
  signal selected(var node) }` — filas de 30 px, `description` + check en el
  activo, "No hay dispositivos" si vacío.
- Panel: `readonly property var sinkNodes`, `readonly property var sourceNodes`,
  `property bool showSinks`, `property bool showSources`;
  filtros: `!isStream`, excluir `name.endsWith(".monitor")`, y
  `type & PwNodeType.AudioSink` / `AudioSource`; orden: default primero, luego
  `description`.
- Al elegir: `Pipewire.preferredDefaultAudioSink = node` (o `...Source`), cerrar.

- [x] **Step 1: Tests que fallan**: existe `AudioDeviceMenu.qml`; filtra
  `.monitor` y streams; usa `preferredDefaultAudioSink`/`Source`; el panel
  pasa `expandable: true` en Volumen y Micrófono y **no** en Brillo; hay
  `showSinks`/`showSources`.

- [x] **Step 2: Rojo**.

- [x] **Step 3: Implementar** componente + cableado con animación de altura
  (`Behavior on height`) y cierre mutuo salida/entrada.

- [x] **Step 4: Verdes**.

---

### Task 5: tile de luz nocturna

**Files:** Modify `modules/secondmenu/QuickSettingsPanel.qml`,
`modules/icons/BarIcons.js`; Test `tests/test_quick_settings_qml.py`.

**Interfaces:**
- `BarIcons.nightLightNames()` → `["night-light", "redshift",
  "weather-clear-night", "preferences-desktop-display"]`.
- Panel: `nightLightLevel`, `nightLightTemperature`, `nightLightAvailable`,
  `cycleNightLight()` (off→soft→medium→strong→off), `Process` de status/set,
  `Timer` de 1 s sólo con `active`.
- Tile: título "Luz nocturna", subtítulo "Apagada"/"Suave (4000 K)"/
  "Media (3500 K)"/"Fuerte (3000 K)"/"No disponible", `active: enabled`,
  `enabled: nightLightAvailable`.

- [x] **Step 1: Tests que fallan**: el ciclo tiene los 4 estados en orden;
  el tile existe con `title: "Luz nocturna"`; `enabled: root.nightLightAvailable`;
  `BarIcons.nightLightNames()` existe; el sondeo es de 1000 ms.

- [x] **Step 2: Rojo**.

- [x] **Step 3: Implementar**.

- [x] **Step 4: Verdes** + `uv run pytest -q` completo.

---

### Task 6: verificación en vivo y docs

- [x] Reiniciar la shell; abrir `rapidas` por IPC; `journalctl` sin errores QML.
- [x] Sin `wlsunset`: el tile muestra "No disponible" y no rompe.
- [x] La lista de audio muestra la salida y la entrada reales (sin `.monitor`).
- [x] Actualizar el spec con cualquier desviación.
- [x] Limpiar temporales (`/tmp/opencode/wlsunset-x`, `.deb`).
- [x] Reportar; **sin commit** hasta que el usuario lo pida.
