import Quickshell
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"
import "../icons"

// Notificación activa más reciente. Vive al lado del reloj dentro del
// grupo centrado: cuando aparece, el reloj se desplaza hacia escritorios
// y el chip ocupa el espacio de la derecha, manteniendo el conjunto al centro.
Item {
    id: root

    property var server: null
    // Vertical: sólo el icono, con el ancho de la barra.
    property bool vertical: false
    // "No molestar": el chip no se dibuja, pero el historial sigue guardando
    // las notificaciones en el servidor.
    property bool suppressed: false
    // La barra calcula el hueco libre entre el reloj y los anillos/bandeja:
    // el chip nunca crece más allá de ese límite, así el texto se elide y no
    // se desborda sobre los iconos de la derecha.
    property int maxWidth: 260
    readonly property int maxTextWidth: Math.max(48, root.maxWidth - 39)

    readonly property var values: server && server.trackedNotifications
        ? server.trackedNotifications.values
        : []
    readonly property var notification: values && values.length > 0
        ? values[values.length - 1]
        : null
    readonly property bool active: notification !== null && !root.suppressed

    // Icono de la app que lanzó el aviso; si no trae uno, el genérico de
    // notificación (firstOf nunca devuelve "" porque cae al icono genérico).
    readonly property string iconSource: {
        if (!notification)
            return "";
        const appIcon = IconResolver.resolved(notification.appIcon);
        if (appIcon.length > 0)
            return appIcon;
        // notify-send (y muchas apps) manda el icono en image-path, que
        // Quickshell expone como notification.image en vez de appIcon.
        const image = IconResolver.resolved(notification.image);
        if (image.length > 0)
            return image;
        return IconResolver.firstOf([
            "notifications-symbolic",
            "dialog-information-symbolic",
            "preferences-desktop-notification"
        ]);
    }

    // Cuerpo limpio: quita el HTML que mandan algunos navegadores y colapsa
    // espacios para que el texto quepa en una línea sin desbordarse.
    function cleanText(value) {
        let text = String(value || "");
        if (/<[a-z][^>]*>/i.test(text))
            text = text.replace(/<style[\s\S]*?<\/style>/gi, " ")
                .replace(/<[^>]*>/g, " ");
        return text.replace(/\s+/g, " ").trim();
    }

    readonly property string summaryText: {
        if (!root.notification)
            return "";
        return root.cleanText(root.notification.summary
            || root.notification.body
            || root.notification.appName
            || "Notificación");
    }

    readonly property string bodyText: root.notification
        ? root.cleanText(root.notification.body)
        : ""

    width: active
        ? (root.vertical ? Theme.barHeight : Math.min(root.maxWidth, content.implicitWidth + 16))
        : 0
    height: Theme.barHeight
    visible: active || width > 0.5

    // Aparición y salida en fundido, en su posición: la tarjeta no sube ni
    // baja ni hace pop de escala; el hueco animado del layout acompaña aparte.
    property real presence: active ? 1 : 0
    Behavior on presence {
        NumberAnimation {
            duration: root.active ? 280 : 150
            easing.type: Easing.OutQuart
        }
    }
    opacity: presence

    // Hueco que ocupa en la columna vertical. Se anima para que al entrar o
    // salir el aviso el reloj y la carátula se deslicen, en vez de saltar.
    property real slot: root.vertical && root.active ? 26 : 0
    Behavior on slot {
        NumberAnimation { duration: 260; easing.type: Easing.OutQuart }
    }
    // El ColumnLayout manda el tamaño: sin preferidos usa implicitWidth (0) y
    // el chip se dibuja fuera de la barra; sin aviso no debe reservar hueco.
    Layout.preferredWidth: root.vertical
        ? (root.active ? Theme.barHeight : 0)
        : Theme.barHeight
    Layout.preferredHeight: root.vertical ? root.slot : root.height

    Behavior on width {
        NumberAnimation {
            duration: root.active ? 300 : 220
            easing.type: Easing.OutQuart
        }
    }

    // Quickshell no expira solo: trackedNotifications conserva la instancia.
    // El expire_timeout de D-Bus viene en milisegundos; si no viene, 5 s.
    Timer {
        id: expireTimer
        repeat: false
        onTriggered: if (root.notification)
            root.notification.expire()
    }

    function restartExpireTimer() {
        if (!root.notification || chipHover.hovered) {
            expireTimer.stop();
            return;
        }
        const timeout = root.notification.expireTimeout;
        expireTimer.interval = timeout > 0 ? Math.round(timeout) : 5000;
        expireTimer.restart();
    }

    onNotificationChanged: root.restartExpireTimer()

    HoverHandler {
        id: chipHover
        cursorShape: Qt.PointingHandCursor

        onHoveredChanged: {
            if (hovered)
                expireTimer.stop();
            else if (root.notification)
                root.restartExpireTimer();
        }
    }

    // Si la app actualiza la notificación con replaces_id, Quickshell no
    // vuelve a emitir la señal notification: renovamos el temporizador para
    // que el aviso actualizado no herede el tiempo restante del anterior.
    Connections {
        target: root.notification

        function onSummaryChanged() {
            root.restartExpireTimer();
        }

        function onBodyChanged() {
            root.restartExpireTimer();
        }

        function onExpireTimeoutChanged() {
            root.restartExpireTimer();
        }
    }

    StyledSurface {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.vertical ? 26 : root.width
        height: root.vertical ? 26 : 28
        // Chip horizontal con radio 9 (filosofía del Caparazón original);
        // en vertical es un círculo centrado.
        radius: root.vertical ? width / 2 : 9
        variant: "chip"
        showBorder: false
        clip: true

        Row {
            id: content
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: root.vertical ? undefined : parent.left
            anchors.leftMargin: 8
            anchors.horizontalCenter: root.vertical ? parent.horizontalCenter : undefined
            spacing: 7

            Image {
                anchors.verticalCenter: parent.verticalCenter
                width: 16
                height: 16
                visible: root.iconSource !== ""
                source: root.iconSource
                sourceSize.width: 16
                sourceSize.height: 16
                fillMode: Image.PreserveAspectFit
            }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                visible: !root.vertical
                width: Math.min(root.maxTextWidth,
                    Math.max(summary.implicitWidth, body.implicitWidth))
                spacing: 0

                Text {
                    id: summary
                    width: parent.width
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    text: root.summaryText
                }

                Text {
                    id: body
                    width: parent.width
                    visible: root.notification
                        && root.notification.summary !== ""
                        && root.bodyText !== ""
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 8
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    text: root.bodyText
                }
            }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton
            cursorShape: Qt.PointingHandCursor
            onClicked: if (root.notification)
                root.notification.dismiss()
        }
    }
}
