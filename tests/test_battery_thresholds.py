"""Umbrales de aviso de batería configurables y persistentes.

Comprueba la lógica de rangos y la escritura atómica de BatterySettings,
que BatteryAlertService use esos valores vivos sin perder el fallback
histórico y que Configs ofrezca controles táctiles para cambiarlos.
"""

from __future__ import annotations

import json
import re
import shutil
import subprocess
from pathlib import Path

import pytest

from tests.support.backend_helpers import build_backend

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SETTINGS = REPOSITORY_ROOT / "theme" / "BatterySettings.qml"
QMLDIR = REPOSITORY_ROOT / "theme" / "qmldir"
ALERT = REPOSITORY_ROOT / "modules" / "bar" / "BatteryAlertService.qml"
PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "ShellConfigPanel.qml"


def extract_function(contents: str, name: str) -> str:
    pattern = re.compile(
        rf"^    function {name}\([^\n]*\) \{{.*?^    \}}",
        re.MULTILINE | re.DOTALL,
    )
    match = pattern.search(contents)
    assert match is not None, f"falta la función {name}"
    return match.group(0)


def node_binary() -> str:
    candidate = shutil.which("node")
    if candidate:
        return candidate
    fallback = Path("/tmp/opencode/node/bin/node")
    if fallback.exists():
        return str(fallback)
    pytest.skip("node no está disponible para evaluar la lógica QML")


def run_node(tmp_path: Path, source: str) -> object:
    script = tmp_path / "battery_logic.js"
    script.write_text(source, encoding="utf-8")
    result = subprocess.run(
        [node_binary(), str(script)],
        check=True,
        capture_output=True,
        text=True,
    )
    return json.loads(result.stdout)


def test_battery_settings_is_registered_with_expected_defaults() -> None:
    assert SETTINGS.is_file()
    contents = SETTINGS.read_text(encoding="utf-8")
    qmldir = QMLDIR.read_text(encoding="utf-8")

    assert "pragma Singleton" in contents
    assert "singleton BatterySettings 1.0 BatterySettings.qml" in qmldir
    assert "property int warningThreshold: 20" in contents
    assert "property int criticalThreshold: 10" in contents
    assert "property bool enabled: true" in contents
    # Respeta XDG_CONFIG_HOME y cae a ~/.config si no está definido.
    assert 'Quickshell.env("XDG_CONFIG_HOME")' in contents
    assert '"/caparazon"' in contents
    assert 'root.configDir + "/battery.json"' in contents
    assert "Quickshell.env(\"HOME\") + \"/.config\"" in contents


def test_battery_ranges_are_normalized_and_validated(tmp_path: Path) -> None:
    contents = SETTINGS.read_text(encoding="utf-8")
    warning = extract_function(contents, "normalizeWarning")
    critical = extract_function(contents, "normalizeCritical")
    source = f"""
const root = {{ warningMin: 5, warningMax: 50, criticalMin: 1 }};
{warning}
{critical}
console.log(JSON.stringify({{
    defaultWarning: normalizeWarning(undefined),
    textWarning: normalizeWarning("30"),
    lowWarning: normalizeWarning(2),
    highWarning: normalizeWarning(99),
    roundedWarning: normalizeWarning(24.6),
    validWarning: normalizeWarning(30),
    defaultCritical: normalizeCritical(undefined, 20),
    invalidCriticalHigh: normalizeCritical(20, 20),
    invalidCriticalLow: normalizeCritical(0, 20),
    fallbackCriticalForLowWarning: normalizeCritical(undefined, 5),
    validCritical: normalizeCritical(15, 20),
    lowestCritical: normalizeCritical(1, 20),
}}));
"""
    result = run_node(tmp_path, source)
    assert result == {
        "defaultWarning": 20,
        "textWarning": 20,
        "lowWarning": 20,
        "highWarning": 20,
        "roundedWarning": 25,
        "validWarning": 30,
        "defaultCritical": 10,
        "invalidCriticalHigh": 10,
        "invalidCriticalLow": 10,
        "fallbackCriticalForLowWarning": 4,
        "validCritical": 15,
        "lowestCritical": 1,
    }


def test_setters_enforce_ranges_and_keep_critical_below_warning(
    tmp_path: Path,
) -> None:
    contents = SETTINGS.read_text(encoding="utf-8")
    functions = "\n".join(
        extract_function(contents, name)
        for name in (
            "setWarningThreshold",
            "setCriticalThreshold",
            "setEnabled",
            "toggleEnabled",
        )
    )
    source = f"""
const root = {{
    warningMin: 5,
    warningMax: 50,
    criticalMin: 1,
    warningThreshold: 20,
    criticalThreshold: 10,
    enabled: true,
    saves: 0,
    scheduleSave() {{ this.saves += 1; }},
}};
{functions}
root.setWarningThreshold = setWarningThreshold;
root.setCriticalThreshold = setCriticalThreshold;
root.setEnabled = setEnabled;
root.toggleEnabled = toggleEnabled;
const out = {{}};
out.rejectLowWarning = root.setWarningThreshold(4);
out.rejectHighWarning = root.setWarningThreshold(60);
out.rejectStringWarning = root.setWarningThreshold("25");
out.warningAfterRejects = root.warningThreshold;
out.setWarning25 = root.setWarningThreshold(25);
out.warning25 = root.warningThreshold;
out.rejectCriticalSameAsWarning = root.setCriticalThreshold(25);
out.criticalAfterReject = root.criticalThreshold;
out.rejectCriticalZero = root.setCriticalThreshold(0);
out.setCritical15 = root.setCriticalThreshold(15);
out.critical15 = root.criticalThreshold;
out.lowerWarning15 = root.setWarningThreshold(15);
out.warning15 = root.warningThreshold;
out.criticalClamped = root.criticalThreshold;
out.disable = root.setEnabled(false);
out.enabledFalse = root.enabled;
out.enableAgain = root.setEnabled(true);
out.enabledTrue = root.enabled;
out.nonBooleanEnable = root.setEnabled(1);
out.enabledAfterNonBoolean = root.enabled;
out.disableAgain = root.toggleEnabled();
out.enabledAfterToggle = root.enabled;
out.saves = root.saves;
console.log(JSON.stringify(out));
"""
    result = run_node(tmp_path, source)
    assert result == {
        "rejectLowWarning": False,
        "rejectHighWarning": False,
        "rejectStringWarning": False,
        "warningAfterRejects": 20,
        "setWarning25": True,
        "warning25": 25,
        "rejectCriticalSameAsWarning": False,
        "criticalAfterReject": 10,
        "rejectCriticalZero": False,
        "setCritical15": True,
        "critical15": 15,
        "lowerWarning15": True,
        "warning15": 15,
        "criticalClamped": 14,
        "disable": True,
        "enabledFalse": False,
        "enableAgain": True,
        "enabledTrue": True,
        "nonBooleanEnable": True,
        "enabledAfterNonBoolean": False,
        "disableAgain": True,
        "enabledAfterToggle": True,
        "saves": 7,
    }


@pytest.fixture(scope="module")
def state_binary(tmp_path_factory: pytest.TempPathFactory) -> Path:
    return build_backend("caparazon-state", tmp_path_factory.mktemp("state-bin"))


def test_battery_json_merge_is_atomic_and_preserves_future_keys(
    state_binary: Path, tmp_path: Path
) -> None:
    contents = SETTINGS.read_text(encoding="utf-8")
    assert '"caparazon-state", "merge", root.configPath' in contents
    assert "python3" not in contents
    assert "batteryPatch" not in contents

    target = tmp_path / "caparazon" / "battery.json"
    payload = json.dumps(
        {"warningThreshold": 25, "criticalThreshold": 15, "enabled": False}
    )

    def run_merge() -> None:
        result = subprocess.run(  # noqa: S603
            [str(state_binary), "merge", str(target), payload],
            capture_output=True,
            text=True,
            timeout=30,
            check=False,
        )
        assert result.returncode == 0, result.stderr

    # Archivo inexistente: crea el directorio y escribe el JSON completo.
    run_merge()
    assert json.loads(target.read_text(encoding="utf-8")) == {
        "warningThreshold": 25,
        "criticalThreshold": 15,
        "enabled": False,
    }
    assert not list(target.parent.glob("*.tmp"))

    # Conserva claves futuras y pisa sólo las de batería.
    target.write_text(
        json.dumps(
            {
                "warningThreshold": 99,
                "futureKey": {"keep": True},
                "notifications": ["chip"],
            }
        ),
        encoding="utf-8",
    )
    run_merge()
    assert json.loads(target.read_text(encoding="utf-8")) == {
        "warningThreshold": 25,
        "criticalThreshold": 15,
        "enabled": False,
        "futureKey": {"keep": True},
        "notifications": ["chip"],
    }

    # Un archivo corrupto no impide reescribirlo con valores válidos.
    target.write_text("{corrupto", encoding="utf-8")
    run_merge()
    assert json.loads(target.read_text(encoding="utf-8")) == {
        "warningThreshold": 25,
        "criticalThreshold": 15,
        "enabled": False,
    }
    assert not list(target.parent.glob("*.tmp"))

    # El binario escribe con fsync y rename atómico.
    state_source = (
        REPOSITORY_ROOT / "backend" / "cmd" / "caparazon-state" / "main.go"
    ).read_text(encoding="utf-8")
    assert "tmp.Sync()" in state_source
    assert "os.Rename(tmpName, path)" in state_source

def test_settings_apply_live_and_tolerate_bad_files() -> None:
    contents = SETTINGS.read_text(encoding="utf-8")

    assert "try {" in contents
    assert "JSON.parse(String(text))" in contents
    assert "catch (error)" in contents
    assert "root.warningThreshold = warning;" in contents
    assert "root.criticalThreshold = critical;" in contents
    assert "root.enabled = enabled;" in contents
    assert "onLoaded: root.applyText(file.text())" in contents
    assert "onLoadFailed: root.loaded = true" in contents
    assert "watchChanges: true" in contents
    assert "onFileChanged: reload()" in contents
    assert "writeAdapter" not in contents


def test_alert_service_uses_settings_and_keeps_the_fallback() -> None:
    contents = ALERT.read_text(encoding="utf-8")

    assert 'import "../../theme"' in contents
    assert "BatterySettings.loaded" in contents
    assert "BatterySettings.warningThreshold" in contents
    assert "BatterySettings.criticalThreshold" in contents
    assert "BatterySettings.enabled" in contents
    # Fallback histórico: el contrato de test_battery_indicator.py lo exige.
    assert "pct <= 10 ? 10 : (pct <= 20 ? 20 : 0)" in contents
    assert "onWarningThresholdChanged: root.evaluate()" in contents
    assert "onCriticalThresholdChanged: root.evaluate()" in contents
    assert "onAlertsEnabledChanged: root.evaluate()" in contents
    assert "notify-send" in contents
    assert "gdbus" in contents
    assert "org.freedesktop.Notifications.Notify" in contents
    assert "battery-caution" in contents
    assert "Batería baja" in contents
    assert "Batería crítica" in contents


def test_alert_service_does_not_duplicate_or_miss_alerts(
    tmp_path: Path,
) -> None:
    contents = ALERT.read_text(encoding="utf-8")
    functions = "\n".join(
        extract_function(contents, name)
        for name in ("thresholdFor", "levelFor", "evaluate")
    )
    source = f"""
const BatterySettings = {{ loaded: true }};
const root = {{
    available: true,
    pluggedIn: false,
    alertsEnabled: true,
    percentage: 26,
    warningThreshold: 25,
    criticalThreshold: 15,
    lastAlertThreshold: 0,
    lastAlertLevel: 0,
    alerts: [],
    sendAlert(threshold, pct) {{ this.alerts.push([threshold, pct]); }},
}};
{functions}
root.thresholdFor = thresholdFor;
root.levelFor = levelFor;
root.evaluate = evaluate;
function step(pct) {{
    root.percentage = pct;
    root.evaluate();
}}
const out = {{}};
step(26);
out.at26 = root.alerts.length;
step(25);
out.at25 = root.alerts.slice();
step(20);
out.after20 = root.alerts.length;
root.warningThreshold = 30;
step(20);
out.afterRaise = root.alerts.length;
out.lastThresholdAfterRaise = root.lastAlertThreshold;
step(15);
out.at15 = root.alerts.slice();
root.warningThreshold = 15;
root.criticalThreshold = 10;
step(20);
out.rearmedThreshold = root.lastAlertThreshold;
out.rearmedLevel = root.lastAlertLevel;
step(15);
out.secondWarning = root.alerts.slice();
step(10);
out.critical = root.alerts.slice();
root.pluggedIn = true;
step(10);
out.pluggedThreshold = root.lastAlertThreshold;
root.pluggedIn = false;
step(12);
out.unplugged = root.alerts.slice();
root.alertsEnabled = false;
step(5);
out.disabledThreshold = root.lastAlertThreshold;
out.disabledAlerts = root.alerts.length;
console.log(JSON.stringify(out));
"""
    result = run_node(tmp_path, source)
    assert result == {
        "at26": 0,
        "at25": [[25, 25]],
        "after20": 1,
        "afterRaise": 1,
        "lastThresholdAfterRaise": 30,
        "at15": [[25, 25], [15, 15]],
        "rearmedThreshold": 0,
        "rearmedLevel": 0,
        "secondWarning": [[25, 25], [15, 15], [15, 15]],
        "critical": [[25, 25], [15, 15], [15, 15], [10, 10]],
        "pluggedThreshold": 0,
        "unplugged": [[25, 25], [15, 15], [15, 15], [10, 10], [15, 12]],
        "disabledThreshold": 0,
        "disabledAlerts": 5,
    }


def test_config_panel_has_touch_battery_card() -> None:
    contents = PANEL.read_text(encoding="utf-8")
    compact = re.sub(r"\s+", " ", contents)

    assert 'title: "Batería"' in contents
    assert "BatterySettings.enabled" in contents
    assert "BatterySettings.warningThreshold" in contents
    assert "BatterySettings.criticalThreshold" in contents
    assert "BatterySettings.setWarningThreshold(" in contents
    assert "BatterySettings.setCriticalThreshold(" in contents
    assert "BatterySettings.setEnabled(" in contents
    assert "batteryWarningChoices: [15, 20, 25, 30]" in contents
    assert "batteryCriticalChoices: [5, 10, 15]" in contents
    assert "headerAction: batteryToggle" in contents
    assert "height: 36" in contents
    assert "Layout.minimumHeight: 36" in contents
    # Validación en la UI: crítica siempre por debajo de baja.
    assert "warningChip.modelData > BatterySettings.criticalThreshold" in compact
    assert "criticalChip.modelData < BatterySettings.warningThreshold" in compact
    assert "QtQuick.Controls" not in contents

    toggle_start = contents.index("id: batteryToggle")
    toggle = contents[toggle_start:contents.index("Column {", toggle_start)]
    assert "CompactToggle {" in toggle
    assert "BatterySettings.setEnabled(!BatterySettings.enabled)" in toggle

    battery_start = contents.index("id: batteryCard")
    battery = contents[battery_start:]
    battery = battery[:battery.index("FileView {")]
    assert "elide: Text.ElideRight" in battery
    assert "Theme.m3Primary" in battery
    assert "Theme.chipHover" in battery
    assert "Theme.m3OnPrimary" in battery

    # La tarjeta vive dentro del tablero (columna izquierda) y el Flickable
    # puede desplazarse.
    assert "id: dashboard" in contents
    assert "id: batteryCard" in contents
    assert "id: batterySection" not in contents
    assert "contentHeight: body.implicitHeight" in contents
    assert "height: implicitHeight" in contents
    assert "interactive: contentHeight > height" in contents


def test_alert_service_does_not_alert_on_startup_zero_reading(
    tmp_path: Path,
) -> None:
    contents = ALERT.read_text(encoding="utf-8")
    functions = "\n".join(
        extract_function(contents, name)
        for name in ("thresholdFor", "levelFor", "evaluate")
    )
    source = f"""
const BatterySettings = {{ loaded: true }};
const root = {{
    available: false,
    pluggedIn: false,
    alertsEnabled: true,
    percentage: 0,
    warningThreshold: 20,
    criticalThreshold: 10,
    lastAlertThreshold: 0,
    lastAlertLevel: 0,
    alerts: [],
    sendAlert(threshold, pct) {{ this.alerts.push([threshold, pct]); }},
}};
{functions}
root.thresholdFor = thresholdFor;
root.levelFor = levelFor;
root.evaluate = evaluate;
function step(pct, available = true, pluggedIn = false) {{
    root.available = available;
    root.pluggedIn = pluggedIn;
    root.percentage = pct;
    root.evaluate();
}}
const out = {{}};
// Proxy UPower recién creado: aún no listo, 0 %.
step(0, false, false);
out.beforeReady = root.alerts.length;
// Llega ready=true pero el primer porcentaje sigue siendo 0.
step(0, true, false);
out.zeroReady = root.alerts.length;
// Ya con lectura real y cargador conectado (99 %): no avisa.
step(99, true, true);
out.plugged = root.alerts.length;
// Batería real al 9 % sin cargador: avisa una sola vez.
step(9, true, false);
out.realCritical = root.alerts.slice();
step(8, true, false);
out.noDuplicate = root.alerts.length;
console.log(JSON.stringify(out));
"""
    assert run_node(tmp_path, source) == {
        "beforeReady": 0,
        "zeroReady": 0,
        "plugged": 0,
        "realCritical": [[10, 9]],
        "noDuplicate": 1,
    }
