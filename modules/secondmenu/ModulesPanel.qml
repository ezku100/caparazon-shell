import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

// Categoría «Módulos»: activar/desactivar y reordenar los módulos de
// barra, dock y barra dock. El orden se cambia con los botones ▲▼ de
// cada fila (un salto por clic, un único guardado por pulsación) y se
// persiste en modules.json. Tres columnas con filas compactas que
// reparten el alto disponible.
Item {
    id: root

    readonly property var surfaces: [
        { key: "bar", title: "Barra" },
        { key: "dock", title: "Dock" },
        { key: "bardock", title: "Barra dock" }
    ]

    RowLayout {
        anchors.fill: parent
        spacing: 10

        Repeater {
            model: root.surfaces

            delegate: ConfigCard {
                required property var modelData
                readonly property string surfaceKey: modelData.key
                Layout.fillWidth: true
                Layout.fillHeight: true
                title: modelData.title
                subtitle: "Interruptor y orden"
                contentSpacing: 4

                Repeater {
                    // revision: reevaluar al cambiar orden o interruptores.
                    model: {
                        const rev = Modules.revision;
                        return Modules.order(modelData.key);
                    }

                    delegate: Rectangle {
                        required property string modelData
                        readonly property string surface: surfaceKey
                        readonly property string moduleId: modelData
                        readonly property bool on: {
                            const rev = Modules.revision;
                            return Modules.enabled(surface, modelData);
                        }

                        Layout.fillWidth: true
                        Layout.preferredHeight: 30
                        radius: ShellLayout.retroRadius(8)
                        color: "transparent"
                        opacity: on ? 1 : 0.55

                        GlassCard {
                            anchors.fill: parent
                            radius: parent.radius
                            fill: Theme.chipHover
                            bevel: 4
                        }

                        Text {
                            anchors {
                                left: parent.left; leftMargin: 9
                                right: controls.left; rightMargin: 4
                                verticalCenter: parent.verticalCenter
                            }
                            text: Modules.label(surface, modelData)
                            elide: Text.ElideRight
                            color: Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 12
                            font.weight: Font.DemiBold
                        }

                        Row {
                            id: controls

                            anchors {
                                right: parent.right; rightMargin: 6
                                verticalCenter: parent.verticalCenter
                            }
                            spacing: 2

                            // ▲▼: un salto por clic; moveTo acota el
                            // rango (en el borde, no hace nada) y guarda
                            // una sola vez.
                            Repeater {
                                model: [
                                    { glyph: "▲", delta: -1 },
                                    { glyph: "▼", delta: 1 }
                                ]

                                delegate: Rectangle {
                                    required property var modelData

                                    width: 20; height: 20
                                    radius: ShellLayout.retroRadius(6)
                                    color: arrowHover.hovered
                                        ? Theme.chip : "transparent"

                                    Text {
                                        anchors.centerIn: parent
                                        text: modelData.glyph
                                        color: Theme.textDim
                                        font.pixelSize: 9
                                    }

                                    HoverHandler { id: arrowHover }

                                    MouseArea {
                                        anchors.fill: parent
                                        onClicked: {
                                            const list =
                                                Modules.order(surface);
                                            const at = list.indexOf(moduleId);
                                            Modules.moveTo(surface, moduleId,
                                                at + modelData.delta);
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                width: 34; height: 19
                                radius: height / 2
                                color: on ? Theme.m3Primary : Theme.chip

                                Behavior on color {
                                    ColorAnimation { duration: Theme.durFast }
                                }

                                Rectangle {
                                    width: 15; height: 15
                                    radius: width / 2
                                    y: 2
                                    x: on ? parent.width - width - 2 : 2
                                    color: Theme.surface

                                    Behavior on x {
                                        NumberAnimation {
                                            duration: Theme.durFast
                                            easing.type: Easing.OutCubic
                                        }
                                    }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: Modules.setEnabled(
                                        surface, modelData, !on)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
