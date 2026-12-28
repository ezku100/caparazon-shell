import Quickshell
import Quickshell.Services.Pipewire
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"
import "../icons"
import "../icons/BarIcons.js" as BarIcons

// Categoría de audio del submenú: volumen general, micrófono, cambio de
// dispositivos de salida/entrada y volumen por aplicación, sin salir de
// la shell ni abrir un mezclador externo.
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

    // Streams de reproducción por aplicación (salida), sin monitores.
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

    Flickable {
        anchors.fill: parent
        contentWidth: width
        contentHeight: column.implicitHeight
        clip: true

        ColumnLayout {
            id: column
            width: parent.width
            spacing: 10

            Text {
                text: "Audio"
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 18
                font.weight: Font.DemiBold
            }

            // Volumen general y dispositivo de salida.
            Item {
                Layout.fillWidth: true
                height: volumeSlider.implicitHeight
                z: root.showSinks ? 30 : 0

                QuickSlider {
                    id: volumeSlider
                    width: parent.width
                    label: "Volumen"
                    value: root.sink && root.sink.audio
                        ? root.sink.audio.volume : 0
                    maximum: 1.5
                    normalMaximum: 1
                    iconSource: IconResolver.firstOf(BarIcons.volumeNames(
                        root.sink && root.sink.audio
                            ? root.sink.audio.muted : false,
                        root.sink && root.sink.audio
                            ? root.sink.audio.volume : 0, false))
                    expandable: true
                    expanded: root.showSinks
                    chevronSource: root.chevronIcon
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

                FloatingMenu {
                    open: root.showSinks
                    width: parent.width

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
            }

            // Micrófono y dispositivo de entrada.
            Item {
                Layout.fillWidth: true
                visible: !!root.source
                height: visible ? micSlider.implicitHeight : 0
                z: root.showSources ? 30 : 0

                QuickSlider {
                    id: micSlider
                    width: parent.width
                    label: "Micrófono"
                    value: root.source && root.source.audio
                        ? root.source.audio.volume : 0
                    maximum: 1
                    normalMaximum: 1
                    iconSource: IconResolver.firstOf(BarIcons.volumeNames(
                        root.source && root.source.audio
                            ? root.source.audio.muted : false,
                        root.source && root.source.audio
                            ? root.source.audio.volume : 0, true))
                    expandable: true
                    expanded: root.showSources
                    chevronSource: root.chevronIcon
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
                            root.source.audio.muted = !root.source.audio.muted;
                    }
                }

                FloatingMenu {
                    open: root.showSources
                    width: parent.width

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
                Layout.topMargin: 4
            }

            Text {
                visible: root.appStreams.length === 0
                text: "Ninguna aplicación está reproduciendo audio"
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 12
            }

            Repeater {
                model: root.appStreams

                delegate: QuickSlider {
                    required property var modelData

                    Layout.fillWidth: true
                    label: root.appName(modelData)
                    value: modelData.audio ? modelData.audio.volume : 0
                    maximum: 1.5
                    normalMaximum: 1
                    iconSource: IconResolver.firstOf([
                        "audio-volume-high", "audio-x-generic"
                    ])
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
