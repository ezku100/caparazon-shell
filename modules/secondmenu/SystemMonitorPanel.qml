import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import "../../theme"
import "../icons"

/*
  Categoría "Monitor del sistema" del menú secundario.

  A la izquierda, seis tarjetas apiladas (CPU, RAM, GPU, Swap, red y
  temperatura) con su valor en vivo y una mini gráfica de las últimas
  muestras; la tarjeta activa va en acento y elige qué métrica se ve a la
  derecha. A la derecha, la tarjeta grande con el modelo del procesador, el
  porcentaje actual, el botón "En la barra" (que abre los interruptores de
  los anillos) y el gráfico. Abajo van actual, máximo, mínimo y media.

  Cada muestra es una fila [cpu, ram, gpu, swap, red, temperatura] que el
  ResourceMonitorService guarda con una muestra por segundo.
*/
Item {
    id: root

    property int cpu: 0
    property int ram: 0
    property int gpu: 0
    property int swap: 0
    property int network: 0
    property int temperature: 0
    property string cpuModel: ""
    property var samples: []
    property var resources: null

    // Métricas que tienen anillo en la barra: aquí se apagan y se encienden.
    readonly property var barMeters: [
        { key: "cpu", label: "CPU" },
        { key: "ram", label: "RAM" },
        { key: "gpu", label: "GPU" },
        { key: "swap", label: "Swap" },
        { key: "network", label: "Red" },
        { key: "temp", label: "Temp" },
        { key: "disks", label: "Discos" }
    ]

    property bool barMenuOpen: false

    function isHidden(key) {
        return resources ? resources.isHidden(key) : false;
    }

    function toggleMeter(key) {
        if (resources)
            resources.toggleMeter(key);
    }

    function closeBarMenu() {
        root.barMenuOpen = false;
    }

    // Métrica elegida en las tarjetas de la izquierda. El orden coincide con
    // el de las muestras que entrega el servicio.
    property int selectedIndex: 0

    readonly property var metrics: [
        {
            label: "CPU",
            unit: "%",
            index: 0,
            source: IconResolver.firstOf([
                "cpu", "indicator-sensors-cpu", "utilities-system-monitor", "computer"])
        },
        {
            label: "RAM",
            unit: "%",
            index: 1,
            source: IconResolver.firstOf([
                "memory", "indicator-sensors-memory", "media-flash", "media-floppy"])
        },
        {
            label: "GPU",
            unit: "%",
            index: 2,
            source: IconResolver.firstOf([
                "video-card", "indicator-sensors-gpu", "video-display", "computer"])
        },
        {
            label: "Swap",
            unit: "%",
            index: 3,
            source: IconResolver.firstOf([
                "drive-harddisk", "drive-harddisk-solidstate", "media-floppy"])
        },
        {
            label: "Red",
            unit: "%",
            index: 4,
            source: IconResolver.firstOf([
                "network-transmit-receive", "network-wired", "network-wireless"])
        },
        {
            label: "Temp",
            unit: "°C",
            index: 5,
            source: IconResolver.firstOf([
                "temperature", "thermometer", "utilities-system-monitor", "computer"])
        },
        {
            label: "Discos",
            unit: "%",
            index: 6,
            source: IconResolver.firstOf([
                "drive-harddisk-root", "drive-multidisk",
                "drive-harddisk-solidstate", "drive-harddisk"])
        }
    ]

    readonly property var metric: root.metrics[root.selectedIndex]
    readonly property bool isNetwork: root.selectedIndex === 4
    readonly property bool isThermal: root.selectedIndex === 5
    readonly property bool isDisks: root.selectedIndex === 6
    readonly property real networkRxBytes: root.resources
        ? root.resources.networkRxBytes : 0
    readonly property real networkTxBytes: root.resources
        ? root.resources.networkTxBytes : 0
    readonly property int diskUsage: root.resources ? root.resources.diskUsage : 0
    readonly property real diskTotalSize: root.resources ? root.resources.diskTotalSize : 0
    readonly property real diskTotalUsed: root.resources ? root.resources.diskTotalUsed : 0
    readonly property real diskTotalAvail: root.resources ? root.resources.diskTotalAvail : 0
    readonly property var disks: root.resources && root.resources.disks
        ? root.resources.disks : []

    function formatRate(bytesPerSec) {
        if (root.resources && typeof root.resources.formatRate === "function")
            return root.resources.formatRate(bytesPerSec);
        const b = Math.max(0, Number(bytesPerSec) || 0);
        if (b < 1024)
            return Math.round(b) + " B/s";
        if (b < 1024 * 1024)
            return (b / 1024).toFixed(1) + " KB/s";
        return (b / (1024 * 1024)).toFixed(1) + " MB/s";
    }

    function formatBytes(bytes) {
        if (root.resources && typeof root.resources.formatBytes === "function")
            return root.resources.formatBytes(bytes);
        const b = Math.max(0, Number(bytes) || 0);
        if (b < 1024 * 1024 * 1024)
            return Math.round(b / (1024 * 1024)) + " MB";
        return Math.round(b / (1024 * 1024 * 1024)) + " GB";
    }

    // Todas las series se separan una sola vez por muestra: así cada mini
    // gráfica y el gráfico grande leen el mismo historial.
    readonly property var allSeries: {
        const rows = root.samples || [];
        const out = [[], [], [], [], [], [], [], [], []];
        for (let r = 0; r < rows.length; r++) {
            const row = rows[r];
            if (!row)
                continue;
            for (let c = 0; c < out.length; c++) {
                if (row.length > c)
                    out[c].push(Number(row[c]) || 0);
                else if (c >= 6)
                    out[c].push(0);
            }
        }
        return out;
    }

    // Serie de la métrica elegida: los valores de las muestras.
    readonly property var series: root.allSeries[root.metric.index] || []
    readonly property var rxSeries: root.allSeries[7] || []
    readonly property var txSeries: root.allSeries[8] || []

    readonly property real rxMax: {
        let max = 0;
        for (let i = 0; i < root.rxSeries.length; i++)
            max = Math.max(max, root.rxSeries[i]);
        return max;
    }

    readonly property real txMax: {
        let max = 0;
        for (let i = 0; i < root.txSeries.length; i++)
            max = Math.max(max, root.txSeries[i]);
        return max;
    }

    readonly property real networkAxisMax: {
        const peak = Math.max(root.rxMax, root.txMax,
            root.networkRxBytes, root.networkTxBytes);
        if (peak <= 10240)
            return 10240;
        if (peak <= 102400)
            return Math.ceil(peak / 10240) * 10240;
        if (peak <= 1048576)
            return Math.ceil(peak / 102400) * 102400;
        return Math.ceil(peak / 1048576) * 1048576;
    }

    readonly property real seriesMax: {
        let max = 0;
        for (let i = 0; i < root.series.length; i++)
            max = Math.max(max, root.series[i]);
        return max;
    }

    readonly property real seriesMin: {
        let min = Infinity;
        for (let i = 0; i < root.series.length; i++)
            min = Math.min(min, root.series[i]);
        return root.series.length ? min : 0;
    }

    readonly property real seriesAvg: {
        if (root.series.length === 0)
            return 0;
        let sum = 0;
        for (let i = 0; i < root.series.length; i++)
            sum += root.series[i];
        return sum / root.series.length;
    }

    function valueFor(index) {
        switch (index) {
        case 0: return root.cpu;
        case 1: return root.ram;
        case 2: return root.gpu;
        case 3: return root.swap;
        case 4: return root.network;
        case 5: return root.temperature;
        default: return root.diskUsage;
        }
    }

    function formatFor(index, value) {
        return Math.round(Number(value) || 0) + root.metrics[index].unit;
    }

    // Valor en vivo de la métrica elegida (la última muestra puede tardar
    // un instante en llegar).
    readonly property real currentValue: root.valueFor(root.selectedIndex)

    // Escala del eje: los porcentajes van de 0 a 100; la temperatura se
    // ajusta a los valores medidos para que la curva llene el gráfico.
    readonly property real axisMin: {
        if (!root.isThermal)
            return 0;
        const base = Math.max(0, Math.floor(root.seriesMin - 5));
        return base;
    }

    readonly property real axisMax: {
        if (!root.isThermal)
            return 100;
        const span = Math.max(20, root.seriesMax - root.axisMin);
        return Math.ceil((root.seriesMax + 5) / 10) * 10;
    }

    function formatValue(value) {
        return Math.round(value) + root.metric.unit;
    }

    Row {
        id: mainLayout
        anchors.fill: parent
        spacing: 12

        // ── Columna izquierda: tarjetas de métrica con mini gráfica ─────
        Column {
            id: metricsColumn
            width: Math.max(168, Math.min(200,
                Math.round(mainLayout.width * 0.27)))
            height: parent.height
            spacing: 7

            Repeater {
                model: root.metrics

                delegate: Rectangle {
                    id: tab

                    required property int index
                    required property var modelData

                    readonly property bool selected: root.selectedIndex === tab.index

                    width: metricsColumn.width
                    height: (metricsColumn.height
                        - metricsColumn.spacing * (root.metrics.length - 1))
                        / root.metrics.length
                    radius: 16
                    color: tab.selected
                        ? Theme.m3Primary
                        : (tabHover.hovered ? Theme.chipHover : Theme.chip)

                    Behavior on color {
                        ColorAnimation { duration: Theme.durFast }
                    }

                    Column {
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        anchors.right: spark.left
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            text: tab.modelData.label
                            color: tab.selected
                                ? Qt.alpha(Theme.m3OnPrimary, 0.88)
                                : Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: root.formatFor(tab.index,
                                root.valueFor(tab.index))
                            color: tab.selected ? Theme.m3OnPrimary : Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 19
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                    }

                    // Mini gráfica de la tarjeta: área con relleno tonal y
                    // la línea de la serie de esa métrica.
                    Item {
                        id: spark
                        anchors.right: parent.right
                        anchors.rightMargin: 12
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.max(54, Math.round(tab.width * 0.43))
                        height: Math.max(24, Math.min(40, tab.height - 22))

                        readonly property var values: root.allSeries[tab.index] || []
                        readonly property color lineColor: tab.selected
                            ? Theme.m3OnPrimary : Theme.m3Primary
                        readonly property color fillColor: tab.selected
                            ? Theme.m3OnPrimary : Theme.m3Primary
                        readonly property bool thermal: tab.index === 5

                        readonly property real lowValue: {
                            if (!spark.thermal)
                                return 0;
                            let low = Infinity;
                            const rows = spark.values || [];
                            for (let i = 0; i < rows.length; i++)
                                low = Math.min(low, Number(rows[i]) || 0);
                            if (!isFinite(low))
                                return 0;
                            return Math.max(0, Math.floor(low - 4));
                        }

                        readonly property real highValue: {
                            if (!spark.thermal)
                                return 100;
                            let high = -Infinity;
                            const rows = spark.values || [];
                            for (let i = 0; i < rows.length; i++)
                                high = Math.max(high, Number(rows[i]) || 0);
                            if (!isFinite(high))
                                return 100;
                            return Math.max(spark.lowValue + 10,
                                Math.ceil(high + 4));
                        }

                        readonly property string areaPath: spark.buildPath(true)
                        readonly property string linePath: spark.buildPath(false)

                        function buildPath(close) {
                            const rows = spark.values || [];
                            const w = spark.width;
                            const h = spark.height;
                            if (rows.length === 0 || w <= 0 || h <= 0)
                                return "";
                            const span = Math.max(1,
                                spark.highValue - spark.lowValue);
                            const top = 3;
                            const usable = Math.max(1, h - top - 2);
                            let path = "";
                            if (rows.length === 1) {
                                const value = Math.max(spark.lowValue,
                                    Math.min(spark.highValue,
                                        Number(rows[0]) || 0));
                                const y = top + (1 - (value - spark.lowValue)
                                    / span) * usable;
                                path = "M0.00," + y.toFixed(2) + " L"
                                    + w.toFixed(2) + "," + y.toFixed(2);
                            } else {
                                const step = w / (rows.length - 1);
                                for (let i = 0; i < rows.length; i++) {
                                    const value = Math.max(spark.lowValue,
                                        Math.min(spark.highValue,
                                            Number(rows[i]) || 0));
                                    const x = i * step;
                                    const y = top + (1 - (value - spark.lowValue)
                                        / span) * usable;
                                    path += (i === 0 ? "M" : " L")
                                        + x.toFixed(2) + "," + y.toFixed(2);
                                }
                            }
                            if (close) {
                                path += " L" + w.toFixed(2) + "," + h.toFixed(2)
                                    + " L0," + h.toFixed(2) + " Z";
                            }
                            return path;
                        }

                        Shape {
                            anchors.fill: parent
                            antialiasing: true
                            preferredRendererType: Shape.CurveRenderer

                            ShapePath {
                                fillGradient: LinearGradient {
                                    x1: 0
                                    y1: 0
                                    x2: 0
                                    y2: spark.height

                                    GradientStop {
                                        position: 0.0
                                        color: Qt.alpha(spark.fillColor, 0.36)
                                    }
                                    GradientStop {
                                        position: 1.0
                                        color: Qt.alpha(spark.fillColor, 0.0)
                                    }
                                }
                                strokeColor: "transparent"

                                PathSvg {
                                    path: spark.areaPath
                                }
                            }

                            ShapePath {
                                fillColor: "transparent"
                                strokeColor: spark.lineColor
                                strokeWidth: 1.6
                                capStyle: ShapePath.RoundCap
                                joinStyle: ShapePath.RoundJoin

                                PathSvg {
                                    path: spark.linePath
                                }
                            }
                        }
                    }

                    HoverHandler {
                        id: tabHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.selectedIndex = tab.index
                    }
                }
            }
        }

        // ── Columna derecha: gráfico grande y estadísticas ──────────────
        Column {
            id: rightColumn
            width: mainLayout.width - metricsColumn.width - mainLayout.spacing
            height: mainLayout.height
            spacing: 10

            Rectangle {
                id: chartCard
                width: parent.width
                height: parent.height - statsRow.height - rightColumn.spacing
                radius: 16
                color: Theme.chip

                // Cabecera: métrica y modelo a la izquierda; valor gigante y
                // botón "En la barra" a la derecha.
                Item {
                    id: chartHeader
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.topMargin: 14
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    height: 72

                    IconImage {
                        id: chartIcon
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.topMargin: 3
                        implicitSize: 17
                        source: root.metric.source
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: Theme.iconTintMuted
                        }
                    }

                    Column {
                        anchors.left: chartIcon.right
                        anchors.leftMargin: 8
                        anchors.right: bigValue.left
                        anchors.rightMargin: 12
                        anchors.top: parent.top
                        spacing: 1

                        Text {
                            width: parent.width
                            text: root.metric.label
                            color: Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            text: root.isDisks
                                ? (root.formatBytes(root.diskTotalUsed) + " usados  ·  "
                                    + root.formatBytes(root.diskTotalAvail) + " libres")
                                : (root.isNetwork
                                    ? ("↓ " + root.formatRate(root.networkRxBytes)
                                        + "  ·  ↑ " + root.formatRate(root.networkTxBytes))
                                    : (root.cpuModel.length > 0
                                        ? root.cpuModel : "Procesador"))
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    Text {
                        id: bigValue
                        anchors.right: parent.right
                        anchors.top: parent.top
                        anchors.topMargin: -3
                        text: root.formatValue(root.currentValue)
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 36
                        font.weight: Font.DemiBold
                    }

                    Rectangle {
                        id: barButton
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        width: barButtonRow.implicitWidth + 22
                        height: 24
                        radius: 12
                        color: root.barMenuOpen
                            ? Theme.chipHover
                            : (barButtonHover.hovered
                                ? Theme.chipHover
                                : Qt.alpha(Theme.chipHover, 0.78))
                        border.width: 1
                        border.color: Theme.hairline

                        Row {
                            id: barButtonRow
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: "En la barra"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 9
                                font.weight: Font.DemiBold
                            }

                            IconImage {
                                anchors.verticalCenter: parent.verticalCenter
                                implicitSize: 11
                                source: IconResolver.firstOf(["pan-down", "go-down"])
                                layer.enabled: true
                                layer.effect: MultiEffect {
                                    colorization: 1.0
                                    colorizationColor: root.barMenuOpen
                                        ? Theme.m3Primary : Theme.iconTintMuted
                                }
                            }
                        }

                        HoverHandler {
                            id: barButtonHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.barMenuOpen = !root.barMenuOpen
                        }
                    }
                }

                Item {
                    id: chartArea
                    anchors.fill: parent
                    anchors.topMargin: 92
                    anchors.bottomMargin: root.isDisks ? 14 : 28
                    anchors.leftMargin: 16
                    anchors.rightMargin: root.isDisks ? 16 : (root.isNetwork ? 66 : 46)

                    // Cuadrícula por detrás de la curva, con las marcas del eje.
                    Repeater {
                        model: root.isDisks ? 0 : 5

                        delegate: Rectangle {
                            required property int index

                            width: chartArea.width
                            height: 1
                            y: chartArea.height * (1 - index / 4) - 0.5
                            color: Theme.hairline
                        }
                    }

                    // Curva y área bajo la curva en un solo motor de trazado
                    // que ya usan los anillos de la barra. En Red se dibujan
                    // dos series: bajada (primario) y subida (terciario).
                    readonly property string linePath: chartArea.buildPath(false)
                    readonly property string areaPath: chartArea.buildPath(true)
                    readonly property string rxLinePath:
                        chartArea.buildSeriesPath(root.rxSeries, 0, root.networkAxisMax, false)
                    readonly property string rxAreaPath:
                        chartArea.buildSeriesPath(root.rxSeries, 0, root.networkAxisMax, true)
                    readonly property string txLinePath:
                        chartArea.buildSeriesPath(root.txSeries, 0, root.networkAxisMax, false)
                    readonly property string txAreaPath:
                        chartArea.buildSeriesPath(root.txSeries, 0, root.networkAxisMax, true)

                    function buildSeriesPath(data, minVal, maxVal, close) {
                        const w = chartArea.width;
                        const h = chartArea.height;
                        if (!data || data.length < 2 || w <= 0 || h <= 0)
                            return "";

                        const span = Math.max(1, maxVal - minVal);
                        const step = w / (data.length - 1);
                        let path = "";

                        for (let i = 0; i < data.length; i++) {
                            const value = Math.max(minVal, Math.min(maxVal, data[i]));
                            const x = i * step;
                            const y = h - ((value - minVal) / span) * h;
                            path += (i === 0 ? "M" : " L") + x.toFixed(2) + ","
                                + y.toFixed(2);
                        }

                        if (close)
                            path += " L" + w.toFixed(2) + "," + h.toFixed(2)
                                + " L0," + h.toFixed(2) + " Z";
                        return path;
                    }

                    function buildPath(close) {
                        return chartArea.buildSeriesPath(
                            root.series, root.axisMin, root.axisMax, close);
                    }

                    Shape {
                        anchors.fill: parent
                        visible: !root.isNetwork && !root.isDisks
                        antialiasing: true
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            fillColor: Qt.alpha(Theme.m3Primary, 0.18)
                            strokeColor: "transparent"

                            PathSvg {
                                path: chartArea.areaPath
                            }
                        }

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: Theme.m3Primary
                            strokeWidth: 2
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin

                            PathSvg {
                                path: chartArea.linePath
                            }
                        }
                    }

                    Shape {
                        anchors.fill: parent
                        visible: root.isNetwork
                        antialiasing: true
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            fillColor: Qt.alpha(Theme.m3Primary, 0.20)
                            strokeColor: "transparent"

                            PathSvg {
                                path: chartArea.rxAreaPath
                            }
                        }

                        ShapePath {
                            fillColor: Qt.alpha(Theme.m3Tertiary, 0.14)
                            strokeColor: "transparent"

                            PathSvg {
                                path: chartArea.txAreaPath
                            }
                        }

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: Theme.m3Primary
                            strokeWidth: 2
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin

                            PathSvg {
                                path: chartArea.rxLinePath
                            }
                        }

                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: Theme.m3Tertiary
                            strokeWidth: 2
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin

                            PathSvg {
                                path: chartArea.txLinePath
                            }
                        }
                    }

                    // Punto de la última muestra.
                    Rectangle {
                        id: lastDot
                        width: 7
                        height: 7
                        radius: width / 2
                        color: Theme.m3Primary
                        visible: !root.isNetwork && !root.isDisks && root.series.length > 1

                        readonly property real span: Math.max(1,
                            root.axisMax - root.axisMin)
                        readonly property real value: root.series.length
                            ? root.series[root.series.length - 1]
                            : 0

                        x: chartArea.width - width / 2
                        y: chartArea.height
                            - ((Math.max(root.axisMin, Math.min(root.axisMax, value))
                                - root.axisMin) / span) * chartArea.height
                            - height / 2
                    }

                    Rectangle {
                        id: rxDot
                        width: 7
                        height: 7
                        radius: width / 2
                        color: Theme.m3Primary
                        visible: root.isNetwork && root.rxSeries.length > 1

                        readonly property real value: root.rxSeries.length
                            ? root.rxSeries[root.rxSeries.length - 1] : 0

                        x: chartArea.width - width / 2
                        y: chartArea.height
                            - (Math.min(root.networkAxisMax, value)
                                / Math.max(1, root.networkAxisMax)) * chartArea.height
                            - height / 2
                    }

                    Rectangle {
                        id: txDot
                        width: 7
                        height: 7
                        radius: width / 2
                        color: Theme.m3Tertiary
                        visible: root.isNetwork && root.txSeries.length > 1

                        readonly property real value: root.txSeries.length
                            ? root.txSeries[root.txSeries.length - 1] : 0

                        x: chartArea.width - width / 2
                        y: chartArea.height
                            - (Math.min(root.networkAxisMax, value)
                                / Math.max(1, root.networkAxisMax)) * chartArea.height
                            - height / 2
                    }

                    // Lista de discos con barra de uso, ocupado y libre.
                    Flickable {
                        visible: root.isDisks
                        anchors.fill: parent
                        clip: true
                        contentWidth: width
                        contentHeight: disksCol.implicitHeight
                        boundsBehavior: Flickable.StopAtBounds

                        Column {
                            id: disksCol
                            width: parent.width
                            spacing: 10

                            Repeater {
                                model: root.disks

                                delegate: Rectangle {
                                    id: diskRow
                                    required property var modelData
                                    readonly property int pct:
                                        Math.max(0, Math.min(100, Number(modelData.percent) || 0))

                                    width: disksCol.width
                                    height: 62
                                    radius: 14
                                    color: Theme.m3SurfaceContainer

                                    Column {
                                        anchors.fill: parent
                                        anchors.leftMargin: 12
                                        anchors.rightMargin: 12
                                        anchors.topMargin: 8
                                        anchors.bottomMargin: 8
                                        spacing: 5

                                        Item {
                                            width: parent.width
                                            height: 16

                                            Text {
                                                anchors.left: parent.left
                                                anchors.right: pctLabel.left
                                                anchors.rightMargin: 8
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: diskRow.modelData.label
                                                    + "  (" + diskRow.modelData.mount
                                                    + " · " + diskRow.modelData.fstype + ")"
                                                color: Theme.text
                                                font.family: Theme.fontUI
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                                elide: Text.ElideRight
                                            }

                                            Text {
                                                id: pctLabel
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: diskRow.pct + "%"
                                                color: diskRow.pct >= 90
                                                    ? Theme.m3Error : Theme.m3Primary
                                                font.family: Theme.fontUI
                                                font.pixelSize: 12
                                                font.weight: Font.DemiBold
                                            }
                                        }

                                        Rectangle {
                                            width: parent.width
                                            height: 6
                                            radius: 3
                                            color: Theme.hairline

                                            Rectangle {
                                                width: parent.width * (diskRow.pct / 100)
                                                height: parent.height
                                                radius: 3
                                                color: diskRow.pct >= 90
                                                    ? Theme.m3Error : Theme.m3Primary
                                            }
                                        }

                                        Item {
                                            width: parent.width
                                            height: 14

                                            Text {
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "Ocupado: " + root.formatBytes(diskRow.modelData.used)
                                                    + "  ·  Libre: " + root.formatBytes(diskRow.modelData.avail)
                                                color: Theme.textDim
                                                font.family: Theme.fontUI
                                                font.pixelSize: 10
                                            }

                                            Text {
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                text: "Total: " + root.formatBytes(diskRow.modelData.size)
                                                color: Theme.textDim
                                                font.family: Theme.fontUI
                                                font.pixelSize: 10
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Marcas del eje vertical.
                Item {
                    id: axisLabels
                    visible: !root.isDisks
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.top: chartArea.top
                    anchors.bottom: chartArea.bottom
                    width: root.isNetwork ? 54 : 34

                    Repeater {
                        model: 5

                        delegate: Text {
                            required property int index

                            anchors.right: parent.right
                            y: (axisLabels.height - implicitHeight) * (1 - index / 4)
                            text: root.isNetwork
                                ? root.formatRate(root.networkAxisMax * (index / 4))
                                : (Math.round(root.axisMin
                                    + (root.axisMax - root.axisMin) * (index / 4))
                                    + root.metric.unit)
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 9
                        }
                    }
                }

                // Leyenda bajada / subida en la vista de Red.
                Row {
                    visible: root.isNetwork
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 9
                    spacing: 12

                    Row {
                        spacing: 5

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 7
                            height: 7
                            radius: 3.5
                            color: Theme.m3Primary
                        }

                        Text {
                            text: "Bajada"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 9
                            font.weight: Font.Medium
                        }
                    }

                    Row {
                        spacing: 5

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 7
                            height: 7
                            radius: 3.5
                            color: Theme.m3Tertiary
                        }

                        Text {
                            text: "Subida"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 9
                            font.weight: Font.Medium
                        }
                    }
                }

                // Marcas de tiempo en el borde inferior.
                Text {
                    visible: !root.isDisks
                    anchors.left: parent.left
                    anchors.bottom: parent.bottom
                    anchors.leftMargin: 16
                    anchors.bottomMargin: 9
                    text: "hace 2 min"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 9
                }

                Text {
                    visible: !root.isDisks
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.rightMargin: 16
                    anchors.bottomMargin: 9
                    text: "ahora"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 9
                }
            }

            // Estadísticas de la ventana muestreada.
            Row {
                id: statsRow
                width: parent.width
                height: 68
                spacing: 8

                Repeater {
                    model: root.isDisks
                        ? [
                            { label: "Discos", display: String(root.disks.length), accent: Theme.text },
                            { label: "Ocupado", display: root.formatBytes(root.diskTotalUsed), accent: Theme.m3Primary },
                            { label: "Libre", display: root.formatBytes(root.diskTotalAvail), accent: Theme.m3Tertiary },
                            { label: "Total", display: root.formatBytes(root.diskTotalSize), accent: Theme.text }
                        ]
                        : (root.isNetwork
                            ? [
                                { label: "Bajada", display: root.formatRate(root.networkRxBytes), accent: Theme.m3Primary },
                                { label: "Subida", display: root.formatRate(root.networkTxBytes), accent: Theme.m3Tertiary },
                                { label: "Máx ↓", display: root.formatRate(root.rxMax), accent: Theme.text },
                                { label: "Máx ↑", display: root.formatRate(root.txMax), accent: Theme.text }
                            ]
                            : [
                                { label: "Actual", value: root.currentValue },
                                { label: "Máx", value: root.seriesMax },
                                { label: "Mín", value: root.seriesMin },
                                { label: "Media", value: root.seriesAvg }
                            ])

                    delegate: Rectangle {
                        id: stat

                        required property var modelData

                        width: Math.floor((statsRow.width
                            - (statsRow.spacing * 3)) / 4)
                        height: statsRow.height
                        radius: 16
                        color: Theme.chip

                        Column {
                            anchors.centerIn: parent
                            spacing: 3

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: stat.modelData.label
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 10
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: stat.modelData.display !== undefined
                                    ? stat.modelData.display
                                    : root.formatValue(stat.modelData.value)
                                color: stat.modelData.accent !== undefined
                                    ? stat.modelData.accent : Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: (root.isNetwork || root.isDisks) ? 14 : 17
                                font.weight: Font.DemiBold
                            }
                        }
                    }
                }
            }
        }
    }

    // Capa del menú de "En la barra": un clic fuera lo cierra.
    Item {
        id: menuLayer
        anchors.fill: parent
        z: 50
        visible: root.barMenuOpen

        MouseArea {
            anchors.fill: parent
            onClicked: root.closeBarMenu()
        }

        Rectangle {
            id: barMenu
            width: 204
            height: barMenuContent.implicitHeight + 20
            x: Math.max(8, root.width - 16 - width)
            y: 92
            radius: 16
            color: Theme.chip
            border.width: 1
            border.color: Theme.m3Outline

            Column {
                id: barMenuContent
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                anchors.topMargin: 10
                spacing: 2

                Text {
                    width: parent.width
                    text: "Anillos en la barra"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    bottomPadding: 2
                }

                Repeater {
                    model: root.barMeters

                    delegate: Rectangle {
                        id: meterToggle

                        required property var modelData

                        readonly property bool shown:
                            !root.isHidden(meterToggle.modelData.key)

                        width: parent.width
                        height: 30
                        radius: 10
                        color: meterToggleHover.hovered
                            ? Theme.chipHover : "transparent"

                        Row {
                            anchors.left: parent.left
                            anchors.leftMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8

                            // Punto de estado: relleno si el anillo está en
                            // la barra, hueco si está apagado.
                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 8
                                height: 8
                                radius: width / 2
                                color: meterToggle.shown
                                    ? Theme.m3Primary : "transparent"
                                border.width: meterToggle.shown ? 0 : 1
                                border.color: Theme.textDim
                            }

                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: meterToggle.modelData.label
                                color: meterToggle.shown
                                    ? Theme.text : Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                            }
                        }

                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: meterToggle.shown ? "Visible" : "Oculta"
                            color: meterToggle.shown
                                ? Theme.m3Primary : Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 9
                            font.weight: Font.Medium
                        }

                        HoverHandler {
                            id: meterToggleHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.toggleMeter(meterToggle.modelData.key)
                        }
                    }
                }
            }
        }
    }
}
