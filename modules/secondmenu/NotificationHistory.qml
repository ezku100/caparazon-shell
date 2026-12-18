import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../icons"

// Historial de notificaciones del menú secundario, de la más nueva a la más
// vieja. El modelo lo mantiene la shell (ListModel notificationHistory).
Item {
    id: root

    property var model: null
    // Estado global de la shell para el botón "No molestar".
    property var quickState: null

    // El panel de la categoría Calendario pone su propio título (el
    // conmutador Notificaciones/Eventos), así que aquí puede ocultarse.
    property bool showTitle: true

    signal notificationActivated(string entry)

    readonly property int count: model ? model.count : 0
    readonly property int maxCollapsed: 2
    readonly property bool hasMore: root.count > root.maxCollapsed
    readonly property int hiddenCount: Math.max(0, root.count - root.maxCollapsed)
    readonly property bool doNotDisturb: root.quickState
        ? root.quickState.doNotDisturb : false

    property bool expanded: false

    function relativeStamp(stamp) {
        const diff = Math.max(0, Date.now() - Number(stamp || 0));
        const mins = Math.floor(diff / 60000);
        if (mins < 1)
            return "ahora";
        if (mins < 60)
            return mins + " min";
        const hours = Math.floor(mins / 60);
        if (hours < 24)
            return hours + " h";
        return Math.floor(hours / 24) + " d";
    }

    function toggleDoNotDisturb() {
        if (!root.quickState)
            return;
        root.quickState.doNotDisturb = !root.quickState.doNotDisturb;
    }

    Rectangle {
        anchors.fill: parent
        radius: 16
        color: Theme.chip
    }

    Item {
        id: content
        anchors.fill: parent
        anchors.margins: 14

        Item {
            id: titleRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            height: 22

            Text {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                visible: root.showTitle
                text: "Notificaciones"
                color: Theme.text
                font.family: Theme.fontUI
                font.pixelSize: 13
                font.weight: Font.DemiBold
            }

            Rectangle {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: root.count > 0
                width: 22
                height: 22
                radius: 11
                color: Theme.chipHover

                Text {
                    anchors.centerIn: parent
                    text: root.count
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }
            }
        }

        Item {
            id: actionRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 34

            Row {
                anchors.fill: parent
                spacing: 8

                Rectangle {
                    id: dndButton
                    width: (parent.width - parent.spacing) / 2
                    height: parent.height
                    radius: 12
                    color: root.doNotDisturb
                        ? Theme.m3Primary
                        : (dndHover.hovered
                            ? Theme.chipHover
                            : Qt.alpha(Theme.chipHover, 0.72))

                    Behavior on color {
                        ColorAnimation {
                            duration: Theme.durFast
                            easing.type: Easing.OutCubic
                        }
                    }

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        IconImage {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 14
                            source: IconResolver.firstOf([
                                "notification-disabled", "do-not-disturb"
                            ])
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1.0
                                colorizationColor: root.doNotDisturb
                                    ? Theme.m3OnPrimary : Theme.text
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "No molestar"
                            color: root.doNotDisturb ? Theme.m3OnPrimary : Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                    }

                    HoverHandler {
                        id: dndHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        onClicked: root.toggleDoNotDisturb()
                    }
                }

                Rectangle {
                    id: clearButton
                    width: (parent.width - parent.spacing) / 2
                    height: parent.height
                    radius: 12
                    color: clearHover.hovered
                        ? Theme.chipHover
                        : Qt.alpha(Theme.chipHover, 0.72)

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        IconImage {
                            anchors.verticalCenter: parent.verticalCenter
                            implicitSize: 14
                            source: IconResolver.firstOf([
                                "edit-clear", "user-trash", "edit-delete"
                            ])
                            layer.enabled: true
                            layer.effect: MultiEffect {
                                colorization: 1.0
                                colorizationColor: Theme.text
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "Limpiar"
                            color: Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }
                    }

                    HoverHandler {
                        id: clearHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        onClicked: {
                            if (root.model)
                                root.model.clear();
                            root.expanded = false;
                        }
                    }
                }
            }
        }

        Rectangle {
            id: expandRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: actionRow.top
            anchors.bottomMargin: 8
            visible: root.hasMore
            height: root.hasMore ? 28 : 0
            radius: 12
            color: expandHover.hovered
                ? Theme.chipHover
                : Qt.alpha(Theme.chipHover, 0.72)

            Text {
                anchors.centerIn: parent
                text: root.expanded
                    ? "Ver menos"
                    : "Ver " + root.hiddenCount + " más"
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 10
                font.weight: Font.DemiBold
            }

            HoverHandler {
                id: expandHover
                cursorShape: Qt.PointingHandCursor
            }

            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton
                onClicked: root.expanded = !root.expanded
            }
        }

        Item {
            id: listArea
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: titleRow.bottom
            anchors.topMargin: 8
            anchors.bottom: root.hasMore ? expandRow.top : actionRow.top
            anchors.bottomMargin: 8

            ListView {
                id: list
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: root.expanded || !root.hasMore
                    ? listArea.height
                    : Math.min(listArea.height,
                        root.maxCollapsed * 60 + (root.maxCollapsed - 1) * 8)
                model: root.model
                clip: true
                spacing: 8
                boundsBehavior: Flickable.StopAtBounds
                interactive: root.expanded || !root.hasMore

                delegate: Item {
                    id: entryItem

                    readonly property string desktopEntryId:
                        (typeof desktopEntry === "undefined" || !desktopEntry)
                            ? "" : String(desktopEntry)

                    width: list.width
                    height: 60

                    Rectangle {
                        anchors.fill: parent
                        radius: 12
                        color: entryHover.hovered && entryItem.desktopEntryId.length > 0
                            ? Theme.chipHover : Qt.alpha(Theme.chipHover, 0.72)

                        Behavior on color {
                            ColorAnimation {
                                duration: Theme.durFast
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    Rectangle {
                        id: appIconTile
                        anchors.left: parent.left
                        anchors.leftMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 38
                        height: 38
                        radius: 10
                        color: Qt.alpha(Theme.m3Primary, 0.24)

                        Image {
                            id: appIconImage
                            anchors.centerIn: parent
                            width: 20
                            height: 20
                            source: IconResolver.resolved(appIcon)
                            sourceSize.width: 40
                            sourceSize.height: 40
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            visible: source !== "" && status === Image.Ready
                        }

                        Text {
                            anchors.centerIn: parent
                            visible: !appIconImage.visible
                            text: (appName.length > 0 ? appName
                                : (summary.length > 0 ? summary : "?"))
                                .charAt(0).toUpperCase()
                            color: Theme.m3Primary
                            font.family: Theme.fontUI
                            font.pixelSize: 14
                            font.weight: Font.DemiBold
                        }
                    }

                    Column {
                        anchors.left: appIconTile.right
                        anchors.leftMargin: 9
                        anchors.right: parent.right
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 1

                        Item {
                            width: parent.width
                            height: 13

                            Text {
                                anchors.left: parent.left
                                anchors.right: stampText.left
                                anchors.rightMargin: 6
                                text: appName.length > 0 ? appName : "Sistema"
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 8
                                font.weight: Font.Medium
                                elide: Text.ElideRight
                            }

                            Text {
                                id: stampText
                                anchors.right: parent.right
                                text: root.relativeStamp(stamp)
                                color: Theme.textDim
                                font.family: Theme.fontUI
                                font.pixelSize: 8
                            }
                        }

                        Text {
                            width: parent.width
                            text: summary.length > 0
                                ? summary
                                : (body.length > 0 ? body : "Notificación")
                            color: Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        Text {
                            width: parent.width
                            visible: summary.length > 0 && body.length > 0
                            text: body
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 9
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }
                    }

                    HoverHandler {
                        id: entryHover
                        cursorShape: entryItem.desktopEntryId.length > 0
                            ? Qt.PointingHandCursor : Qt.ArrowCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        enabled: entryItem.desktopEntryId.length > 0
                        onClicked: root.notificationActivated(entryItem.desktopEntryId)
                    }
                }
            }

            Column {
                anchors.centerIn: parent
                visible: root.count === 0
                spacing: 6

                IconImage {
                    anchors.horizontalCenter: parent.horizontalCenter
                    implicitSize: 30
                    source: IconResolver.firstOf([
                        "notifications", "preferences-desktop-notification"
                    ])
                    opacity: 0.45
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: Theme.textDim
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Sin notificaciones"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Todo al día"
                    color: Theme.textDim
                    opacity: 0.7
                    font.family: Theme.fontUI
                    font.pixelSize: 9
                }
            }
        }
    }
}
