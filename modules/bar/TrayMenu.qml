import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"
import "../../components"

// Menú de bandeja propio: burbuja Material 3 con cola superior.
// QMenu nativo no se puede estilizar, así que dibujamos el menú en QML
// usando QsMenuOpener (datos DBusMenu) y PopupWindow (superficie Wayland).
PopupWindow {
    id: root

    required property var menuHandle
    required property Item anchorItem

    // Menú padre cuando este es un submenú. Permite cerrar toda la cadena.
    property var parentMenu: null
    // Menú raíz: se ancla centrado en el icono. Los submenús anclan a la
    // izquierda y alineados con la fila que los invoca.
    property bool centerAnchor: true
    // La barra está abajo: burbuja por encima del icono y cola hacia abajo.
    property bool menusAbove: false
    // Barra vertical: el menú sale hacia el interior de la pantalla a la
    // altura del icono (derecha si la barra está a la izquierda y viceversa).
    property bool vertical: false
    property bool barAtLeft: false
    // El icono vive dentro de la barra y el menú se ancla a su borde real.
    // En la burbuja de bandeja el icono flota fuera de la barra y el menú
    // se ancla al propio icono.
    property bool anchorAtBarEdge: true
    // Distancia lateral del ancla cuando el icono no vive en la barra
    // (burbuja de bandeja): deja el menú fuera de la burbuja, con aire.
    property int anchorSideOffset: 6
    property int barThickness: Theme.barHeight
    property bool opened: false
    // El puntero está dentro de la burbuja; el icono de la bandeja lo usa
    // para no cerrar el menú al pasar del icono a la burbuja.
    property bool menuHovered: false
    property int menuWidth: 252
    property var menuState: null
    // El menú raíz cuelga hacia abajo; los submenús se abren a la izquierda.
    property int anchorEdge: Edges.Top
    property int anchorGravity: Edges.Bottom
    property int anchorAdjustment: PopupAdjustment.SlideX

    readonly property int bleed: 14
    property var childMenu: null

    readonly property int maxMenuHeight: Math.min(720, (screen ? screen.height : 1080) - 160)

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

    function open() {
        if (opened || !menuHandle)
            return;
        if (!parentMenu)
            FloatingMenus.activate(root);
        if (menuState && typeof menuState.activate === "function")
            menuState.activate(root);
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
        opened = false;
        menuHovered = false;
        FloatingMenus.deactivate(root);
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

    // Menú raíz de la cadena (el que tiene la cola y el icono de la barra).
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

    visible: opened
    color: "transparent"
    // Sin grabFocus, Quickshell crea la ventana como Qt::ToolTip y NO
    // como Qt::Popup. Un Qt::Popup se queda con el puntero y se come los
    // clics de la barra y de los demás iconos; por eso el menú no se
    // cerraba y cambiar de icono requería dos clics.
    grabFocus: false

    anchor.item: anchorItem
    anchor.edges: root.vertical
        ? (root.barAtLeft
            ? (root.centerAnchor ? Edges.Right : (Edges.Right | Edges.Top))
            : (root.centerAnchor ? Edges.Left : (Edges.Left | Edges.Top)))
        : anchorEdge
    anchor.gravity: root.vertical
        ? (root.barAtLeft
            ? (root.centerAnchor ? Edges.Right : (Edges.Right | Edges.Bottom))
            : (root.centerAnchor ? Edges.Left : (Edges.Left | Edges.Bottom)))
        : anchorGravity
    anchor.adjustment: root.vertical ? PopupAdjustment.SlideY : anchorAdjustment

    // El icono mide 26 px y está centrado en la barra de 40 px: su borde
    // inferior queda 7 px por encima del borde real. Anclamos el popup al
    // borde real de la barra, no al del icono.
    readonly property real barBottomInItem: anchorItem
        ? (root.barThickness + anchorItem.height) / 2
        : 0
    // En vertical, borde interior de la barra en coordenadas del icono.
    readonly property real barInnerInItem: anchorItem
        ? (root.barAtLeft
            ? (root.barThickness + anchorItem.width) / 2
            : -(root.barThickness - anchorItem.width) / 2)
        : 0

    // Sin cola: la burbuja flota junto al borde real de la barra (el cuerpo
    // queda inset bleed por la sombra, igual que los globos de los anillos).
    // Menú raíz: punto central en el icono. Submenú: todo el alto del icono.
    anchor.rect.x: (centerAnchor
        ? (root.vertical
            ? (root.anchorAtBarEdge
                ? Math.round(root.barInnerInItem
                    + (root.barAtLeft ? 6 : -6))
                : (anchorItem
                    ? (root.barAtLeft
                        ? anchorItem.width + root.anchorSideOffset
                        : -root.anchorSideOffset)
                    : 0))
            : (anchorItem ? anchorItem.width / 2 : 0))
        : 0) - ShellLayout.popupAnchorOffsetX(root.screen)
    anchor.rect.y: (centerAnchor
        ? (root.vertical
            ? Math.round((anchorItem ? anchorItem.height : 0) / 2)
            : (menusAbove
                ? -(root.barThickness - (anchorItem ? anchorItem.height : 0)) / 2 - 6 + root.bleed
                : barBottomInItem + 6 - root.bleed))
        : 0) - ShellLayout.popupAnchorOffsetY(root.screen)
    anchor.rect.width: centerAnchor ? 1 : (anchorItem ? anchorItem.width : 1)
    anchor.rect.height: centerAnchor ? 1 : (anchorItem ? anchorItem.height : 1)

    implicitWidth: menuWidth + bleed * 2
    implicitHeight: bleed + body.height + bleed

    // El área transparente alrededor de la burbuja no debe capturar clics.
    mask: Region { item: body }

    onClosed: close()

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
            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
        }

        // Cuerpo de la burbuja (la sombra vive en el bleed que lo rodea).
        Item {
            id: body
            x: root.bleed
            y: root.bleed
            width: root.menuWidth

            readonly property int contentHeight: menuColumn.implicitHeight + 12
            height: Math.max(40, Math.min(contentHeight, root.maxMenuHeight))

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

            Rectangle {
                id: bubble
                anchors.fill: parent
                color: "transparent"

                GlassCard {
                    anchors.fill: parent
                    radius: ShellLayout.retroRadius(16)
                    fill: Theme.surface
                }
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

                            Rectangle {
                                id: hoverPill
                                visible: !entry.separator
                                anchors.fill: parent
                                anchors.margins: 4
                                radius: ShellLayout.retroRadius(8)
                                color: hover.hovered && entry.entryEnabled
                                    ? Theme.chipHover
                                    : "transparent"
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
                                        ? Theme.m3OnSurface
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
