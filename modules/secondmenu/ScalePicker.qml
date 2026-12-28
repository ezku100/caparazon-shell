import QtQuick
import "../../theme"

/*
  Escala global con los mismos valores discretos de la versión anterior.

  La propuesta usaba un deslizador continuo, pero la shell sólo admite pasos
  conocidos: el control se mantiene continuo visualmente y siempre cae en
  uno de esos valores antes de guardarlo.
*/

Rectangle {
    id: root

    required property var options
    required property string value

    signal picked(string key)

    property int pendingIndex: -1

    readonly property int currentIndex: root.indexForKey(root.value)
    readonly property int displayIndex: root.pendingIndex >= 0
        ? root.pendingIndex
        : root.currentIndex

    implicitHeight: 52
    height: implicitHeight
    color: "transparent"

    function indexForKey(key) {
        for (let i = 0; i < root.options.length; ++i) {
            if (root.options[i].key === key)
                return i;
        }
        return 0;
    }

    function xForIndex(index) {
        if (root.options.length <= 1)
            return 10;
        const usable = Math.max(1, root.width - 20);
        return 10 + usable * index / (root.options.length - 1);
    }

    function indexForX(mouseX) {
        if (root.options.length <= 1)
            return 0;
        const usable = Math.max(1, root.width - 20);
        const ratio = Math.max(0, Math.min(1, (mouseX - 10) / usable));
        return Math.round(ratio * (root.options.length - 1));
    }

    Item {
        id: slider

        anchors {
            left: parent.left
            right: parent.right
            top: parent.top
        }
        height: 30

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 6
            radius: ShellLayout.retroRadius(3)
            color: Theme.chipHover
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.max(0, root.xForIndex(root.displayIndex) - 10)
            height: 6
            radius: ShellLayout.retroRadius(3)
            color: Theme.m3Primary
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: root.xForIndex(root.displayIndex) - width / 2
            width: 18
            height: 18
            radius: ShellLayout.retroRadius(9)
            color: Theme.m3OnPrimary
            border.width: 3
            border.color: Theme.m3Primary

            Behavior on x {
                NumberAnimation {
                    duration: Theme.durFast
                    easing.type: Easing.OutCubic
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor

            function updateFromMouse(mouseX) {
                root.pendingIndex = root.indexForX(mouseX);
            }

            onPressed: (mouse) => updateFromMouse(mouse.x)
            onPositionChanged: (mouse) => {
                if (pressed)
                    updateFromMouse(mouse.x);
            }
            onReleased: {
                if (root.pendingIndex >= 0)
                    root.picked(root.options[root.pendingIndex].key);
                root.pendingIndex = -1;
            }
            onCanceled: root.pendingIndex = -1
        }
    }

    Row {
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
        }
        spacing: 2

        Repeater {
            model: root.options

            delegate: Text {
                required property var modelData

                text: modelData.label
                color: modelData.key === root.value
                    ? Theme.m3Primary
                    : Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 9
                font.weight: modelData.key === root.value
                    ? Font.DemiBold
                    : Font.Normal
            }
        }
    }
}
