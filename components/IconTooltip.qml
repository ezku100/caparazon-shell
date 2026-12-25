import Quickshell
import QtQuick
import QtQuick.Effects
import "../theme"

// Globo de nombre para iconos de la barra y del dock. Aparece tras dejar el
// puntero quieto el tiempo configurado (1 s por defecto) y se orienta hacia
// el interior de la pantalla según el borde donde viva el contenedor.
Item {
    id: root

    property Item targetItem: null
    property string text: ""
    property bool hovered: false
    property bool suppressed: false
    property int delay: 1000
    // Borde de la pantalla donde se ancla la barra o el dock:
    // "bottom", "top", "left" o "right".
    property string placement: "bottom"
    // Distancia extra desde el icono hacia el interior de la pantalla.
    property int edgeOffset: 8

    property bool tipVisible: false

    readonly property bool atTop: placement === "top"
    readonly property bool atLeft: placement === "left"
    readonly property bool atRight: placement === "right"
    readonly property bool vertical: atLeft || atRight

    visible: false
    width: 0
    height: 0

    onHoveredChanged: {
        if (root.hovered && !root.suppressed && root.text !== "") {
            delayTimer.restart();
        } else {
            delayTimer.stop();
            root.tipVisible = false;
        }
    }

    onSuppressedChanged: {
        if (root.suppressed) {
            delayTimer.stop();
            root.tipVisible = false;
        }
    }

    onTextChanged: {
        if (root.text === "") {
            delayTimer.stop();
            root.tipVisible = false;
        }
    }

    Timer {
        id: delayTimer
        interval: root.delay
        repeat: false
        onTriggered: {
            if (root.hovered && !root.suppressed && root.text !== "")
                root.tipVisible = true;
        }
    }

    Loader {
        active: root.tipVisible && root.text !== "" && root.targetItem !== null
        sourceComponent: PopupWindow {
            id: tip
            visible: true
            color: "transparent"
            grabFocus: false

            readonly property int bleed: 14
            readonly property int bodyWidth: Math.max(56, tipLabel.implicitWidth + 24)
            readonly property int bodyHeight: 34

            anchor.item: root.targetItem
            anchor.edges: root.vertical
                ? (root.atLeft ? Edges.Right : Edges.Left)
                : (root.atTop ? Edges.Top : Edges.Bottom)
            anchor.gravity: root.vertical
                ? (root.atLeft ? Edges.Right : Edges.Left)
                : (root.atTop ? Edges.Bottom : Edges.Top)
            anchor.adjustment: root.vertical
                ? PopupAdjustment.SlideY
                : PopupAdjustment.SlideX
            anchor.rect.x: root.vertical
                ? (root.atLeft
                    ? root.targetItem.width + root.edgeOffset
                    : -root.edgeOffset)
                : Math.round(root.targetItem.width / 2)
            anchor.rect.y: root.vertical
                ? Math.round(root.targetItem.height / 2)
                : (root.atTop
                    ? root.targetItem.height + root.edgeOffset
                    : -root.edgeOffset)
            anchor.rect.width: 1
            anchor.rect.height: 1

            implicitWidth: bodyWidth + bleed * 2
            implicitHeight: bodyHeight + bleed * 2

            mask: Region { item: bubble }

            Item {
                id: body
                x: tip.bleed
                y: tip.bleed
                width: tip.bodyWidth
                height: tip.bodyHeight

                MultiEffect {
                    source: bubble
                    anchors.fill: bubble
                    blurMax: 24
                    shadowEnabled: true
                    shadowColor: Theme.shadowColor
                    shadowOpacity: 0.20
                    shadowBlur: 0.32
                    shadowHorizontalOffset: root.vertical
                        ? (root.atLeft ? 3 : -3)
                        : 0
                    shadowVerticalOffset: root.vertical
                        ? 0
                        : (root.atTop ? 3 : -3)
                }

                Rectangle {
                    id: bubble
                    anchors.fill: parent
                    radius: 16
                    color: Theme.surface
                }

                Text {
                    id: tipLabel
                    anchors.centerIn: parent
                    text: root.text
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
