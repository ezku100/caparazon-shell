import Quickshell
import Quickshell.Wayland
import QtQuick
import "../../theme"

// Tarjeta emergente de la barra en un overlay local del monitor.
//
// Sustituye a los xdg_popup para globos y menús de la barra: se posiciona
// con coordenadas locales de la pantalla (mapToItem + origen de la ventana
// de la barra) y queda siempre pegada al borde interior de la barra. En
// monitores apilados o con QT_SCALE_FACTOR el compositor podía descolocar
// los xdg_popup por encima de la barra o en medio de la pantalla.
//
// El contenido se pasa en `contentComponent` y se dibuja dentro de `card`;
// la sombra puede salir de la tarjeta porque la ventana ocupa la pantalla
// completa y la máscara sólo deja interactiva la tarjeta (o el fondo modal).
PanelWindow {
    id: root

    property Item anchorItem: null
    // Pantalla de la barra; se pasa desde Bar.qml.
    property var barScreen: null
    property bool opened: true
    // La tarjeta aparece y se despide con fundido en su sitio, sin escala ni
    // deslizamiento. `closing` mantiene mapeada la ventana el tiempo del fade.
    property bool revealed: false
    property bool closing: false
    // La barra está abajo: la tarjeta crece hacia arriba.
    property bool menusAbove: false
    // Barra vertical: la tarjeta sale hacia el interior de la pantalla.
    property bool vertical: false
    property bool barAtLeft: false
    // Fondo modal para tarjetas interactivas: pulsar fuera emite dismissed().
    property bool modal: false
    property real cardWidth: 252
    property real cardHeight: 40
    property int edgeGap: 6
    property int screenMargin: 12
    property Component contentComponent: null

    signal dismissed()

    property real anchorX: 0
    property real anchorY: 0
    property real anchorW: 1
    property real anchorH: 1

    readonly property real screenW: root.screen ? root.screen.width : 1920
    readonly property real screenH: root.screen ? root.screen.height : 1080
    readonly property int barWindowThickness: Theme.barHeight + Theme.shadowPad
    readonly property real itemCenterX: root.anchorX + root.anchorW / 2
    readonly property real itemCenterY: root.anchorY + root.anchorH / 2
    readonly property real barInnerX: root.vertical
        ? (root.barAtLeft
            ? root.itemCenterX + Theme.barHeight / 2
            : root.itemCenterX - Theme.barHeight / 2)
        : root.itemCenterX
    readonly property real barInnerY: root.vertical
        ? root.itemCenterY
        : (root.menusAbove
            ? root.itemCenterY - Theme.barHeight / 2
            : root.itemCenterY + Theme.barHeight / 2)

    readonly property real availableHeight: {
        if (root.vertical)
            return Math.max(1, root.screenH - root.screenMargin * 2);
        if (root.menusAbove)
            return Math.max(1, root.barInnerY - root.edgeGap - root.screenMargin);
        return Math.max(1,
            root.screenH - root.barInnerY - root.edgeGap - root.screenMargin);
    }
    readonly property real usedHeight: Math.max(1,
        Math.min(root.cardHeight, root.availableHeight))

    readonly property real cardX: {
        if (root.vertical) {
            const x = root.barAtLeft
                ? root.barInnerX + root.edgeGap
                : root.barInnerX - root.edgeGap - root.cardWidth;
            return Math.max(root.screenMargin,
                Math.min(x, root.screenW - root.cardWidth - root.screenMargin));
        }
        const centered = root.itemCenterX - root.cardWidth / 2;
        return Math.max(root.screenMargin,
            Math.min(centered, root.screenW - root.cardWidth - root.screenMargin));
    }
    readonly property real cardY: {
        if (root.vertical) {
            const centered = root.itemCenterY - root.usedHeight / 2;
            return Math.max(root.screenMargin,
                Math.min(centered, root.screenH - root.usedHeight - root.screenMargin));
        }
        if (root.menusAbove)
            return Math.max(root.screenMargin,
                root.barInnerY - root.edgeGap - root.usedHeight);
        return root.barInnerY + root.edgeGap;
    }

    function refreshAnchor() {
        if (!root.anchorItem)
            return;
        const point = root.anchorItem.mapToItem(null, 0, 0);
        let originX = 0;
        let originY = 0;
        if (root.vertical) {
            originX = root.barAtLeft ? 0 : root.screenW - root.barWindowThickness;
        } else if (root.menusAbove) {
            originY = root.screenH - root.barWindowThickness;
        }
        root.anchorX = point.x + originX;
        root.anchorY = point.y + originY;
        root.anchorW = root.anchorItem.width;
        root.anchorH = root.anchorItem.height;
    }

    function refreshReveal() {
        if (!root.opened) {
            root.revealed = false;
            return;
        }
        root.revealed = false;
        Qt.callLater(function() {
            if (root.opened)
                root.revealed = true;
        });
    }

    onAnchorItemChanged: if (root.opened) root.refreshAnchor()
    onOpenedChanged: {
        if (root.opened) {
            root.closing = false;
            closeTimer.stop();
            root.refreshAnchor();
            root.refreshReveal();
        } else {
            root.revealed = false;
            root.closing = true;
            closeTimer.restart();
        }
    }
    Timer {
        id: closeTimer
        interval: Theme.dur + 20
        onTriggered: root.closing = false
    }
    Component.onCompleted: {
        if (root.opened) {
            root.refreshAnchor();
            root.refreshReveal();
        }
    }

    // La barra puede estar revelándose o animando su contenido: se recalcula
    // el ancla mientras la tarjeta está visible.
    Timer {
        interval: 120
        repeat: true
        running: root.opened && root.anchorItem !== null
        onTriggered: root.refreshAnchor()
    }

    visible: (root.opened || root.closing || root.revealed)
        && root.anchorItem !== null && root.contentComponent !== null
    screen: root.barScreen
    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // "utility": fuera del WindowHeap de Overview y sin el deslizamiento de
    // slidingnotifications que KWin aplica a las superficies Notification.
    WlrLayershell.namespace: "utility"

    // Modal: toda la pantalla menos la franja de la barra (los iconos siguen
    // clicables). No modal: sólo la tarjeta, para no robar eventos al resto.
    mask: Region {
        x: root.modal ? 0 : card.x
        y: root.modal ? 0 : card.y
        width: root.modal ? root.screenW : card.width
        height: root.modal ? root.screenH : card.height

        Region {
            x: root.modal && root.vertical && !root.barAtLeft
                ? root.screenW - Theme.barHeight : 0
            y: root.modal && !root.vertical && root.menusAbove
                ? root.screenH - Theme.barHeight : 0
            width: root.modal
                ? (root.vertical ? Theme.barHeight : root.screenW) : 0
            height: root.modal
                ? (root.vertical ? root.screenH : Theme.barHeight) : 0
            intersection: Intersection.Subtract
        }
    }

    MouseArea {
        anchors.fill: parent
        visible: root.modal
        enabled: root.modal
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        onPressed: root.dismissed()
    }

    Item {
        id: card
        x: root.cardX
        y: root.cardY
        width: root.cardWidth
        height: root.usedHeight
        opacity: root.revealed ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.dur
                easing.type: Easing.OutQuart
            }
        }

        // El relleno de la tarjeta no debe llegar al fondo modal.
        MouseArea {
            anchors.fill: parent
            enabled: root.modal
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onPressed: function(mouse) { mouse.accepted = true }
        }

        Loader {
            anchors.fill: parent
            active: root.opened || root.closing
            sourceComponent: root.contentComponent
        }
    }
}
