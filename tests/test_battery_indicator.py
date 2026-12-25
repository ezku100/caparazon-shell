"""Contrato del indicador de batería inspirado en Ambxst."""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
BAR = REPOSITORY_ROOT / "modules" / "bar"
INDICATOR = BAR / "BatteryIndicator.qml"
ALERT = BAR / "BatteryAlertService.qml"
BAR_QML = BAR / "Bar.qml"
SHELL = REPOSITORY_ROOT / "shell.qml"
QUICK = REPOSITORY_ROOT / "modules" / "secondmenu" / "QuickSettingsPanel.qml"
README = REPOSITORY_ROOT / "README.md"


def test_the_battery_indicator_uses_upower_and_theme_icons() -> None:
    contents = INDICATOR.read_text(encoding="utf-8")
    icons = (REPOSITORY_ROOT / "modules" / "icons" / "BarIcons.js").read_text(
        encoding="utf-8"
    )

    assert "Quickshell.Services.UPower" in contents
    assert "UPower.displayDevice" in contents
    assert "UPowerDeviceType.Battery" in contents
    assert "UPowerDeviceState.Charging" in contents
    assert "UPowerDeviceState.FullyCharged" in contents
    # UPower entrega percentage en 0..1: el indicador debe pasarlo a 0..100.
    assert "root.device.percentage * 100" in contents
    assert "BarIcons.batteryNames" in contents
    assert "IconResolver.firstOf(" in contents
    # La barra sólo muestra el icono/anillo: nada de porcentaje al lado.
    assert "percentLabel" not in contents
    assert "root.percentage + \"%\"" not in contents
    assert "implicitSize: 18" in contents
    assert 'signal activated()' in contents
    assert "onClicked: root.activated()" in contents
    assert "battery-good-charging" in icons
    assert "battery-empty-symbolic" in icons
    assert "battery-medium-symbolic" in icons
    assert "battery-full-charged-symbolic" in icons


def test_the_battery_indicator_shows_state_and_time_in_a_tooltip() -> None:
    contents = INDICATOR.read_text(encoding="utf-8")

    assert "timeToEmpty" in contents
    assert "timeToFull" in contents
    assert "tooltipText" in contents
    assert "Cargando" in contents
    assert "restantes" in contents
    # El globo vive en el overlay local del monitor (BarPopup), no en un
    # xdg_popup que el compositor puede descolocar sobre la barra.
    assert "PopupWindow {" not in contents
    assert "sourceComponent: BarPopup {" in contents
    assert "anchorItem: root" in contents
    assert "barScreen: root.barScreen" in contents
    assert "property bool tipAbove: false" in contents
    assert "property bool barAtLeft: false" in contents
    assert "property bool tipVisible: false" in contents


def test_the_battery_indicator_fits_vertical_and_horizontal_bars() -> None:
    contents = INDICATOR.read_text(encoding="utf-8")

    assert "implicitWidth: 28" in contents
    assert "implicitHeight: 26" in contents
    assert "anchors.centerIn: parent" in contents


def test_the_bar_shows_the_battery_in_both_orientations() -> None:
    contents = BAR_QML.read_text(encoding="utf-8")

    assert contents.count("BatteryIndicator {") == 2
    assert contents.count("model: BarLayout.statusModules") == 1
    assert 'onActivated: bar.openSecondMenu("rapidas")' in contents


def test_low_battery_alerts_run_once_for_the_whole_shell() -> None:
    alert = ALERT.read_text(encoding="utf-8")
    shell = SHELL.read_text(encoding="utf-8")

    assert "BatteryAlertService {" in shell
    assert "UPower.displayDevice" in alert
    assert "UPowerDeviceType.Battery" in alert
    assert "root.device.percentage * 100" in alert
    assert "UPowerDeviceState.Charging" in alert
    assert "UPowerDeviceState.FullyCharged" in alert
    assert "pct <= 10 ? 10 : (pct <= 20 ? 20 : 0)" in alert
    assert "lastAlertThreshold" in alert
    assert "root.lastAlertThreshold = 0" in alert
    assert "onPercentageChanged: root.evaluate()" in alert
    assert "onPluggedInChanged: root.evaluate()" in alert
    assert "onAvailableChanged: root.evaluate()" in alert
    assert "notify-send" in alert
    assert "gdbus" in alert
    assert "org.freedesktop.Notifications.Notify" in alert
    assert "battery-caution" in alert
    assert "Batería baja" in alert
    assert "Batería crítica" in alert


def test_quick_settings_shows_battery_charge_and_time() -> None:
    contents = QUICK.read_text(encoding="utf-8")

    assert "Quickshell.Services.UPower" in contents
    assert "root.batterySummaryText()" in contents
    assert "Batería " in contents
    assert "restantes" in contents
    assert "para llenar" in contents


def test_the_readme_mentions_the_battery_control() -> None:
    contents = README.read_text(encoding="utf-8").lower()

    assert "batería" in contents
    assert "chip de batería" in contents


def test_battery_widgets_wait_for_a_ready_upower_reading() -> None:
    """Al arrancar, UPower expone el proxy con 0 % y estado Unknown.

    Ningún indicador ni el servicio de avisos deben tomar esa lectura por
    defecto como batería vacía: esperan a `ready`, `isPresent` y un estado
    conocido, y los avisos ignoran además un porcentaje 0.
    """
    alert = ALERT.read_text(encoding="utf-8")
    indicator = INDICATOR.read_text(encoding="utf-8")
    quick = QUICK.read_text(encoding="utf-8")

    assert "root.device.ready === true" in alert
    assert "root.device.isPresent !== false" in alert
    assert "root.device.state !== UPowerDeviceState.Unknown" in alert
    assert "if (!(pct > 0))" in alert
    assert "UPower.onBattery === false" in alert
    assert "UPowerDeviceState.PendingCharge" in alert

    assert "root.device.ready === true" in indicator
    assert "root.device.isPresent !== false" in indicator
    assert "UPower.onBattery === false" in indicator

    assert "root.batteryDevice.ready === true" in quick
    assert "root.batteryDevice.isPresent !== false" in quick
    assert "UPower.onBattery === false" in quick
