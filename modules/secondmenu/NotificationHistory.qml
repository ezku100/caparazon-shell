import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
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

    // Volumen de avisos: oculto tras un botón de altavoz en el título; al
    // pulsarlo se despliega un deslizador compacto. La shell de la barra no
    // lo activa, solo la categoría Calendario.
    property bool showVolumeControl: false
    property real volume: 100
    property bool volumeOpen: false

    signal notificationActivated(string entry)
    signal volumeCommitted(real value)

    readonly property int count: model ? model.count : 0
    readonly property int maxCollapsed: 2
    readonly property bool hasMore: root.count > root.maxCollapsed
    readonly property int hiddenCount: Math.max(0, root.count - root.maxCollapsed)
    readonly property bool doNotDisturb: root.quickState
        ? root.quickState.doNotDisturb : false

    // Acciones de la notificación activa (la única que sigue viva en
    // NotificationServer, que es la que puede invocarlas por D-Bus). Las
    // acciones guardadas de avisos ya cerrados se conservan en el modelo y
    // en notifications.json, pero NotificationAction.invoke() necesita el
    // objeto vivo; por eso los botones salen sólo para la activa.
    readonly property string liveEntryId: root.quickState
        ? String(root.quickState.liveEntryId || "") : ""
    readonly property var liveActions: root.quickState
        && root.quickState.liveActions ? root.quickState.liveActions : []
    readonly property bool liveEntryVisible: {
        if (root.liveEntryId.length === 0 || !root.model)
            return false;
        for (let i = 0; i < root.model.count; ++i) {
            const entry = root.model.get(i);
            if (entry && String(entry.entryId || "") === root.liveEntryId)
                return true;
        }
        return false;
    }
    readonly property bool hasLiveActions: root.liveEntryVisible
        && root.liveActions.length > 0

    property bool expanded: false

    function invokeLiveAction(identifier) {
        if (!root.quickState
                || typeof root.quickState.invokeLiveAction !== "function")
            return;
        root.quickState.invokeLiveAction(identifier);
    }

    function clearHistoryFile() {
        clearHistoryProc.command = [
            "caparazon-state", "clear-history"
        ];
        clearHistoryProc.running = true;
    }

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

    Process {
        id: clearHistoryProc
    }

    StyledSurface {
        anchors.fill: parent
        radius: 16
        variant: "card"
        showBorder: false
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

            Row {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

                StyledSurface {
                    id: volumeButton
                    visible: root.showVolumeControl
                    width: 22
                    height: 22
                    radius: 11
                    variant: root.volumeOpen ? "primary" : "focus"
                    showBorder: false
                    opacity: root.volumeOpen || volumeHover.hovered ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: Theme.durFast
                            easing.type: Easing.OutQuart
                        }
                    }

                    IconImage {
                        anchors.centerIn: parent
                        implicitSize: 13
                        source: IconResolver.firstOf(
                            root.volume <= 0 ? ["audio-volume-muted"]
                            : root.volume < 40 ? ["audio-volume-low"]
                            : root.volume < 75 ? ["audio-volume-medium"]
                            : ["audio-volume-high"])
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            colorization: 1.0
                            colorizationColor: root.volumeOpen
                                ? Theme.surfaceItemColor("primary")
                                : Theme.iconTintMuted
                        }
                    }

                    HoverHandler {
                        id: volumeHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        onClicked: root.volumeOpen = !root.volumeOpen
                    }
                }

                StyledSurface {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.count > 0
                    width: 22
                    height: 22
                    radius: 11
                    variant: "chip"
                    showBorder: false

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
        }

        Item {
            id: volumeRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: titleRow.bottom
            height: root.volumeOpen ? 28 : 0
            opacity: root.volumeOpen ? 1 : 0
            clip: true

            Behavior on height {
                NumberAnimation {
                    duration: 180
                    easing.type: Easing.OutQuart
                }
            }

            Behavior on opacity {
                NumberAnimation {
                    duration: 140
                    easing.type: Easing.OutQuart
                }
            }

            SettingSlider {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 4
                compact: true
                label: "Volumen"
                from: 0
                to: 100
                step: 5
                suffix: " %"
                value: root.volume
                onCommitted: (value) => root.volumeCommitted(Math.round(value))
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

                StyledSurface {
                    id: dndButton
                    width: (parent.width - parent.spacing) / 2
                    height: parent.height
                    radius: 12
                    variant: root.doNotDisturb
                        ? "primary"
                        : (dndHover.hovered ? "focus" : "chip")
                    showBorder: false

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
                                    ? Theme.surfaceItemColor("primary")
                                    : Theme.iconTint
                            }
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: "No molestar"
                            color: root.doNotDisturb
                                ? Theme.surfaceItemColor("primary")
                                : Theme.text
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

                StyledSurface {
                    id: clearButton
                    width: (parent.width - parent.spacing) / 2
                    height: parent.height
                    radius: 12
                    variant: clearHover.hovered ? "focus" : "chip"
                    showBorder: false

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
                                colorizationColor: clearHover.hovered
                                    ? Theme.iconTintHover : Theme.iconTint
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
                            root.clearHistoryFile();
                        }
                    }
                }
            }
        }

        Item {
            id: liveActionRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: actionRow.top
            anchors.bottomMargin: 8
            visible: root.hasLiveActions
            height: root.hasLiveActions ? 28 : 0

            Row {
                anchors.fill: parent
                spacing: 6

                Repeater {
                    model: root.liveActions

                    delegate: StyledSurface {
                        id: liveActionButton
                        required property var modelData
                        readonly property string actionId: String(
                            modelData.identifier || modelData.text || "")
                        readonly property string actionLabel: String(
                            modelData.text || modelData.identifier || "Acción")
                        width: (liveActionRow.width
                                - (root.liveActions.length - 1) * 6)
                            / Math.max(1, root.liveActions.length)
                        height: 28
                        radius: 12
                        variant: liveActionHover.hovered ? "focus" : "chip"
                        showBorder: false

                        Text {
                            anchors.centerIn: parent
                            width: parent.width - 12
                            horizontalAlignment: Text.AlignHCenter
                            text: liveActionButton.actionLabel
                            color: Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                            maximumLineCount: 1
                        }

                        HoverHandler {
                            id: liveActionHover
                            cursorShape: Qt.PointingHandCursor
                        }

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            onClicked: root.invokeLiveAction(
                                liveActionButton.actionId)
                        }
                    }
                }
            }
        }

        StyledSurface {
            id: expandRow
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: liveActionRow.visible
                ? liveActionRow.top : actionRow.top
            anchors.bottomMargin: 8
            visible: root.hasMore
            height: root.hasMore ? 28 : 0
            radius: 12
            variant: expandHover.hovered ? "focus" : "chip"
            showBorder: false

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
            anchors.top: volumeRow.bottom
            anchors.topMargin: 8
            anchors.bottom: root.hasMore
                ? expandRow.top
                : (liveActionRow.visible ? liveActionRow.top : actionRow.top)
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
                    readonly property string imageName:
                        (typeof image === "undefined" || !image)
                            ? "" : String(image)
                    readonly property bool critical:
                        typeof urgency !== "undefined"
                        && String(urgency) === "critical"
                    readonly property string iconSource: {
                        const fromApp = IconResolver.resolved(appIcon);
                        if (fromApp.length > 0)
                            return fromApp;
                        return IconResolver.resolved(imageName);
                    }

                    width: list.width
                    height: 60

                    StyledSurface {
                        anchors.fill: parent
                        radius: 12
                        variant: entryHover.hovered
                                && entryItem.desktopEntryId.length > 0
                            ? "focus" : "chip"
                        showBorder: false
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
                            source: entryItem.iconSource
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
                            color: entryItem.critical ? Theme.m3Error : Theme.text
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
                    layer.enabled: true
                    layer.effect: MultiEffect {
                        colorization: 1.0
                        colorizationColor: Theme.iconTintMuted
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
