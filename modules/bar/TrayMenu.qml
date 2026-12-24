import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"
import "../../components"

// Menú de bandeja propio: burbuja Material 3 sin blur.
// QMenu nativo no se puede estilizar, así que dibujamos el menú en QML
// usando QsMenuOpener (datos DBusMenu).
//
// La tarjeta vive en un PanelWindow overlay de la pantalla de la barra y se
// posiciona en coordenadas locales del monitor. Así no depende del
// xdg_popup: en configuraciones con varios monitores apilados y
// QT_SCALE_FACTOR el compositor podía colocarlo sobre la barra o encima de
// ella; aquí el borde superior siempre queda debajo de la barra (o encima
// cuando la barra está abajo, o al lado interior si es vertical).
PanelWindow {
    id: root

    required property var menuHandle
    required property Item anchorItem
    // Pantalla de la barra que abrió el menú.
    property var barScreen: null

    // Menú padre cuando este es un submenú. Permite cerrar toda la cadena.
    property var parentMenu: null
    // La barra está abajo: la tarjeta crece hacia arriba.
    property bool menusAbove: false
    // Barra vertical: la tarjeta sale hacia el interior de la pantalla a la
    // altura del icono (derecha si la barra está a la izquierda y viceversa).
    property bool vertical: false
    property bool barAtLeft: false
    property bool opened: false
    // La ventana sigue mapeada mientras la tarjeta se desvanece al cerrar.
    property bool closing: false
    // El puntero está dentro de la burbuja; el icono de la bandeja lo usa
    // para no cerrar el menú al pasar del icono a la burbuja.
    property bool menuHovered: false
    property int menuWidth: 252
    property var menuState: null
    property var childMenu: null

    // Coordenadas de pantalla del icono o de la fila que abre el menú. Se
    // recalculan al abrir (y al cambiar de submenú) con mapToItem, porque las
    // posiciones de los ítems no son propiedades observables.
    property real anchorX: 0
    property real anchorY: 0
    property real anchorW: 1
    property real anchorH: 1

    readonly property int edgeGap: 6
    readonly property int screenMargin: 12
    readonly property real screenW: root.screen ? root.screen.width : 1920
    readonly property real screenH: root.screen ? root.screen.height : 1080
    readonly property int barWindowThickness: Theme.barHeight + Theme.shadowPad
    readonly property real itemCenterX: root.anchorX + root.anchorW / 2
    readonly property real itemCenterY: root.anchorY + root.anchorH / 2
    // Borde interior de la barra (el que mira al escritorio).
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
    readonly property real cardWidth: Math.max(160,
        Math.min(root.menuWidth, root.screenW - root.screenMargin * 2))
    readonly property real maxMenuHeight: {
        if (root.parentMenu) {
            return Math.max(120, Math.min(720,
                root.screenH - root.anchorY - root.screenMargin));
        }
        if (root.vertical)
            return Math.max(120, Math.min(720,
                root.screenH - root.screenMargin * 2));
        if (root.menusAbove) {
            return Math.max(120, Math.min(720,
                root.barInnerY - root.edgeGap - root.screenMargin));
        }
        return Math.max(120, Math.min(720,
            root.screenH - root.barInnerY - root.edgeGap - root.screenMargin));
    }
    readonly property int menuContentHeight: menuColumn.implicitHeight + 12
    readonly property real bodyHeight: Math.max(40,
        Math.min(root.menuContentHeight, root.maxMenuHeight))

    // Menú raíz horizontal arriba: centrado bajo el icono y siempre debajo
    // de la barra. Abajo: por encima; vertical: al costado interior.
    readonly property real cardX: {
        if (root.parentMenu) {
            return Math.max(root.screenMargin,
                root.anchorX - root.cardWidth - root.edgeGap);
        }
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
        if (root.parentMenu) {
            return Math.max(root.screenMargin,
                Math.min(root.anchorY,
                    root.screenH - root.bodyHeight - root.screenMargin));
        }
        if (root.vertical) {
            const centered = root.itemCenterY - root.bodyHeight / 2;
            return Math.max(root.screenMargin,
                Math.min(centered, root.screenH - root.bodyHeight - root.screenMargin));
        }
        if (root.menusAbove)
            return Math.max(root.screenMargin,
                root.barInnerY - root.edgeGap - root.bodyHeight);
        return root.barInnerY + root.edgeGap;
    }

    signal activated()
    signal submenuRequested(var handle, var anchor)

    function notifyOpened(handle) {
        if (!handle)
            return;
        if (typeof handle.sendOpened === "function")
            handle.sendOpened();
        else if (handle.menu && typeof handle.menu.sendOpened === "function")
            handle.menu.sendOpened();
    }

    function notifyClosed(handle) {
        if (!handle)
            return;
        if (typeof handle.sendClosed === "function")
            handle.sendClosed();
        else if (handle.menu && typeof handle.menu.sendClosed === "function")
            handle.menu.sendClosed();
    }

    function refreshAnchor() {
        if (!root.anchorItem)
            return;
        const point = root.anchorItem.mapToItem(null, 0, 0);
        let originX = 0;
        let originY = 0;
        if (!root.parentMenu) {
            // El icono vive en la ventana de la barra, que está anclada a un
            // borde del monitor; se traduce a coordenadas locales de pantalla.
            if (root.vertical) {
                originX = root.barAtLeft
                    ? 0 : root.screenW - root.barWindowThickness;
            } else if (root.menusAbove) {
                originY = root.screenH - root.barWindowThickness;
            }
        }
        root.anchorX = point.x + originX;
        root.anchorY = point.y + originY;
        root.anchorW = root.anchorItem.width;
        root.anchorH = root.anchorItem.height;
    }

    function open() {
        if (opened || !menuHandle)
            return;
        refreshAnchor();
        if (menuState && typeof menuState.activate === "function")
            menuState.activate(root);
        closing = false;
        closeTimer.stop();
        opened = true;
        notifyOpened(menuHandle);
    }

    function close() {
        if (childMenu) {
            const child = childMenu;
            childMenu = null;
            child.close();
        }
        if (!opened)
            return;
        // `closing` va antes: la ventana sigue mapeada durante el fundido.
        closing = true;
        opened = false;
        menuHovered = false;
        if (menuState && typeof menuState.deactivate === "function")
            menuState.deactivate(root);
        notifyClosed(menuHandle);
        if (parentMenu && parentMenu.childMenu === root)
            parentMenu.childMenu = null;
    }

    function toggle() {
        opened ? close() : open();
    }

    function openChild(menu) {
        if (!menu)
            return;
        if (childMenu && childMenu !== menu)
            childMenu.close();
        childMenu = menu;
        menu.open();
    }

    // Menú raíz de la cadena (el que cuelga del icono de la barra).
    function topMenu() {
        let menu = root;
        while (menu.parentMenu)
            menu = menu.parentMenu;
        return menu;
    }

    function activateEntry(entry) {
        if (!entry || entry.isSeparator || !entry.enabled)
            return;
        if (entry.hasChildren)
            return;
        // DBusMenuItem expone sendTriggered(); QsMenuEntry.triggered es una
        // señal que el backend emite al activar, no un método de activación.
        if (typeof entry.sendTriggered === "function")
            entry.sendTriggered();
        else if (typeof entry.triggered === "function")
            entry.triggered();
        activated();
        close();
    }

    onAnchorItemChanged: if (root.opened) root.refreshAnchor()
    onOpenedChanged: {
        if (root.opened) {
            root.closing = false;
            closeTimer.stop();
            root.refreshAnchor();
        } else {
            root.closing = true;
            closeTimer.restart();
        }
    }

    Timer {
        id: closeTimer
        interval: Theme.dur + 20
        onTriggered: root.closing = false
    }

    // La barra puede estar revelándose o la bandeja animando su ancho: se
    // recalcula el ancla mientras el menú está abierto para no quedar torcido.
    Timer {
        interval: 120
        repeat: true
        running: root.opened && root.anchorItem !== null
        onTriggered: root.refreshAnchor()
    }

    visible: opened || closing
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
    // Misma capa y scope que los demás overlays de la shell: queda por encima
    // de las ventanas, fuera del WindowHeap de Overview y sin el deslizamiento
    // de slidingnotifications (scope "utility", no "notification").
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    WlrLayershell.namespace: "utility"

    // El menú raíz captura clics fuera de la tarjeta (sin tapar la franja de
    // la barra, para seguir cambiando de icono); el submenú sólo ocupa su
    // tarjeta para no bloquear el hover del menú padre. La sombra queda fuera
    // de la máscara y no roba eventos.
    mask: Region {
        x: root.parentMenu ? body.x : 0
        y: root.parentMenu ? body.y : 0
        width: root.parentMenu ? body.width : root.screenW
        height: root.parentMenu ? body.height : root.screenH

        Region {
            x: root.parentMenu || root.vertical
                ? (root.vertical && !root.parentMenu && !root.barAtLeft
                    ? root.screenW - Theme.barHeight : 0)
                : 0
            y: root.parentMenu || root.vertical || !root.menusAbove ? 0
                : root.screenH - Theme.barHeight
            width: root.parentMenu
                ? 0 : (root.vertical ? Theme.barHeight : root.screenW)
            height: root.parentMenu
                ? 0 : (root.vertical ? root.screenH : Theme.barHeight)
            intersection: Intersection.Subtract
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.opened
        onActivated: root.close()
    }

    QsMenuOpener {
        id: opener
        menu: root.menuHandle
    }

    Item {
        id: content
        anchors.fill: parent

        opacity: root.opened ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: Theme.dur; easing.type: Easing.OutQuart }
        }

        // Clic fuera de la tarjeta: cierra el menú raíz. La franja de la
        // barra queda fuera de la máscara para seguir cambiando de icono.
        MouseArea {
            anchors.fill: parent
            enabled: !root.parentMenu
            visible: !root.parentMenu
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onPressed: root.close()
        }

        // Cuerpo de la tarjeta; la sombra se dibuja fuera de la máscara.
        Item {
            id: body
            x: root.cardX
            y: root.cardY
            width: root.cardWidth
            height: root.bodyHeight

            readonly property int contentHeight: root.menuContentHeight

            // Evita que un clic en el relleno de la tarjeta llegue al fondo
            // y cierre el menú.
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onPressed: function(mouse) { mouse.accepted = true }
            }

            MultiEffect {
                source: bubble
                anchors.fill: bubble
                blurMax: 24
                shadowEnabled: true
                shadowColor: Theme.shadowColor
                shadowOpacity: 0.20
                shadowBlur: 0.32
                shadowHorizontalOffset: root.vertical
                    ? (root.barAtLeft ? 3 : -3)
                    : 0
                shadowVerticalOffset: root.vertical ? 0 : 3
            }

            // La dibuja el MultiEffect (fondo + sombra); oculta para no
            // duplicar la superficie translúcida del perfil.
            StyledSurface {
                id: bubble
                anchors.fill: parent
                visible: false
                variant: "popup"
                radius: Theme.radius
                showBorder: true
            }

            HoverHandler {
                id: bodyHover
                onHoveredChanged: root.menuHovered = hovered
            }

            Flickable {
                id: flick
                anchors.fill: parent
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentHeight: body.contentHeight
                interactive: contentHeight > height

                Column {
                    id: menuColumn
                    x: 0
                    y: 6
                    width: flick.width

                    Repeater {
                        model: opener.children

                        delegate: Item {
                            id: entry
                            required property var modelData

                            readonly property bool separator: modelData ? modelData.isSeparator : false
                            readonly property bool entryEnabled: modelData ? modelData.enabled : false
                            readonly property bool hasChildren: modelData ? modelData.hasChildren : false
                            width: menuColumn.width
                            height: separator ? 6 : 40

                            // Sin líneas divisorias: el espaciado ya separa
                            // los grupos y evita el trazo que cruzaba el menú.
                            Rectangle {
                                visible: false
                                height: 1
                                color: Theme.m3OutlineVariant
                            }

                            StyledSurface {
                                id: hoverPill
                                visible: !entry.separator
                                anchors.fill: parent
                                anchors.margins: 4
                                variant: "focus"
                                radius: 8
                                showBorder: false
                                opacity: hover.hovered && entry.entryEnabled
                                    ? 1 : 0

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: Theme.durFast
                                        easing.type: Easing.OutQuart
                                    }
                                }
                            }

                            RowLayout {
                                visible: !entry.separator
                                anchors.fill: parent
                                anchors {
                                    leftMargin: 14
                                    rightMargin: 12
                                }
                                spacing: 10

                                IconImage {
                                    visible: entry.modelData && entry.modelData.icon !== ""
                                    implicitSize: 16
                                    Layout.preferredWidth: 16
                                    Layout.preferredHeight: 16
                                    source: entry.modelData ? entry.modelData.icon : ""
                                    opacity: entry.entryEnabled ? 1 : 0.5
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: entry.modelData ? entry.modelData.text : ""
                                    color: entry.entryEnabled
                                        ? (hover.hovered
                                            ? hoverPill.itemColor
                                            : Theme.m3OnSurface)
                                        : Theme.m3OnSurfaceVariant
                                    opacity: entry.entryEnabled ? 1 : 0.5
                                    font.family: Theme.fontUI
                                    font.pixelSize: Theme.fontPx
                                    font.weight: Font.Medium
                                    elide: Text.ElideRight
                                    verticalAlignment: Text.AlignVCenter
                                }

                                Text {
                                    visible: entry.hasChildren
                                        && entry.modelData
                                        && entry.modelData.text !== ""
                                    text: "›"
                                    color: Theme.m3OnSurfaceVariant
                                    font.family: Theme.fontUI
                                    font.pixelSize: 17
                                    Layout.preferredWidth: 12
                                    horizontalAlignment: Text.AlignRight
                                    verticalAlignment: Text.AlignVCenter
                                }
                            }

                            HoverHandler {
                                id: hover
                                enabled: !entry.separator && entry.entryEnabled
                                cursorShape: entry.entryEnabled
                                    ? Qt.PointingHandCursor
                                    : Qt.ArrowCursor
                            }

                            MouseArea {
                                anchors.fill: parent
                                enabled: !entry.separator && entry.entryEnabled
                                acceptedButtons: Qt.LeftButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (entry.hasChildren) {
                                        root.submenuRequested(entry.modelData, entry);
                                    } else {
                                        root.activateEntry(entry.modelData);
                                    }
                                }
                            }

                            Timer {
                                id: hoverTimer
                                interval: 160
                                onTriggered: {
                                    if (hover.hovered && entry.hasChildren)
                                        root.submenuRequested(entry.modelData, entry);
                                }
                            }

                            Connections {
                                target: hover
                                function onHoveredChanged() {
                                    if (!hover.hovered) {
                                        hoverTimer.stop();
                                        return;
                                    }

                                    // Al entrar en otra fila, el submenú anterior
                                    // debe desaparecer; si la fila es la dueña,
                                    // se deja abierto.
                                    if (root.childMenu
                                            && root.childMenu.anchorItem !== entry)
                                        root.childMenu.close();

                                    if (entry.hasChildren && entry.entryEnabled
                                            && (!root.childMenu
                                                || root.childMenu.anchorItem !== entry))
                                        hoverTimer.restart();
                                    else
                                        hoverTimer.stop();
                                }
                            }

                        }
                    }
                }
            }
        }
    }
}
