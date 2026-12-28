import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../dock"

// Menú de desbordamiento «⋯» de la tira de apps de la Barra dock.
// Muestra todas las apps ancladas/abiertas en una cuadrícula para que
// ninguna quede inaccesible cuando el centro no da para todas.
PopupWindow {
    id: root

    property Item anchorItem: null
    property var apps: []
    // Borde de la barra donde vive la tira: decide hacia dónde crece.
    property string placement: "top"
    property bool opened: false

    signal launchRequested(var app, bool newInstance)
    signal menuRequested(var app, var anchorItem)

    readonly property bool atTop: placement === "top"
    readonly property bool atLeft: placement === "left"
    readonly property bool atRight: placement === "right"
    readonly property bool side: atLeft || atRight

    readonly property int bleed: 12
    readonly property int gap: 8
    readonly property int anchorInset: Math.max(0, bleed - gap)
    readonly property int maxHeight: Math.min(380, (screen ? screen.height : 1080) - 160)

    function show() { opened = true; }
    function close() { opened = false; }

    visible: opened
    color: "transparent"
    grabFocus: false

    anchor.item: root.anchorItem
    anchor.edges: root.atTop
        ? Edges.Top
        : root.side
            ? (root.atLeft ? (Edges.Left | Edges.Top) : (Edges.Right | Edges.Top))
            : Edges.Bottom
    anchor.gravity: root.atTop
        ? Edges.Bottom
        : root.side
            ? (root.atLeft ? (Edges.Right | Edges.Bottom) : (Edges.Left | Edges.Bottom))
            : Edges.Top
    anchor.adjustment: root.side
        ? PopupAdjustment.SlideY
        : PopupAdjustment.SlideX
    anchor.rect.x: (!root.anchorItem
        ? 0
        : root.side
            ? (root.atLeft
                ? root.anchorItem.width - root.anchorInset
                : root.anchorInset)
            : root.anchorItem.width / 2) - ShellLayout.popupAnchorOffsetX(root.screen)
    anchor.rect.y: (!root.anchorItem
        ? 0
        : root.side
            ? -root.anchorInset
            : (root.atTop
                ? root.anchorItem.height - root.anchorInset
                : root.anchorInset)) - ShellLayout.popupAnchorOffsetY(root.screen)
    anchor.rect.width: 1
    anchor.rect.height: 1

    implicitWidth: body.width + bleed * 2
    implicitHeight: body.height + bleed * 2
    mask: Region { item: body }

    Shortcut {
        sequence: "Escape"
        enabled: root.opened
        onActivated: root.close()
    }

    Item {
        anchors.fill: parent
        opacity: root.opened ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
        }

        Item {
            id: body
            x: root.bleed
            y: root.bleed
            width: grid.implicitWidth + 12
            height: Math.max(44, Math.min(grid.implicitHeight + 12, root.maxHeight))

            MultiEffect {
                source: bubble
                anchors.fill: bubble
                blurMax: 24
                shadowEnabled: true
                shadowColor: Theme.shadowColor
                shadowOpacity: 0.20
                shadowBlur: 0.32
                shadowHorizontalOffset: 0
                shadowVerticalOffset: root.atTop ? 3 : -3
            }

            Rectangle {
                id: bubble
                anchors.fill: parent
                color: "transparent"

                GlassCard {
                    anchors.fill: parent
                    radius: ShellLayout.retroRadius(16)
                    fill: Theme.surface
                }
            }

            Flickable {
                anchors.fill: parent
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: grid.implicitWidth + 12
                contentHeight: grid.implicitHeight + 12
                interactive: contentHeight > height

                Grid {
                    id: grid
                    x: 6
                    y: 6
                    columns: Math.min(5, Math.max(1, root.apps.length))
                    columnSpacing: 2
                    rowSpacing: 2

                    Repeater {
                        model: root.apps

                        delegate: DockApp {
                            required property var modelData

                            app: modelData
                            placement: root.placement
                            onActivated: function(newInstance) {
                                root.close();
                                root.launchRequested(modelData, newInstance);
                            }
                            onMenuRequested: function(anchor) {
                                root.close();
                                root.menuRequested(modelData,
                                    root.anchorItem || anchor);
                            }
                        }
                    }
                }
            }
        }
    }
}
