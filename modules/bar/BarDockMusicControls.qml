import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../dock"
import "../music"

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
    // Cerrado por exclusión mutua (otro menú se abrió) o Escape: se
    // queda oculto hasta que el hover termina y vuelve a empezar.
    property bool dismissed: false
    property bool hovered: false

    function close() {
        root.dismissed = true;
        FloatingMenus.deactivate(root);
    }

    onOpenedChanged: {
        if (root.opened) {
            root.dismissed = false;
            FloatingMenus.activate(root);
        } else {
            root.dismissed = false;
            FloatingMenus.deactivate(root);
        }
    }
    // Carátula y pista para el fondo difuminado y el encabezado.
    property string coverSource: ""
    property string trackTitle: ""
    property string trackArtist: ""

    readonly property bool atLeft: placement === "left"
    readonly property bool atRight: placement === "right"
    readonly property int bleed: 12
    readonly property int gap: 16
    readonly property int anchorInset: bleed - gap
    readonly property int sideAlignInset: bleed - 8

    visible: opened && !dismissed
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
    anchor.rect.y: (!root.anchorItem ? 0 : -root.sideAlignInset) - ShellLayout.popupAnchorOffsetY(root.screen)
    anchor.rect.width: 1
    anchor.rect.height: 1

    implicitWidth: body.width + bleed * 2
    implicitHeight: body.height + bleed * 2
    mask: Region { item: body }

    Shortcut {
        sequence: "Escape"
        enabled: root.visible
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
            width: Math.max(row.implicitWidth, titleColumn.implicitWidth) + 28
            height: contentColumn.implicitHeight + 16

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
                    // Igual que la tarjeta: sin shader, manda la carátula.
                    plain: true
                }

                // Fondo de carátula difuminada, como el widget y la
                // categoría Música, con velo para leer el texto.
                ClippingRectangle {
                    anchors.fill: parent
                    radius: ShellLayout.retroRadius(14)
                    color: "transparent"
                    opacity: ambientImage.hasImage ? 1 : 0

                    CrossfadeImage {
                        id: ambientImage
                        anchors.fill: parent
                        anchors.margins: -36
                        source: root.opened ? root.coverSource : ""
                        decodeSize: 160
                        duration: 520
                        opacity: 0.85
                        layer.enabled: parent.opacity > 0
                        layer.effect: MultiEffect {
                            blurEnabled: true
                            blur: 1.0
                            blurMax: 72
                            saturation: 0.45
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: "#000000"
                        opacity: 0.38
                    }
                }
            }

            HoverHandler {
                id: bodyHover
                onHoveredChanged: root.hovered = hovered
            }

            Column {
                id: contentColumn
                anchors.centerIn: parent
                spacing: 4

            Column {
                id: titleColumn
                anchors.horizontalCenter: parent.horizontalCenter
                visible: root.trackTitle !== ""
                spacing: 0

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(implicitWidth, 170)
                    text: root.trackTitle
                    color: ambientImage.hasImage ? "#ffffff" : Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(implicitWidth, 170)
                    visible: root.trackArtist !== ""
                    text: root.trackArtist
                    color: ambientImage.hasImage
                        ? Qt.rgba(1, 1, 1, 0.75) : Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }

            Row {
                id: row
                anchors.horizontalCenter: parent.horizontalCenter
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
}
