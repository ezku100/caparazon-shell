import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../dock"

// Controles de música que se despliegan hacia el interior de la pantalla
// desde la carátula compacta de la Barra dock vertical. Mismo gesto visual
// que el menú contextual de apps: burbuja de cristal anclada al icono.
PopupWindow {
    id: root

    property Item anchorItem: null
    // "left": la barra está pegada al borde izquierdo y la burbuja crece a la
    // derecha; "right": al revés.
    property string placement: "left"
    property var player: null
    property bool opened: false
    property bool hovered: false

    readonly property bool atLeft: placement === "left"
    readonly property bool atRight: placement === "right"
    readonly property int bleed: 12
    readonly property int gap: 8
    readonly property int anchorInset: Math.max(0, bleed - gap)

    visible: opened
    color: "transparent"
    grabFocus: false

    anchor.item: root.anchorItem
    anchor.edges: root.atLeft
        ? (Edges.Left | Edges.Top)
        : (Edges.Right | Edges.Top)
    anchor.gravity: root.atLeft
        ? (Edges.Right | Edges.Bottom)
        : (Edges.Left | Edges.Bottom)
    anchor.adjustment: PopupAdjustment.SlideY
    anchor.rect.x: (!root.anchorItem
        ? 0
        : (root.atLeft
            ? root.anchorItem.width - root.anchorInset
            : root.anchorInset)) - ShellLayout.popupAnchorOffsetX(root.screen)
    anchor.rect.y: (!root.anchorItem ? 0 : -root.anchorInset) - ShellLayout.popupAnchorOffsetY(root.screen)
    anchor.rect.width: 1
    anchor.rect.height: 1

    implicitWidth: body.width + bleed * 2
    implicitHeight: body.height + bleed * 2
    mask: Region { item: body }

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
            width: row.implicitWidth + 14
            height: 38

            MultiEffect {
                source: bubble
                anchors.fill: bubble
                blurMax: 24
                shadowEnabled: true
                shadowColor: Theme.shadowColor
                shadowOpacity: 0.20
                shadowBlur: 0.32
                shadowHorizontalOffset: root.atLeft ? 3 : -3
                shadowVerticalOffset: 0
            }

            Rectangle {
                id: bubble
                anchors.fill: parent
                color: "transparent"

                GlassCard {
                    anchors.fill: parent
                    radius: ShellLayout.retroRadius(14)
                    fill: Theme.surface
                }
            }

            HoverHandler {
                id: bodyHover
                onHoveredChanged: root.hovered = hovered
            }

            Row {
                id: row
                anchors.centerIn: parent
                spacing: 2

                MusicButton {
                    icon: "media-skip-backward-symbolic"
                    available: root.player !== null && root.player.canGoPrevious
                    onActivated: if (root.player) root.player.previous()
                }

                MusicButton {
                    icon: root.player && root.player.isPlaying
                        ? "media-playback-pause-symbolic"
                        : "media-playback-start-symbolic"
                    available: root.player !== null && root.player.canTogglePlaying
                    onActivated: if (root.player) root.player.togglePlaying()
                }

                MusicButton {
                    icon: "media-skip-forward-symbolic"
                    available: root.player !== null && root.player.canGoNext
                    onActivated: if (root.player) root.player.next()
                }
            }
        }
    }
}
