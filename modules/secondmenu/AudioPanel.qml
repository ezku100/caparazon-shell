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

        width: 84
        height: 158

        GlassCard {
            anchors.fill: parent
            radius: Theme.radius + 4
            fill: Theme.chip
            bevel: 6
        }

        // Relleno de nivel: sube desde abajo ocupando la tarjeta.
        Rectangle {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 3
            height: (parent.height - 6)
                * Math.max(0, Math.min(1, card.value / 1.5))
            radius: Theme.radius + 2
            color: card.muted ? Theme.textDim : Theme.m3Primary
            opacity: 0.85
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
                        colorizationColor: Theme.text
                    }
                }
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Math.round(card.value * 100) + " %"
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            Item {
                width: parent.width
                height: 54
            }

            Text {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: card.label
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 10
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            function applyAt(y) {
                const ratio = 1 - Math.max(0,
                    Math.min(1, y / card.height));
                card.moved(ratio * 1.5);
            }
            onPressed: (mouse) => applyAt(mouse.y)
            onPositionChanged: (mouse) => {
                if (pressed)
                    applyAt(mouse.y);
            }
            onClicked: (mouse) => {
                // Toque en el icono: silencio. En el resto ya aplicó
                // el nivel al presionar.
                if (mouse.y < 44 && Math.abs(mouse.x - card.width / 2) < 22)
                    card.iconActivated();
            }
            onWheel: (wheel) => {
                const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                card.moved(Math.max(0,
                    Math.min(1.5, card.value + delta)));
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

    // Las dos tarjetas se reparten toda la altura del panel y todo cabe
    // fijo: en el submenú nada se desplaza, sin scroll ni sliders.
    ColumnLayout {
        id: column
        anchors.fill: parent
        spacing: 12

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                Layout.verticalStretchFactor: 3
                implicitHeight: mainColumn.implicitHeight + 24

                GlassCard {
                    anchors.fill: parent
                    radius: Theme.radius + 4
                    fill: Theme.chip
                    bevel: 6
                }

            ColumnLayout {
                id: mainColumn
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

                Text {
                    text: "Audio"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }

            RowLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 14

                Row {
                    id: mainCards
                    Layout.fillHeight: true
                    spacing: 10

                    VolumeCard {
                        height: mainCards.height
                        label: "Volumen"
                        value: root.sink && root.sink.audio
                            ? root.sink.audio.volume : 0
                        muted: root.sink && root.sink.audio
                            ? root.sink.audio.muted : false
                        iconSource: IconResolver.firstOf(
                            BarIcons.volumeNames(muted, value, false))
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
                        height: mainCards.height
                        visible: !!root.source
                        label: "Micrófono"
                        value: root.source && root.source.audio
                            ? root.source.audio.volume : 0
                        muted: root.source && root.source.audio
                            ? root.source.audio.muted : false
                        iconSource: IconResolver.firstOf(
                            BarIcons.volumeNames(muted, value, true))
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

                // Dispositivos fijos al lado de los sliders.
                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 10

                    ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.alignment: Qt.AlignTop
                    spacing: 6

                    Text {
                        text: "Salida"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: sinkList.implicitHeight + 16
                        Layout.minimumHeight: sinkList.implicitHeight + 16

                        GlassCard {
                            anchors.fill: parent
                            radius: Theme.radius + 4
                            fill: Theme.chip
                            bevel: 6
                        }

                        AudioDeviceMenu {
                            id: sinkList
                            x: 8
                            y: 8
                            width: parent.width - 16
                            devices: root.sortedNodes(
                                root.audioNodes(true),
                                Pipewire.defaultAudioSink)
                            defaultName: root.sink ? root.sink.name : ""
                            checkSource: root.checkIcon
                            onSelected: (node) =>
                                Pipewire.preferredDefaultAudioSink = node
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.fillHeight: false
                    Layout.alignment: Qt.AlignTop
                    spacing: 6

                    Text {
                        text: "Entrada"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 12
                        font.weight: Font.DemiBold
                    }

                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: sourceList.implicitHeight + 16
                        Layout.minimumHeight: sourceList.implicitHeight + 16

                        GlassCard {
                            anchors.fill: parent
                            radius: Theme.radius + 4
                            fill: Theme.chip
                            bevel: 6
                        }

                        AudioDeviceMenu {
                            id: sourceList
                            x: 8
                            y: 8
                            width: parent.width - 16
                            devices: root.sortedNodes(
                                root.audioNodes(false),
                                Pipewire.defaultAudioSource)
                            defaultName: root.source ? root.source.name : ""
                            checkSource: root.checkIcon
                            onSelected: (node) =>
                                Pipewire.preferredDefaultAudioSource = node
                        }
                    }
                    }
                }
            }

            }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumHeight: 0
                Layout.verticalStretchFactor: 2
                implicitHeight: appsColumn.implicitHeight + 24

                GlassCard {
                    anchors.fill: parent
                    radius: Theme.radius + 4
                    fill: Theme.chip
                    bevel: 6
                }

            ColumnLayout {
                id: appsColumn
                anchors.fill: parent
                anchors.margins: 12
                spacing: 10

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
                id: appsFlow
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.alignment: Qt.AlignTop
                spacing: 10

                Repeater {
                    model: root.appStreams

                    delegate: VolumeCard {
                        required property var modelData

                        // Altura según las filas que salgan: con muchas
                        // aplicaciones se achican y todo sigue cabiendo.
                        height: {
                            const perRow = Math.max(1,
                                Math.floor((appsFlow.width + 10) / 94));
                            const rows = Math.max(1, Math.ceil(
                                root.appStreams.length / perRow));
                            return Math.max(72, Math.min(158,
                                (appsFlow.height - (rows - 1) * 10) / rows));
                        }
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
}
