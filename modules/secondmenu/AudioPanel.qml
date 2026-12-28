import Quickshell
import Quickshell.Widgets
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"
import "../icons/BarIcons.js" as BarIcons

// Categoría de audio del submenú: tarjetas con sliders verticales para
// salida, micrófono y cada aplicación que suena, con su icono. Cambio de
// dispositivos desde los desplegables de las tarjetas principales.
Item {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource
    readonly property string checkIcon: IconResolver.firstOf([
        "emblem-ok", "checkmark", "dialog-ok-apply"
    ])
    readonly property string chevronIcon: IconResolver.firstOf([
        "pan-down", "go-down"
    ])

    property bool showSinks: false
    property bool showSources: false

    PwObjectTracker {
        objects: Pipewire.nodes ? Pipewire.nodes.values : []
    }

    function audioNodes(sinks) {
        const all = Pipewire.nodes ? Pipewire.nodes.values : [];
        const flag = sinks ? PwNodeType.Sink : PwNodeType.Source;
        return all.filter(function(node) {
            if (node.isStream)
                return false;
            if (String(node.name).endsWith(".monitor"))
                return false;
            if ((node.type & PwNodeType.Audio) === 0)
                return false;
            return (node.type & flag) !== 0;
        });
    }

    function sortedNodes(nodes, defaultNode) {
        const copy = nodes.slice();
        const defaultName = defaultNode ? defaultNode.name : "";
        copy.sort(function(a, b) {
            const aFirst = a.name === defaultName ? 0 : 1;
            const bFirst = b.name === defaultName ? 0 : 1;
            if (aFirst !== bFirst)
                return aFirst - bFirst;
            return String(a.description || a.name)
                .localeCompare(String(b.description || b.name));
        });
        return copy;
    }

    readonly property var appStreams: {
        const all = Pipewire.nodes ? Pipewire.nodes.values : [];
        return all.filter(function(node) {
            return node.isStream && node.audio
                && (node.type & PwNodeType.Audio) !== 0
                && (node.type & PwNodeType.Sink) !== 0;
        });
    }

    function appName(node) {
        const props = node.properties || {};
        return String(props["application.name"]
            || node.description || node.name || "Aplicación");
    }

    function appIcon(node) {
        const props = node.properties || {};
        const names = [];
        if (props["application.icon_name"])
            names.push(String(props["application.icon_name"]));
        if (props["application.process.binary"])
            names.push(String(props["application.process.binary"]));
        names.push(root.appName(node).toLowerCase().replace(/\s+/g, "-"));
        names.push("audio-volume-high", "audio-x-generic");
        return IconResolver.firstOf(names);
    }

    // Slider vertical dentro de tarjeta, estilo del submenú.
    component VolumeCard: Item {
        id: card

        property string label: ""
        property string iconSource: ""
        property real value: 0
        property bool muted: false
        property bool expandable: false
        property bool expanded: false

        signal moved(real value)
        signal iconActivated()
        signal toggled()

        width: 92
        height: 196

        GlassCard {
            anchors.fill: parent
            radius: Theme.radius + 4
            fill: Theme.chip
            bevel: 6
        }

        Column {
            anchors.fill: parent
            anchors.margins: 10
            spacing: 6

            Item {
                width: parent.width
                height: 30

                IconImage {
                    anchors.centerIn: parent
                    implicitSize: 22
                    source: card.iconSource
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: card.muted
                            ? Theme.textDim : Theme.iconTint
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: card.iconActivated()
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Math.round(card.value * 100) + " %"
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            // Pista vertical: clic o arrastre, rueda para afinar.
            Item {
                id: track
                width: 34
                height: 92
                anchors.horizontalCenter: parent.horizontalCenter

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 8
                    height: parent.height
                    radius: 4
                    color: Theme.chipHover
                    opacity: 0.55
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    width: 8
                    height: parent.height
                        * Math.max(0, Math.min(1, card.value / 1.5))
                    radius: 4
                    color: card.muted ? Theme.textDim : Theme.m3Primary
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height
                        * (1 - Math.max(0, Math.min(1, card.value / 1.5)))
                        - height / 2
                    width: 18
                    height: 18
                    radius: 9
                    color: Theme.m3Primary
                    border.width: 2
                    border.color: Theme.m3OnPrimary
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function applyAt(y) {
                        const ratio = 1 - Math.max(0,
                            Math.min(1, y / track.height));
                        card.moved(ratio * 1.5);
                    }
                    onPressed: (mouse) => applyAt(mouse.y)
                    onPositionChanged: (mouse) => {
                        if (pressed)
                            applyAt(mouse.y);
                    }
                    onWheel: (wheel) => {
                        const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                        card.moved(Math.max(0,
                            Math.min(1.5, card.value + delta)));
                    }
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: card.label
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 10
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        // Chevron para cambiar de dispositivo.
        Item {
            visible: card.expandable
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 4
            width: 22
            height: 22

            IconImage {
                anchors.centerIn: parent
                implicitSize: 12
                source: root.chevronIcon
                rotation: card.expanded ? 180 : 0
                layer.enabled: true
                layer.effect: MultiEffect {
                    colorization: 1.0
                    colorizationColor: Theme.textDim
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: card.toggled()
            }
        }
    }

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true

        ColumnLayout {
            id: column
            width: parent.width
            spacing: 12

            Text {
                text: "Audio"
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }

            Item {
                Layout.fillWidth: true
                height: mainCards.height
                z: (root.showSinks || root.showSources) ? 30 : 0

                Row {
                    id: mainCards
                    spacing: 10

                    VolumeCard {
                        label: "Volumen"
                        value: root.sink && root.sink.audio
                            ? root.sink.audio.volume : 0
                        muted: root.sink && root.sink.audio
                            ? root.sink.audio.muted : false
                        iconSource: IconResolver.firstOf(
                            BarIcons.volumeNames(muted, value, false))
                        expandable: true
                        expanded: root.showSinks
                        onToggled: {
                            root.showSinks = !root.showSinks;
                            root.showSources = false;
                        }
                        onMoved: (value) => {
                            if (root.sink && root.sink.audio)
                                root.sink.audio.volume = value;
                        }
                        onIconActivated: {
                            if (root.sink && root.sink.audio)
                                root.sink.audio.muted = !root.sink.audio.muted;
                        }
                    }

                    VolumeCard {
                        visible: !!root.source
                        label: "Micrófono"
                        value: root.source && root.source.audio
                            ? root.source.audio.volume : 0
                        muted: root.source && root.source.audio
                            ? root.source.audio.muted : false
                        iconSource: IconResolver.firstOf(
                            BarIcons.volumeNames(muted, value, true))
                        expandable: true
                        expanded: root.showSources
                        onToggled: {
                            root.showSources = !root.showSources;
                            root.showSinks = false;
                        }
                        onMoved: (value) => {
                            if (root.source && root.source.audio)
                                root.source.audio.volume = value;
                        }
                        onIconActivated: {
                            if (root.source && root.source.audio)
                                root.source.audio.muted
                                    = !root.source.audio.muted;
                        }
                    }
                }

                FloatingMenu {
                    open: root.showSinks
                    width: 320

                    AudioDeviceMenu {
                        width: parent.width
                        devices: root.sortedNodes(root.audioNodes(true),
                            Pipewire.defaultAudioSink)
                        defaultName: root.sink ? root.sink.name : ""
                        checkSource: root.checkIcon
                        onSelected: (node) => {
                            Pipewire.preferredDefaultAudioSink = node;
                            root.showSinks = false;
                        }
                    }
                }

                FloatingMenu {
                    open: root.showSources
                    x: 102
                    width: 320

                    AudioDeviceMenu {
                        width: parent.width
                        devices: root.sortedNodes(root.audioNodes(false),
                            Pipewire.defaultAudioSource)
                        defaultName: root.source ? root.source.name : ""
                        checkSource: root.checkIcon
                        onSelected: (node) => {
                            Pipewire.preferredDefaultAudioSource = node;
                            root.showSources = false;
                        }
                    }
                }
            }

            Text {
                text: "Aplicaciones"
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 12
                font.weight: Font.DemiBold
            }

            Text {
                visible: root.appStreams.length === 0
                text: "Ninguna aplicación está reproduciendo audio"
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 12
            }

            Flow {
                Layout.fillWidth: true
                spacing: 10

                Repeater {
                    model: root.appStreams

                    delegate: VolumeCard {
                        required property var modelData

                        label: root.appName(modelData)
                        iconSource: root.appIcon(modelData)
                        value: modelData.audio ? modelData.audio.volume : 0
                        muted: modelData.audio ? modelData.audio.muted : false
                        onMoved: (value) => {
                            if (modelData.audio)
                                modelData.audio.volume = value;
                        }
                        onIconActivated: {
                            if (modelData.audio)
                                modelData.audio.muted = !modelData.audio.muted;
                        }
                    }
                }
            }
        }
    }
}
