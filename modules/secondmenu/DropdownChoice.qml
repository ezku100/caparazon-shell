import QtQuick
import "../../theme"
import "../../components"

/* Desplegable compacto sin controles de Qt; lista flotante estilo FloatingMenu. */
Item {
    id: root

    property var options: []
    property string value: ""
    property string placeholder: "Sin opciones"
    property bool open: false
    property bool available: true
    property bool compact: false
    // Abre hacia arriba en la fila inferior del tablero.
    property bool opensUpward: false
    property int visibleRows: 6
    property int startIndex: 0

    readonly property int rowHeight: root.compact ? 24 : 28
    readonly property int optionCount: root.options ? root.options.length : 0
    readonly property int maxStart: Math.max(0, root.optionCount - root.visibleRows)
    readonly property int shownRows: Math.min(root.optionCount, root.visibleRows)
    readonly property string currentSwatch: root.swatchFor(root.value)

    signal picked(string key)

    implicitHeight: root.compact ? 26 : 30
    height: implicitHeight
    opacity: root.available ? 1 : 0.55
    z: root.open ? 50 : 0

    Component.onCompleted: {
        if (root.open)
            root.centerOnCurrent();
        optionsColumn.forceLayout();
    }

    onOpenChanged: {
        if (root.open) {
            root.centerOnCurrent();
            optionsColumn.forceLayout();
        }
    }

    onOptionsChanged: {
        root.startIndex = Math.max(0, Math.min(root.maxStart, root.startIndex));
        if (root.open)
            root.centerOnCurrent();
        optionsColumn.forceLayout();
    }

    function labelFor(key) {
        const options = root.options || [];
        for (let i = 0; i < options.length; i++) {
            if (options[i] && String(options[i].key) === String(key))
                return String(options[i].label || "");
        }
        return root.placeholder;
    }

    function swatchFor(key) {
        const options = root.options || [];
        for (let i = 0; i < options.length; i++) {
            if (options[i] && String(options[i].key) === String(key))
                return String(options[i].swatch || "");
        }
        return "";
    }

    function indexOfValue() {
        const options = root.options || [];
        for (let i = 0; i < options.length; i++) {
            if (options[i] && String(options[i].key) === String(root.value))
                return i;
        }
        return -1;
    }

    function centerOnCurrent() {
        const current = root.indexOfValue();
        if (current < 0) {
            root.startIndex = Math.max(0, Math.min(root.maxStart, root.startIndex));
            return;
        }
        root.startIndex = Math.max(
            0, Math.min(root.maxStart, current - 1)
        );
    }

    function scrollRows(delta) {
        const next = Math.max(0, Math.min(root.maxStart, root.startIndex + delta));
        root.startIndex = next;
    }

    function toggleOpen() {
        if (!root.available)
            return;
        root.open = !root.open;
        if (root.open) {
            root.centerOnCurrent();
            optionsColumn.forceLayout();
        }
    }

    function scrollByWheel(angleDeltaY) {
        if (angleDeltaY === 0)
            return;
        root.scrollRows(angleDeltaY < 0 ? 1 : -1);
    }

    Rectangle {
        id: button

        anchors.fill: parent
        radius: ShellLayout.retroRadius(root.compact ? 8 : 10)
        color: "transparent"

        GlassCard {
            anchors.fill: parent
            radius: button.radius
            fill: Theme.chipHover
            hovered: root.open
            bevel: 4
        }

        Rectangle {
            anchors.fill: parent
            radius: button.radius
            color: "transparent"
            border.width: root.open ? 1 : 0
            border.color: root.open ? Theme.m3Primary : "transparent"
        }

        Rectangle {
            id: currentSwatch

            visible: root.currentSwatch.length > 0
            anchors {
                left: parent.left
                verticalCenter: parent.verticalCenter
                leftMargin: root.compact ? 8 : 10
            }
            width: 14
            height: 14
            radius: ShellLayout.retroRadius(4)
            color: root.currentSwatch.length > 0
                ? root.currentSwatch
                : "transparent"
        }

        Text {
            anchors {
                left: currentSwatch.visible ? currentSwatch.right : parent.left
                right: arrow.left
                verticalCenter: parent.verticalCenter
                leftMargin: currentSwatch.visible
                    ? 6
                    : (root.compact ? 8 : 10)
                rightMargin: 6
            }
            text: root.labelFor(root.value)
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 11
            font.weight: Font.DemiBold
            elide: Text.ElideRight
        }

        Text {
            id: arrow

            anchors {
                right: parent.right
                verticalCenter: parent.verticalCenter
                rightMargin: root.compact ? 8 : 10
            }
            text: root.open ? "▴" : "▾"
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: root.compact ? 9 : 10
        }

        MouseArea {
            anchors.fill: parent
            enabled: root.available
            cursorShape: Qt.PointingHandCursor
            onClicked: root.toggleOpen()
        }
    }

    Rectangle {
        id: list

        visible: opacity > 0
        opacity: root.open ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }
        scale: root.open ? 1.0 : 0.96
        transformOrigin: root.opensUpward ? Item.Bottom : Item.Top
        Behavior on scale {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
        }
        transform: Translate {
            y: root.open ? 0 : (root.opensUpward ? 5 : -5)
            Behavior on y {
                NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
            }
        }

        anchors {
            top: root.opensUpward ? undefined : button.bottom
            bottom: root.opensUpward ? button.top : undefined
            left: parent.left
            right: parent.right
            topMargin: root.opensUpward ? 0 : 6
            bottomMargin: root.opensUpward ? 6 : 0
        }
        height: root.shownRows * root.rowHeight + 16
        radius: Theme.radius + 4
        color: "transparent"
        clip: true
        z: 80

        GlassCard {
            anchors.fill: parent
            radius: list.radius
            fill: Theme.chip
            bevel: 6
        }

        Rectangle {
            anchors.fill: parent
            radius: list.radius
            color: "transparent"
            border.width: 1
            border.color: Theme.m3Outline
        }

        MouseArea {
            anchors.fill: parent
            onWheel: (wheel) => root.scrollByWheel(wheel.angleDelta.y)
        }

        Column {
            id: optionsColumn

            anchors {
                left: parent.left
                right: parent.right
                leftMargin: 8
                rightMargin: 8
            }
            y: 8 - root.startIndex * root.rowHeight
            spacing: 0

            Repeater {
                model: root.options

                delegate: Rectangle {
                    id: optionRow

                    required property var modelData

                    readonly property bool current:
                        String(modelData.key) === String(root.value)
                    readonly property string swatchColor:
                        String(modelData.swatch || "")

                    width: parent.width
                    height: root.rowHeight
                    radius: ShellLayout.retroRadius(root.compact ? 7 : 9)
                    color: optionRow.current
                        ? Theme.m3Primary
                        : (optionMouse.containsMouse ? Theme.chipHover : "transparent")

                    Rectangle {
                        id: optionSwatch

                        visible: optionRow.swatchColor.length > 0
                        anchors {
                            left: parent.left
                            verticalCenter: parent.verticalCenter
                            leftMargin: 8
                        }
                        width: 12
                        height: 12
                        radius: ShellLayout.retroRadius(3)
                        color: optionRow.swatchColor.length > 0
                            ? optionRow.swatchColor
                            : "transparent"
                    }

                    Text {
                        anchors {
                            left: optionSwatch.visible
                                ? optionSwatch.right
                                : parent.left
                            right: parent.right
                            verticalCenter: parent.verticalCenter
                            leftMargin: optionSwatch.visible ? 6 : 8
                            rightMargin: root.maxStart > 0 ? 22 : 8
                        }
                        text: optionRow.modelData.label
                        color: optionRow.current ? Theme.m3OnPrimary : Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: root.compact ? 10 : 11
                        font.weight: optionRow.current ? Font.DemiBold : Font.Normal
                        elide: Text.ElideRight
                    }

                    MouseArea {
                        id: optionMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.open = false;
                            root.picked(String(optionRow.modelData.key));
                        }
                        onWheel: (wheel) => root.scrollByWheel(wheel.angleDelta.y)
                    }
                }
            }
        }

        Item {
            id: topHint

            visible: root.startIndex > 0
            anchors {
                right: parent.right
                top: parent.top
                rightMargin: 6
                topMargin: 4
            }
            width: 18
            height: 14
            z: 2

            GlassCard {
                anchors.fill: parent
                radius: ShellLayout.retroRadius(6)
                fill: Theme.chipHover
                bevel: 3
            }

            Text {
                anchors.centerIn: parent
                text: "▴"
                color: Theme.m3Primary
                font.family: Theme.fontUI
                font.pixelSize: 9
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.scrollRows(-1)
                onWheel: (wheel) => root.scrollByWheel(wheel.angleDelta.y)
            }
        }

        Item {
            id: bottomHint

            visible: root.startIndex < root.maxStart
            anchors {
                right: parent.right
                bottom: parent.bottom
                rightMargin: 6
                bottomMargin: 4
            }
            width: 18
            height: 14
            z: 2

            GlassCard {
                anchors.fill: parent
                radius: ShellLayout.retroRadius(6)
                fill: Theme.chipHover
                bevel: 3
            }

            Text {
                anchors.centerIn: parent
                text: "▾"
                color: Theme.m3Primary
                font.family: Theme.fontUI
                font.pixelSize: 9
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: root.scrollRows(1)
                onWheel: (wheel) => root.scrollByWheel(wheel.angleDelta.y)
            }
        }
    }
}
