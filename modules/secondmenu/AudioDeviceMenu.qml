import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"
import "../icons/BarIcons.js" as BarIcons

// Lista de dispositivos de audio que se despliega bajo un slider de Configs
// rápidas y, debajo, mezclador de las aplicaciones (streams de PipeWire)
// que están reproduciendo o grabando. Recibe los nodos ya filtrados (sin
// monitores ni streams para la lista de dispositivos) y avisa con
// `selected` al elegir un dispositivo; el panel decide qué hacer con el nodo.
Item {
    id: root

    property var devices: []
    property string defaultName: ""
    property string checkSource: ""
    // Streams de PipeWire (salida o entrada) para el volumen por aplicación.
    property var streams: []
    // Protección auditiva: limita las subidas bruscas de volumen.
    property bool protectionEnabled: true
    property real maxJump: 0.15

    signal selected(var node)

    implicitHeight: list.implicitHeight

    function clampVolume(current, target) {
        const bounded = Math.max(0, Math.min(1, target));
        if (!root.protectionEnabled || root.maxJump <= 0)
            return bounded;
        const jump = bounded - current;
        if (jump <= 0 || jump <= root.maxJump)
            return bounded;
        return Math.max(0, Math.min(1, current + root.maxJump));
    }

    function streamLabel(node) {
        if (!node)
            return "Aplicación";
        const props = node.properties || {};
        const app = String(props["application.name"]
            || props["application.process.binary"] || "").trim();
        if (app.length > 0)
            return app;
        const fallback = String(node.description || node.name || "").trim();
        return fallback.length > 0 ? fallback : "Aplicación";
    }

    function percentLabel(volume, muted) {
        if (muted)
            return "Mudo";
        const value = Number(volume);
        if (!isFinite(value) || value < 0)
            return "0 %";
        return Math.round(Math.min(1, value) * 100) + " %";
    }

    Column {
        id: list
        width: parent.width
        spacing: 2

        Repeater {
            model: root.devices

            delegate: StyledSurface {
                id: row

                required property var modelData

                readonly property bool isDefault: modelData.name === root.defaultName

                width: list.width
                height: 40
                radius: Theme.radius
                variant: hover.hovered ? "focus" : "chip"
                showBorder: false

                HoverHandler {
                    id: hover
                    cursorShape: Qt.PointingHandCursor
                }

                Text {
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.right: check.left
                    anchors.rightMargin: 8
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.description || row.modelData.name
                    color: row.isDefault ? Theme.m3Primary : Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                    font.weight: row.isDefault ? Font.DemiBold : Font.Normal
                    elide: Text.ElideRight
                }

                IconImage {
                    id: check
                    visible: row.isDefault
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    implicitSize: 14
                    source: root.checkSource
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: Theme.m3Primary
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.selected(modelData)
                }
            }
        }

        Text {
            visible: root.devices.length === 0 && root.streams.length === 0
            width: parent.width
            topPadding: 6
            bottomPadding: 6
            text: "No hay dispositivos"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
        }

        // ── Mezclador por aplicación ──────────────────────────────────
        Item {
            visible: root.streams.length > 0
            width: parent.width
            height: visible ? 28 : 0

            Rectangle {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 4
                height: 1
                color: Theme.hairline
            }

            Text {
                anchors.left: parent.left
                anchors.leftMargin: 10
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 4
                text: "Aplicaciones"
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 11
            }
        }

        Repeater {
            model: root.streams

            delegate: Item {
                id: streamRow

                required property var modelData

                readonly property bool hasAudio: modelData !== null
                    && modelData !== undefined && modelData.audio !== null
                    && modelData.audio !== undefined
                readonly property real volume: hasAudio
                    ? (Number(modelData.audio.volume) || 0) : 0
                readonly property bool muted: hasAudio
                    ? modelData.audio.muted === true : false
                property bool dragging: false
                property real dragValue: 0
                readonly property real shownVolume: dragging ? dragValue : volume

                width: list.width
                height: 72

                StyledSurface {
                    id: muteButton
                    anchors.left: parent.left
                    anchors.leftMargin: 2
                    anchors.top: parent.top
                    width: 36
                    height: 36
                    radius: 10
                    variant: muteHover.hovered ? "focus" : "chip"
                    showBorder: false

                    HoverHandler {
                        id: muteHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 16
                        source: IconResolver.firstOf(BarIcons.volumeNames(
                            streamRow.muted, streamRow.shownVolume, false))
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: streamRow.muted
                                ? Theme.m3Error : Theme.iconTint
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: streamRow.hasAudio
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (streamRow.hasAudio)
                                streamRow.modelData.audio.muted =
                                    !streamRow.modelData.audio.muted;
                        }
                    }
                }

                Text {
                    anchors.left: muteButton.right
                    anchors.leftMargin: 6
                    anchors.right: streamPercent.left
                    anchors.rightMargin: 6
                    anchors.top: parent.top
                    anchors.topMargin: 8
                    text: root.streamLabel(streamRow.modelData)
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }

                Text {
                    id: streamPercent
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.top: parent.top
                    anchors.topMargin: 9
                    text: root.percentLabel(streamRow.shownVolume, streamRow.muted)
                    color: streamRow.muted ? Theme.m3Error : Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                }

                Item {
                    id: streamSlider
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.bottom: parent.bottom
                    height: 36

                    function valueAt(x) {
                        const usable = streamTrack.width;
                        if (usable <= 0)
                            return 0;
                        const local = streamTrack.mapFromItem(
                            streamSlider, x, 0).x;
                        return Math.max(0, Math.min(1, local / usable));
                    }

                    Rectangle {
                        id: streamTrack
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 12
                        radius: height / 2
                        color: Theme.hairline

                        Rectangle {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            height: parent.height
                            radius: height / 2
                            width: parent.width * Math.max(0,
                                Math.min(1, streamRow.shownVolume))
                            color: streamRow.muted
                                ? Theme.textDim : Theme.m3Primary
                        }

                        Rectangle {
                            width: 16
                            height: 16
                            radius: width / 2
                            color: streamRow.muted
                                ? Theme.textDim : Theme.m3Primary
                            border.width: 2
                            border.color: Theme.surface
                            x: Math.max(0, Math.min(parent.width - width,
                                parent.width * Math.max(0,
                                    Math.min(1, streamRow.shownVolume))
                                - width / 2))
                            y: (parent.height - height) / 2
                        }
                    }

                    MouseArea {
                        anchors.fill: parent
                        enabled: streamRow.hasAudio
                        cursorShape: Qt.PointingHandCursor
                        preventStealing: true
                        onPressed: function(mouse) {
                            streamRow.dragging = true;
                            streamRow.dragValue = root.clampVolume(
                                streamRow.volume,
                                streamSlider.valueAt(mouse.x));
                            if (streamRow.hasAudio)
                                streamRow.modelData.audio.volume =
                                    streamRow.dragValue;
                        }
                        onPositionChanged: function(mouse) {
                            if (!pressed)
                                return;
                            streamRow.dragValue = root.clampVolume(
                                streamRow.dragValue,
                                streamSlider.valueAt(mouse.x));
                            if (streamRow.hasAudio)
                                streamRow.modelData.audio.volume =
                                    streamRow.dragValue;
                        }
                        onReleased: streamRow.dragging = false
                        onCanceled: streamRow.dragging = false
                        onWheel: function(wheel) {
                            if (!streamRow.hasAudio || wheel.angleDelta.y === 0)
                                return;
                            const direction = wheel.angleDelta.y > 0 ? 1 : -1;
                            const base = streamRow.shownVolume;
                            const next = root.clampVolume(
                                base, base + direction * 0.05);
                            if (next !== base)
                                streamRow.modelData.audio.volume = next;
                            wheel.accepted = true;
                        }
                    }
                }
            }
        }
    }
}
