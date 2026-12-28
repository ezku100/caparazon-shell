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

    readonly property var values: server && server.trackedNotifications
        ? server.trackedNotifications.values
        : []
    // Cola apilada: se muestra una y el resto espera detrás con su conteo.
    // La rueda recorre la cola sin descartar nada; una llegada nueva
    // vuelve al frente.
    property int queueOffset: 0
    readonly property int queued: Math.max(0, values.length - 1)
    readonly property var notification: values && values.length > 0
        ? values[Math.max(0, values.length - 1
            - Math.min(root.queueOffset, values.length - 1))]
        : null

    onValuesChanged: root.queueOffset = 0
    readonly property bool active: notification !== null && !root.suppressed

    // Icono de la app que lanzó el aviso; si no trae uno, el genérico de
    // notificación (firstOf nunca devuelve "" porque cae al icono genérico).
    readonly property string iconSource: {
        if (!notification)
            return "";
        const appIcon = IconResolver.resolved(notification.appIcon);
        if (appIcon.length > 0)
            return appIcon;
        return IconResolver.firstOf([
            "notifications-symbolic",
            "dialog-information-symbolic",
            "preferences-desktop-notification"
        ]);
    }

    width: active
        ? (root.vertical ? Theme.barHeight : Math.min(260, content.implicitWidth + 16))
        : 0
    height: Theme.barHeight
    visible: active || width > 0.5

    // 0→1 gobierna entrada y salida: fundido, un "pop" corto (escala con
    // rebote al entrar) y un desliz de 6 px desde el filo interior. Un solo
    // driver mantiene el gesto acompasado en vez de tres animaciones sueltas.
    property real presence: active ? 1 : 0
    Behavior on presence {
        NumberAnimation {
            duration: root.active ? 280 : 150
            easing.type: root.active ? Easing.OutBack : Easing.InCubic
            easing.overshoot: 1.12
        }
    }
    opacity: presence
    scale: 0.84 + 0.16 * presence
    transformOrigin: Item.Center
    transform: Translate {
        x: (1 - root.presence) * (root.vertical ? -6 : 6)
    }

    // Hueco que ocupa en la columna vertical. Se anima para que al entrar o
    // salir el aviso el reloj y la carátula se deslicen, en vez de saltar.
    property real slot: root.vertical && root.active ? 26 : 0
    Behavior on slot {
        NumberAnimation { duration: 260; easing.type: Easing.OutCubic }
    }
    // El ColumnLayout manda el tamaño: sin preferidos usa implicitWidth (0) y
    // el chip se dibuja fuera de la barra; sin aviso no debe reservar hueco.
    Layout.preferredWidth: root.vertical
        ? (root.active ? Theme.barHeight : 0)
        : Theme.barHeight
    Layout.preferredHeight: root.vertical ? root.slot : root.height

    Behavior on width {
        NumberAnimation { duration: Theme.dur; easing.type: Easing.OutCubic }
    }

    // Quickshell no expira solo: trackedNotifications conserva la instancia.
    // El expire_timeout de D-Bus viene en milisegundos; si no viene, 5 s.
    // Al pasar el ratón encima el tiempo se pausa, para poder leerla.
    property real expireTotal: 5000
    property real expireLeft: 5000
    property bool hovered: false

    Timer {
        id: expireTimer
        interval: 100
        repeat: true
        running: root.active && !root.hovered
        onTriggered: {
            root.expireLeft -= 100;
            if (root.expireLeft <= 0 && root.notification)
                root.notification.dismiss();
        }
    }

    onNotificationChanged: {
        if (!notification)
            return;
        const timeout = notification.expireTimeout;
        root.expireTotal = timeout > 0 ? Math.round(timeout) : 5000;
        root.expireLeft = root.expireTotal;
    }

    function dismissAll() {
        const copy = root.values.slice();
        for (let i = 0; i < copy.length; ++i)
            copy[i].dismiss();
    }

    // Clic izquierdo: abrir la app que mandó el aviso. Primero su acción
    // por defecto (la que abre el chat, el correo, etc.); si no trae,
    // lanzar su .desktop. El aviso se descarta al abrirla.
    function openNotification() {
        const notif = root.notification;
        if (!notif)
            return;
        const actions = notif.actions || [];
        for (let i = 0; i < actions.length; ++i) {
            if (actions[i].identifier === "default") {
                actions[i].invoke();
                notif.dismiss();
                return;
            }
        }
        if (notif.desktopEntry)
            Quickshell.execDetached(["gtk-launch", notif.desktopEntry]);
        notif.dismiss();
    }

    Rectangle {
        id: pill
        anchors.verticalCenter: parent.verticalCenter
        anchors.horizontalCenter: parent.horizontalCenter
        width: root.vertical ? 26 : root.width
        height: root.vertical ? 26 : 28
        radius: ShellLayout.retroRadius(root.vertical ? width / 2 : 9)
        color: "transparent"
        clip: true

        GlassCard {
            anchors.fill: parent
            radius: pill.radius
            fill: Theme.chip
            bevel: 6
        }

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
                width: Math.min(216, Math.max(summary.implicitWidth, body.implicitWidth))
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
                    text: root.notification
                        ? (root.notification.summary
                            || root.notification.body
                            || root.notification.appName
                            || "Notificación")
                        : ""
                }

                Text {
                    id: body
                    width: parent.width
                    visible: root.notification
                        && root.notification.summary !== ""
                        && root.notification.body !== ""
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 8
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    text: root.notification ? root.notification.body : ""
                }
            }
        }

        // Conteo de la cola: cuántas esperan detrás de la visible.
        Rectangle {
            visible: root.queued > 0
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.rightMargin: 3
            anchors.topMargin: 3
            width: queueText.implicitWidth + 8
            height: 13
            radius: ShellLayout.retroRadius(7)
            color: Theme.m3Primary
            z: 3

            Text {
                id: queueText
                anchors.centerIn: parent
                text: "+" + root.queued
                color: Theme.m3OnPrimary
                font.family: Theme.fontUI
                font.pixelSize: 8
                font.weight: Font.DemiBold
            }
        }

        // Tiempo que le queda antes de irse sola.
        Rectangle {
            visible: !root.vertical
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            height: 2
            width: parent.width * Math.max(0, Math.min(1,
                root.expireLeft / Math.max(1, root.expireTotal)))
            color: Theme.m3Primary
            opacity: 0.75
            z: 3
        }

        HoverHandler {
            onHoveredChanged: root.hovered = hovered
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: (mouse) => {
                if (mouse.button === Qt.RightButton) {
                    if (root.notification)
                        root.notification.dismiss();
                } else {
                    root.openNotification();
                }
            }
            onWheel: (wheel) => {
                if (root.values.length < 2)
                    return;
                const delta = wheel.angleDelta.y > 0 ? 1 : -1;
                root.queueOffset = Math.max(0, Math.min(
                    root.values.length - 1, root.queueOffset + delta));
            }
        }
    }
}
