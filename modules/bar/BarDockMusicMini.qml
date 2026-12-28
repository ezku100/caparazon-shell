import Quickshell
import Quickshell.Widgets
import QtQuick
import "../../theme"
import "../../components"
import "../dock"

// Música en modo mini para la Barra dock horizontal: carátula circular y
// botón de reproducir/pausar. La lógica de reproductores vive en el
// MusicWidget completo que comparte la fila (sourceWidget), de modo que la
// rueda, la elección de reproductor y la carátula no se duplican.
Item {
    id: root

    property var sourceWidget: null
    property bool orientationActive: true

    signal activated()

    readonly property bool hasTrack: sourceWidget ? sourceWidget.hasPlayer : false
    readonly property var player: sourceWidget ? sourceWidget.player : null
    readonly property string coverSource: sourceWidget ? sourceWidget.coverSource : ""

    implicitWidth: 64
    implicitHeight: 36
    visible: hasTrack

    GlassCard {
        anchors.fill: parent
        radius: ShellLayout.retroRadius(11)
        fill: Theme.chip
    }

    Item {
        id: cover
        anchors.left: parent.left
        anchors.leftMargin: 3
        anchors.verticalCenter: parent.verticalCenter
        width: 30
        height: 30

        ClippingRectangle {
            anchors.centerIn: parent
            width: 30
            height: 30
            // La carátula siempre es un círculo, también en Retro.
            radius: width / 2
            color: Theme.chipHover

            Image {
                id: coverImage
                anchors.fill: parent
                source: root.hasTrack && root.orientationActive
                    ? root.coverSource : ""
                sourceSize.width: 30
                sourceSize.height: 30
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                mipmap: true
                visible: status === Image.Ready
            }

            Text {
                anchors.centerIn: parent
                visible: !coverImage.visible
                text: "♪"
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 16
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: root.activated()
        }
    }

    MusicButton {
        anchors.right: parent.right
        anchors.rightMargin: 3
        anchors.verticalCenter: parent.verticalCenter
        icon: root.player && root.player.isPlaying
            ? "media-playback-pause-symbolic"
            : "media-playback-start-symbolic"
        available: root.player !== null && root.player.canTogglePlaying
        onActivated: if (root.player) root.player.togglePlaying()
    }

    property real wheelAccum: 0

    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(event) {
            if (!root.sourceWidget)
                return;
            if (root.sourceWidget.candidates.length < 2)
                return;
            if (root.wheelAccum * event.angleDelta.y < 0)
                root.wheelAccum = 0;
            root.wheelAccum += event.angleDelta.y;
            if (Math.abs(root.wheelAccum) >= 120) {
                root.sourceWidget.cyclePlayer(root.wheelAccum > 0 ? -1 : 1);
                root.wheelAccum = 0;
            }
        }
    }
}
