"""Categoría "Monitor del sistema" del menú secundario.

A la izquierda van seis tarjetas con valor y mini gráfica (CPU, RAM, GPU,
Swap, red y temperatura); la elegida marca qué métrica se ve en el gráfico
grande de la derecha, junto al modelo de CPU, el porcentaje actual, las
estadísticas de la ventana y el botón "En la barra" para encender o apagar
los anillos de la barra. Se abre al pulsar los anillos del monitor.
"""

from __future__ import annotations

from pathlib import Path

REPOSITORY_ROOT = Path(__file__).resolve().parents[1]
SECOND_MENU = REPOSITORY_ROOT / "modules" / "secondmenu" / "SecondMenu.qml"
SYSTEM_PANEL = REPOSITORY_ROOT / "modules" / "secondmenu" / "SystemMonitorPanel.qml"
RESOURCE_MONITOR = REPOSITORY_ROOT / "modules" / "bar" / "ResourceMonitor.qml"
RESOURCE_RING = REPOSITORY_ROOT / "modules" / "bar" / "ResourceRing.qml"
RESOURCE_SERVICE = REPOSITORY_ROOT / "modules" / "bar" / "ResourceMonitorService.qml"
BAR = REPOSITORY_ROOT / "modules" / "bar" / "Bar.qml"
SHELL = REPOSITORY_ROOT / "shell.qml"


def test_the_second_menu_has_the_system_category() -> None:
    """El raíl del submenú ofrece la categoría del monitor."""
    contents = SECOND_MENU.read_text(encoding="utf-8")

    assert 'key: "sistema"' in contents
    assert 'icon: "utilities-system-monitor"' in contents


def test_the_system_category_loads_its_panel() -> None:
    """Elegir la categoría carga el panel del monitor."""
    contents = SECOND_MENU.read_text(encoding="utf-8")

    assert 'root.category === "sistema"' in contents
    assert "systemComponent" in contents
    assert "SystemMonitorPanel {" in contents


def test_the_panel_shows_the_six_metrics() -> None:
    """El panel muestra CPU, RAM, GPU, Swap, red y temperatura."""
    contents = SYSTEM_PANEL.read_text(encoding="utf-8")

    for label in ("CPU", "RAM", "GPU", "Swap", "Red", "Temp"):
        assert f'label: "{label}"' in contents


def test_the_panel_uses_the_same_card_style_as_the_other_panels() -> None:
    """Tarjetas Theme.chip con radio 16, como calendario y música."""
    contents = SYSTEM_PANEL.read_text(encoding="utf-8")

    assert "radius: 16" in contents
    assert "color: Theme.chip" in contents
    assert "font.family: Theme.fontUI" in contents


def test_the_panel_has_a_metric_selector() -> None:
    """El panel deja elegir qué métrica muestra el gráfico."""
    contents = SYSTEM_PANEL.read_text(encoding="utf-8")

    assert "property int selectedIndex: 0" in contents
    assert "model: root.metrics" in contents
    assert "onClicked: root.selectedIndex = tab.index" in contents


def test_the_panel_draws_a_big_chart() -> None:
    """El gráfico grande se dibuja con el motor de trazado de los anillos."""
    contents = SYSTEM_PANEL.read_text(encoding="utf-8")

    assert "import QtQuick.Shapes" in contents
    assert "PathSvg {" in contents
    assert "areaPath" in contents
    assert "linePath" in contents


def test_the_panel_shows_the_statistics_of_the_window() -> None:
    """Bajo el gráfico van actual, máximo, mínimo y media."""
    contents = SYSTEM_PANEL.read_text(encoding="utf-8")

    for label in ("Actual", "Máx", "Mín", "Media"):
        assert f'label: "{label}"' in contents


def test_the_panel_reads_the_temperature() -> None:
    """La temperatura llega al panel y se muestra en grados."""
    contents = SYSTEM_PANEL.read_text(encoding="utf-8")

    assert "property int temperature: 0" in contents
    assert 'unit: "°C"' in contents
    assert "root.temperature" in contents


def test_the_second_menu_forwards_temperature_and_samples() -> None:
    """El submenú pasa la temperatura y el historial al panel."""
    contents = SECOND_MENU.read_text(encoding="utf-8")

    assert "property int temperature: 0" in contents
    assert "property var metricSamples: []" in contents
    assert "temperature: root.temperature" in contents
    assert "samples: root.metricSamples" in contents


def test_the_service_keeps_the_history_and_the_hidden_meters() -> None:
    """El servicio guarda el historial y qué medidores están apagados."""
    contents = RESOURCE_SERVICE.read_text(encoding="utf-8")

    assert "property int temperature: 0" in contents
    assert "property var samples: []" in contents
    assert "property var hiddenMeters:" in contents
    assert "function pushSample(sample)" in contents
    assert "function toggleMeter(key)" in contents
    assert "function isHidden(key)" in contents
    assert "function restoreMeters()" in contents


def test_toggling_a_meter_updates_the_bar_immediately() -> None:
    """El clic actualiza la memoria antes de escribir el archivo."""
    contents = RESOURCE_SERVICE.read_text(encoding="utf-8")
    save = contents[contents.index("function saveMeters"):contents.index("FileView {")]

    assert "root.hiddenMeters = meters" in save


def test_the_hidden_meters_survive_a_restart() -> None:
    """Los medidores apagados se guardan en disco y se releen al arrancar."""
    contents = RESOURCE_SERVICE.read_text(encoding="utf-8")

    assert "meters.json" in contents
    assert "FileView {" in contents
    assert "JsonAdapter {" in contents
    assert "property var hidden: []" in contents
    assert "writeAdapter()" in contents
    assert "metersFile.reload()" in contents
    # La ruta respeta XDG_CONFIG_HOME a través de ThemeStyle.configDir.
    assert 'import "../../theme"' in contents
    assert 'ThemeStyle.configDir + "/meters.json"' in contents
    assert ".config/caparazon-shell" not in contents


def test_the_sampler_is_supervised_with_backoff() -> None:
    """Si el proceso de muestreo muere se relanza sin bucle descontrolado."""
    contents = RESOURCE_SERVICE.read_text(encoding="utf-8")
    sampler = contents[contents.index("id: sampler\n"):]

    assert "id: samplerRestart" in contents
    assert "property int samplerRetryDelay: 1000" in contents
    assert "repeat: false" in contents
    assert "onExited:" in sampler
    assert "samplerRestart.restart()" in sampler
    assert "Math.min(root.samplerRetryDelay * 2, 30000)" in sampler
    assert "sampler.running = true" in contents


def test_the_service_reads_the_temperature_from_the_sampler() -> None:
    """El séptimo campo del script es la temperatura."""
    contents = RESOURCE_SERVICE.read_text(encoding="utf-8")

    assert "fields[6]" in contents
    assert "root.temperature =" in contents


def test_the_bar_hides_the_meters_that_were_switched_off() -> None:
    """Los anillos de la barra se ocultan cuando el panel los apaga."""
    contents = RESOURCE_MONITOR.read_text(encoding="utf-8")

    assert "visible: !root.isHidden(" in contents
    assert "function isHidden(key)" in contents


def test_the_panel_switches_the_bar_meters_on_and_off() -> None:
    """El interruptor de cada medidor vive en la categoría del monitor."""
    contents = SYSTEM_PANEL.read_text(encoding="utf-8")

    assert "property var resources: null" in contents
    assert "function isHidden(key)" in contents
    assert "function toggleMeter(key)" in contents
    assert "resources.toggleMeter(key)" in contents
    assert "model: root.barMeters" in contents
    assert "En la barra" in contents


def test_the_temperature_has_its_own_switch() -> None:
    """La temperatura también se puede apagar desde el panel."""
    contents = SYSTEM_PANEL.read_text(encoding="utf-8")

    assert '{ key: "temp", label: "Temp" }' in contents


def test_the_bar_shows_a_temperature_ring() -> None:
    """La barra tiene un anillo de temperatura en grados."""
    contents = RESOURCE_MONITOR.read_text(encoding="utf-8")

    assert "property int temperature: 0" in contents
    assert 'label: "Temp"' in contents
    assert "value: root.temperature" in contents
    assert 'unit: "°C"' in contents
    assert 'visible: !root.isHidden("temp")' in contents


def test_the_bar_forwards_the_temperature_to_the_ring() -> None:
    """La barra pasa la temperatura del servicio al monitor de anillos."""
    contents = BAR.read_text(encoding="utf-8")

    assert "temperature: bar.resources ? bar.resources.temperature : 0" in contents


def test_the_panel_lays_out_metric_cards_on_the_left_and_chart_on_the_right() -> None:
    """Izquierda: seis tarjetas con mini gráfica; derecha: gráfico y stats."""
    contents = SYSTEM_PANEL.read_text(encoding="utf-8")

    assert "id: metricsColumn" in contents
    assert "id: rightColumn" in contents
    assert "id: chartCard" in contents
    cards = contents[
        contents.index("id: metricsColumn"):contents.index("id: rightColumn")
    ]
    assert "root.allSeries[tab.index]" in cards
    assert "id: spark" in cards
    assert "Shape.CurveRenderer" in cards
    assert "spark.areaPath" in cards
    assert "spark.linePath" in cards
    assert "fillGradient: LinearGradient" in cards


def test_the_chart_header_shows_metric_model_and_big_value() -> None:
    """La cabecera del gráfico lleva la métrica, el modelo y el valor grande."""
    contents = SYSTEM_PANEL.read_text(encoding="utf-8")
    header = contents[
        contents.index("id: chartHeader"):contents.index("id: chartArea")
    ]

    assert "height: 72" in header
    assert "text: root.metric.label" in header
    assert "root.cpuModel" in header
    assert "text: root.formatValue(root.currentValue)" in header
    assert 'text: "En la barra"' in header


def test_the_bar_button_opens_a_floating_meter_menu() -> None:
    """El botón En la barra despliega el menú de anillos encendidos."""
    contents = SYSTEM_PANEL.read_text(encoding="utf-8")

    assert "property bool barMenuOpen: false" in contents
    assert "root.barMenuOpen = !root.barMenuOpen" in contents
    assert "Anillos en la barra" in contents
    assert "onClicked: root.toggleMeter(meterToggle.modelData.key)" in contents
    assert "onClicked: root.closeBarMenu()" in contents


def test_the_cpu_model_is_read_once_and_forwarded() -> None:
    """El servicio lee el modelo de /proc/cpuinfo y llega al panel."""
    service = RESOURCE_SERVICE.read_text(encoding="utf-8")
    menu = SECOND_MENU.read_text(encoding="utf-8")
    bar = BAR.read_text(encoding="utf-8")
    panel = SYSTEM_PANEL.read_text(encoding="utf-8")

    assert 'property string cpuModel: ""' in service
    assert "/proc/cpuinfo" in service
    assert "function cleanCpuModel(raw)" in service
    assert 'property string cpuModel: ""' in menu
    assert "cpuModel: root.cpuModel" in menu
    assert 'cpuModel: bar.resources ? bar.resources.cpuModel : ""' in bar
    assert 'property string cpuModel: ""' in panel


def test_the_second_menu_forwards_the_service_to_the_panel() -> None:
    """El submenú pasa el servicio global al panel para los interruptores."""
    contents = SECOND_MENU.read_text(encoding="utf-8")

    assert "property var resources: null" in contents
    assert "resources: root.resources" in contents


def test_the_ring_has_no_button_on_the_bar() -> None:
    """Los anillos de la barra no llevan botón: se controlan desde el panel."""
    contents = RESOURCE_RING.read_text(encoding="utf-8")

    assert "meterKey" not in contents
    assert "hideBadge" not in contents
    assert "toggled" not in contents


def test_the_monitor_in_the_bar_is_clickable() -> None:
    """Los anillos de la barra emiten activated al pulsarlos."""
    contents = RESOURCE_MONITOR.read_text(encoding="utf-8")

    assert "signal activated()" in contents
    assert "onClicked: root.activated()" in contents


def test_clicking_the_monitor_opens_the_system_category() -> None:
    """El monitor de la barra abre el submenú en la categoría del sistema."""
    contents = BAR.read_text(encoding="utf-8")

    assert 'onActivated: bar.openSecondMenu("sistema")' in contents
    assert "function openSecondMenu(category)" in contents
    assert 'secondMenuState.open(bar.screen, category || "calendario")' in contents


def test_the_bar_forwards_the_metrics_to_the_second_menu() -> None:
    """Las métricas llegan de la barra al panel del monitor."""
    contents = BAR.read_text(encoding="utf-8")

    for metric in (
        "cpuUsage",
        "ramUsage",
        "gpuUsage",
        "swapUsage",
        "networkUsage",
    ):
        assert f"{metric}: bar.{metric}" in contents

    assert "temperature: bar.resources ? bar.resources.temperature : 0" in contents
    assert "metricSamples: bar.resources ? bar.resources.samples : []" in contents
    assert "resources: bar.resources" in contents


def test_the_shell_gives_the_service_to_the_bar() -> None:
    """La barra recibe el servicio global para compartir los medidores."""
    contents = SHELL.read_text(encoding="utf-8")

    assert "resources: resourceService" in contents


def test_the_grid_paints_behind_the_curve() -> None:
    """La cuadrícula se declara antes que la curva, así pinta por detrás."""
    contents = SYSTEM_PANEL.read_text(encoding="utf-8")
    chart = contents[
        contents.index("id: chartArea"):contents.index("id: axisLabels")
    ]

    grid = chart.index("Cuadrícula por detrás")
    shape = chart.index("Shape {")

    assert grid < shape
