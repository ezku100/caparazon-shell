import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../components"
import "../../theme"

// Un icono de la bandeja del sistema, con su menú y su submenú.
//
// Vive en dos sitios: en línea dentro de la cápsula de la bandeja y en la
// burbuja que se abre hacia el interior cuando la Barra dock vertical no
// tiene alto para desplegar la columna (`inPopup`). La lógica de hover,
// clic y menús es la misma; sólo cambia el tamaño de la celda y que en la
// burbuja el plegado en línea no lo apaga.
HoverChip {
    id: root

    required property var modelData
    required property int index

    property int itemCount: 1
    property bool collapsed: false
    property bool inPopup: false
    property int cellSize: 26
    property int popupColumns: 1
    // En la burbuja, el menú de la app tiene que salir después del borde
    // de la burbuja, no encima de la cuadrícula: se suma lo que queda de
    // cuadrícula desde este icono hasta el borde interior, más 6 px de
    // aire, menos el bleed de sombra del propio menú.
    readonly property int menuSideOffset: !root.inPopup ? 6
        : ((root.barAtLeft
            ? root.popupColumns - 1 - (root.index % root.popupColumns)
            : root.index % root.popupColumns) * (root.cellSize + 2) - 2)
    property var trayMenuState: null
    property bool menusAbove: false
    property bool vertical: false
    property bool barAtLeft: false
    property int barThickness: Theme.barHeight
    // Mismo plazo que el plegado de la cápsula en Tray.qml.
    property int foldDuration: 260

    // El usuario ya eligió algo (activó la app o una entrada del menú):
    // la burbuja puede cerrarse.
    signal chosen()

    // Algunos AppIndicator de Flatpak publican el IconName como una ruta
    // absoluta (/usr/share/icons/...). Esa ruta no existe fuera del sandbox;
    // se usa el nombre del icono para que lo resuelva el tema del host.
    function normalizeIcon(source) {
        const prefix = "image://icon/";
        if (!source || source.indexOf(prefix) !== 0)
            return source;
        let rest = source.substring(prefix.length);
        let query = "";
        const q = rest.indexOf("?");
        if (q >= 0) {
            query = rest.substring(q);
            rest = rest.substring(0, q);
        }
        let decoded = rest;
        try {
            decoded = decodeURIComponent(rest);
        } catch (e) {
            return source;
        }
        if (decoded.charAt(0) !== "/")
            return source;
        let name = decoded.split("/").pop();
        name = name.replace(/\.(png|svg|webp)$/i, "");
        name = name.replace(/\.tray-(idle|recording|paused)$/i, "");
        return prefix + name + query;
    }

    implicitWidth: root.cellSize
    implicitHeight: root.cellSize
    // Siguen reservando su sitio para que la fila no salte; se
    // funden y encogen, de derecha a izquierda. Al terminar el
    // fundido desaparecen del todo (visible false): la fila deja de
    // desbordarse sobre los anillos y robarles el hover.
    enabled: root.inPopup || !root.collapsed
    visible: root.inPopup || !root.collapsed || opacity > 0.01
    opacity: root.inPopup || !root.collapsed ? 1 : 0
    scale: root.inPopup || !root.collapsed ? 1 : 0.7

    Behavior on opacity {
        NumberAnimation {
            // Sin `delay` en Qt Quick: el escalón va en la
            // duración, así el último icono de la fila se va antes.
            duration: Math.min(root.foldDuration - 20,
                root.foldDuration - 140
                + (root.itemCount - 1 - root.index) * 22)
            easing.type: Easing.OutCubic
        }
    }

    Behavior on scale {
        NumberAnimation {
            // Sin `delay` en Qt Quick: el escalón va en la
            // duración, así el último icono de la fila se va antes.
            duration: Math.min(root.foldDuration - 20,
                root.foldDuration - 140
                + (root.itemCount - 1 - root.index) * 22)
            easing.type: Easing.OutCubic
        }
    }
    // La cápsula ya es el fondo del grupo; el hover no debe pintar
    // otro bloque encima del icono seleccionado.
    color: "transparent"

    // SystemTrayItem.icon ya es una URL usable por Image
    // (image://qspixmap/... para pixmaps, image://icon/... para temas).
    IconImage {
        id: trayIcon
        anchors.centerIn: parent
        implicitSize: root.inPopup ? 20 : 16
        transformOrigin: Item.Center
        source: root.normalizeIcon(root.modelData.icon)
        scale: trayHover.hovered ? 1.08 : 1.0

        Behavior on scale {
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }

        // El tinte de la barra manda sobre las apps de la bandeja.
        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: ShellLayout.barIconTint ? 1.0 : 0.0
            colorizationColor: Theme.iconTint
        }
    }

    SequentialAnimation {
        id: trayWobble
        loops: 1

        NumberAnimation {
            target: trayIcon
            property: "rotation"
            to: 12
            duration: 90
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: trayIcon
            property: "rotation"
            to: -9
            duration: 95
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: trayIcon
            property: "rotation"
            to: 6
            duration: 85
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: trayIcon
            property: "rotation"
            to: -3
            duration: 75
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: trayIcon
            property: "rotation"
            to: 0
            duration: 85
            easing.type: Easing.OutCubic
        }
        PauseAnimation { duration: 240 }
    }

    NumberAnimation {
        id: trayResetTilt
        target: trayIcon
        property: "rotation"
        to: 0
        duration: 120
        easing.type: Easing.OutCubic
    }

    // Mismo retardo que el tooltip de recursos. El cierre espera un
    // poco para que el puntero pueda pasar del icono a la burbuja.
    Timer {
        id: hoverOpenTimer
        interval: 350
        repeat: false
        onTriggered: {
            if ((root.collapsed && !root.inPopup) || !trayHover.hovered
                    || !root.modelData || !root.modelData.hasMenu)
                return;
            const active = root.trayMenuState
                ? root.trayMenuState.active
                : null;
            if (active && active !== trayMenu
                    && typeof active.close === "function")
                active.close();
            if (!trayMenu.opened)
                trayMenu.open();
        }
    }

    Timer {
        id: hoverCloseTimer
        interval: 250
        repeat: false
        onTriggered: {
            if (trayHover.hovered || trayMenu.menuHovered
                    || submenu.menuHovered)
                return;
            if (trayMenu.opened)
                trayMenu.close();
        }
    }

    HoverHandler {
        id: trayHover

        onHoveredChanged: {
            if (hovered) {
                hoverCloseTimer.stop();
                trayResetTilt.stop();
                trayWobble.restart();
                if (root.modelData && root.modelData.hasMenu)
                    hoverOpenTimer.restart();
            } else {
                hoverOpenTimer.stop();
                trayWobble.stop();
                trayResetTilt.start();
                if (trayMenu.opened)
                    hoverCloseTimer.restart();
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        property bool menuWasOpenOnPress: false

        onPressed: menuWasOpenOnPress = trayMenu.opened

        function toggleMenu() {
            if (trayMenu.opened)
                trayMenu.close();
            else
                trayMenu.open();
        }

        onClicked: function (mouse) {
            if (root.collapsed && !root.inPopup)
                return;

            const tray = root.modelData;

            // Si el menú ya estaba abierto al pulsar, este clic debe
            // cerrarlo, no reabrirlo. Especialmente cuando el popup
            // perdió el foco al pulsar y ya se cerró solo.
            if (menuWasOpenOnPress) {
                menuWasOpenOnPress = false;
                if (trayMenu.opened)
                    trayMenu.close();
                return;
            }

            if (mouse.button === Qt.MiddleButton) {
                tray.secondaryActivate();
                root.chosen();
                return;
            }
            if (mouse.button === Qt.LeftButton && !tray.onlyMenu) {
                tray.activate();
                root.chosen();
                return;
            }
            if (tray.hasMenu) {
                toggleMenu();
                return;
            }
            tray.secondaryActivate();
            root.chosen();
        }

        onWheel: function (wheel) {
            root.modelData.scroll(wheel.angleDelta.y, false);
        }
    }

    TrayMenu {
        id: trayMenu
        menuHandle: root.modelData.menu
        anchorItem: root
        menuState: root.trayMenuState
        menusAbove: root.menusAbove
        vertical: root.vertical
        barAtLeft: root.barAtLeft
        anchorEdge: root.menusAbove ? Edges.Bottom : Edges.Top
        anchorGravity: root.menusAbove ? Edges.Top : Edges.Bottom
        // En la burbuja el icono ya no vive dentro de la barra:
        // el menú se ancla al icono, no al borde de la barra.
        anchorAtBarEdge: !root.inPopup
        anchorSideOffset: root.menuSideOffset
        barThickness: root.barThickness

        onActivated: root.chosen()

        onSubmenuRequested: function (handle, anchor) {
            if (!handle)
                return;
            // El hover puede pedir el mismo submenú varias veces al
            // entrar/salir de la fila. No volver a abrirlo ni a
            // pedir layout otra vez: eso provocaba el parpadeo y
            // la carga lenta ocasional.
            if (submenu.opened) {
                if (submenu.menuHandle === handle)
                    return;
                // Otro submenú distinto: cerrar antes de cambiar el
                // handle evita que QsMenuOpener se quede con el
                // layout anterior mientras el popup sigue visible.
                submenu.close();
            }
            submenu.menuHandle = handle;
            submenu.anchorItem = anchor;
            trayMenu.openChild(submenu);
            // openChild() ya manda sendOpened(). Quickshell 0.3.2
            // no carga los hijos de un DBusMenuItem al abrir un
            // QsMenuOpener; forzamos el layout una vez y otra en el
            // siguiente ciclo para cuando el backend responde tarde.
            if (typeof handle.updateLayout === "function") {
                handle.updateLayout();
                Qt.callLater(function () {
                    if (submenu.opened && submenu.menuHandle === handle)
                        handle.updateLayout();
                });
            }
        }
    }

    // Un nivel de submenú (suficiente para Steam: Juegos → juego).
    // Se abre a la izquierda porque la bandeja vive a la derecha.
    TrayMenu {
        id: submenu
        menuHandle: null
        anchorItem: root
        parentMenu: trayMenu
        centerAnchor: false
        grabFocus: false
        vertical: root.vertical
        barAtLeft: root.barAtLeft
        // Se abre a la izquierda y alineado con la fila que lo invoca.
        anchorEdge: Edges.Left | Edges.Top
        anchorGravity: Edges.Left | Edges.Bottom
        anchorAdjustment: PopupAdjustment.SlideY

        onActivated: {
            trayMenu.close();
            root.chosen();
        }
    }

    Connections {
        target: trayMenu
        function onMenuHoveredChanged() {
            if (trayMenu.menuHovered) {
                hoverCloseTimer.stop();
            } else if (!trayHover.hovered) {
                hoverCloseTimer.restart();
            }
        }
    }

    Connections {
        target: submenu
        function onMenuHoveredChanged() {
            if (submenu.menuHovered) {
                hoverCloseTimer.stop();
            } else if (!trayHover.hovered && !trayMenu.menuHovered) {
                hoverCloseTimer.restart();
            }
        }
    }
}
