import Quickshell
import Quickshell.Services.UPower
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../../theme"
import "../../components"
import "../icons"
import "../icons/BarIcons.js" as BarIcons

// Batería de la ROG Ally / portátiles (UPower), inspirado en el indicador
// circular de Ambxst: anillo de carga, icono de batería y porcentaje visible.
// Pulsar abre Configs rápidas, donde están el perfil energético y los
// controles de potencia. Al pasar el ratón muestra estado y tiempo restante.
Item {
    id: root

    property bool vertical: false
    // Posición de la barra para orientar el globo de ayuda (Bar.qml puede
    // pasarlos; por defecto, barra horizontal arriba).
    property bool tipAbove: false
    property bool barAtLeft: false
    property var barScreen: null

    signal activated()

    readonly property var device: UPower.displayDevice
    readonly property bool available: root.device !== null
        && root.device !== undefined
        && root.device.ready === true
        && root.device.isPresent !== false
        && root.device.type === UPowerDeviceType.Battery
    readonly property int percentage: root.available
        ? Math.max(0, Math.min(100, Math.round(root.device.percentage * 100)))
        : 0
    readonly property bool charging: root.available
        && root.device.state === UPowerDeviceState.Charging
    readonly property bool pluggedIn: root.available
        && (root.device.state === UPowerDeviceState.Charging
            || root.device.state === UPowerDeviceState.FullyCharged
            || root.device.state === UPowerDeviceState.PendingCharge
            || UPower.onBattery === false)
    readonly property bool low: root.available && !root.pluggedIn
        && root.percentage <= 20
    readonly property bool critical: root.available && !root.pluggedIn
        && root.percentage <= 10
    readonly property color batteryColor: root.critical
        ? Theme.m3Error
        : (root.low ? Theme.m3Error : Theme.m3Primary)
    property bool tipVisible: false

    function formatTime(seconds) {
        if (!(seconds > 0) || !isFinite(seconds))
            return "";
        const total = Math.max(1, Math.round(seconds / 60));
        const hours = Math.floor(total / 60);
        const minutes = total % 60;
        if (hours > 0)
            return minutes > 0
                ? hours + " h " + minutes + " min"
                : hours + " h";
        return minutes + " min";
    }

    readonly property string tooltipText: {
        if (!root.available)
            return "";
        const base = "Batería " + root.percentage + " %";
        if (root.charging) {
            const time = root.formatTime(root.device.timeToFull);
            return base + " · Cargando"
                + (time ? " · " + time + " para llenar" : "");
        }
        if (root.pluggedIn)
            return base + " · Conectada";
        const time = root.formatTime(root.device.timeToEmpty);
        return base + (time ? " · " + time + " restantes" : "");
    }

    // Icono propio de la barra: contorno de batería y rayo si carga, para
    // que no dependa del glifo sólido de algunos temas (Tela).
    readonly property string customIconSource: Qt.resolvedUrl(
        root.charging
            ? "../../assets/icons/bar/battery-charging.svg"
            : "../../assets/icons/bar/battery.svg")

    // Las cadenas de iconos viven en BarIcons.js, con alternativas explícitas
    // para Tela-circle-black-dark: battery-good-charging,
    // battery-full-charging, battery-full-charged, battery-full, battery-good,
    // battery-medium, battery-low, battery-caution, battery-empty-symbolic,
    // battery y battery-symbolic. Así nunca queda vacío en el tema activo.
    function batteryIconNames() {
        return BarIcons.batteryNames(
            root.percentage, root.charging, root.pluggedIn);
    }

    // Icono lineal preferido: batería, carga o batería baja.
    readonly property string lineIconName: BarIcons.batteryLineName(
        root.percentage, root.charging, root.pluggedIn)

    // Mismo círculo de 26 px que el resto de indicadores de la barra: sólo
    // icono + anillo de carga, sin texto de porcentaje al lado.
    implicitWidth: 28
    implicitHeight: 26
    visible: root.available

    Item {
        id: dial
        width: 26
        height: 26
        anchors.centerIn: parent

        StyledSurface {
            id: background
            anchors.fill: parent
            visible: !root.low
            variant: hover.hovered ? "focus" : "chip"
            radius: width / 2
            showBorder: false
        }

        Rectangle {
            anchors.fill: parent
            visible: root.low
            radius: width / 2
            color: Qt.alpha(Theme.m3Error, 0.20)
        }

        Shape {
            anchors.fill: parent
            antialiasing: true
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                strokeWidth: 2
                strokeColor: Theme.hairline
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap

                PathAngleArc {
                    centerX: 13
                    centerY: 13
                    radiusX: 12
                    radiusY: 12
                    startAngle: -90
                    sweepAngle: 360
                }
            }

            ShapePath {
                strokeWidth: 2
                strokeColor: root.batteryColor
                fillColor: "transparent"
                capStyle: root.percentage > 0
                    ? ShapePath.RoundCap
                    : ShapePath.FlatCap

                PathAngleArc {
                    centerX: 13
                    centerY: 13
                    radiusX: 12
                    radiusY: 12
                    startAngle: -90
                    sweepAngle: 360 * Math.max(0, Math.min(1,
                        root.percentage / 100))
                }
            }
        }

        LineIcon {
            id: lineIcon
            anchors.centerIn: parent
            // El glifo de batería es más estrecho que los demás; 18 px le da
            // el mismo peso visual que el resto de iconos.
            name: root.lineIconName
            size: 18
            color: root.low ? Theme.m3Error : Theme.iconTint
        }

        // Respaldo temático si algún día falta el SVG lineal.
        IconImage {
            anchors.centerIn: parent
            // El glifo de batería es más estrecho que los demás; 18 px le da
            // el mismo peso visual que el resto de iconos.
            implicitSize: 18
            source: IconResolver.firstOf(
                [root.customIconSource].concat(root.batteryIconNames()))
            visible: !lineIcon.available
            layer.enabled: true
            layer.effect: MultiEffect {
                colorization: 1.0
                colorizationColor: root.low ? Theme.m3Error : Theme.iconTint
            }
        }
    }

    Timer {
        id: tipDelay
        interval: 350
        repeat: false
        onTriggered: if (hover.hovered)
            root.tipVisible = true
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor

        onHoveredChanged: {
            if (hovered) {
                tipDelay.restart();
            } else {
                tipDelay.stop();
                root.tipVisible = false;
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        cursorShape: Qt.PointingHandCursor
        onPressed: {
            tipDelay.stop();
            root.tipVisible = false;
        }
        onClicked: root.activated()
    }

    TextMetrics {
        id: tooltipMetrics
        font.family: Theme.fontUI
        font.pixelSize: 13
        font.weight: Font.Medium
        text: root.tooltipText
    }

    readonly property int tooltipWidth: Math.max(120,
        Math.ceil(tooltipMetrics.width) + 28)

    Loader {
        active: root.tooltipText !== ""
        sourceComponent: BarPopup {
            opened: root.tipVisible
            anchorItem: root
            barScreen: root.barScreen
            menusAbove: root.tipAbove
            vertical: root.vertical
            barAtLeft: root.barAtLeft
            cardWidth: root.tooltipWidth
            cardHeight: 36

            contentComponent: Component {
                Item {
                    id: body
                    anchors.fill: parent

                    MultiEffect {
                        source: bubble
                        anchors.fill: bubble
                        blurMax: 24
                        shadowEnabled: true
                        shadowColor: Theme.shadowColor
                        shadowOpacity: 0.20
                        shadowBlur: 0.32
                        shadowHorizontalOffset: root.vertical
                            ? (root.barAtLeft ? 3 : -3)
                            : 0
                        shadowVerticalOffset: root.vertical
                            ? 0 : (root.tipAbove ? -3 : 3)
                    }

                    Rectangle {
                        id: bubble
                        anchors.fill: parent
                        radius: 16
                        color: Theme.surface
                    }

                    Text {
                        id: tipContent
                        anchors.centerIn: parent
                        text: root.tooltipText
                        color: Theme.m3OnSurface
                        font.family: Theme.fontUI
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        wrapMode: Text.NoWrap
                        elide: Text.ElideNone
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }
}
