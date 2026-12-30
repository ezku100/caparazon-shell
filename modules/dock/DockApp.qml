import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../icons"

Item {
    id: root

    property var app: ({})
    property int instanceCount: 0
    property bool focused: false
    // Borde de la pantalla donde vive el dock: "bottom", "top", "left" o
    // "right". Coloca el punto de app abierta del lado exterior del icono,
    // hacia el filo del cristal.
    property string placement: "bottom"
    // Tamaño del icono: la tira de la Barra dock lo encoge con la celda
    // (36 -> 24, 32 -> 22, 28 -> 20) antes de esconder apps.
    property int iconSize: 24

    readonly property bool atTop: placement === "top"
    readonly property bool atLeft: placement === "left"
    readonly property bool atRight: placement === "right"
    readonly property bool side: atLeft || atRight

    signal activated(bool newInstance)
    signal menuRequested(var anchorItem)

    readonly property bool running: root.instanceCount > 0
    readonly property color iconColor: root.running
        ? (Theme.lightSurface ? Theme.iconTint : Theme.m3Primary)
        : (hover.hovered ? Theme.iconTintHover : Theme.iconTintMuted)
    readonly property color dotColor: root.focused
        ? Theme.m3Primary
        : Theme.textDim
readonly property var iconCandidates: root.app.iconCandidates
    ? root.app.iconCandidates
    : [root.app.icon]

readonly property string iconSource: iconSourceFromCandidates()

// Prueba cada candidato de icono en orden: el de la entrada de .desktop,
// el appId tal cual (los nombres de tema distinguen mayúsculas) y, por
// último, el icono genérico.
function iconSourceFromCandidates() {
    for (let i = 0; i < root.iconCandidates.length; ++i) {
        const found = IconResolver.resolved(String(root.iconCandidates[i] || ""));
        if (found.length > 0)
            return found;
    }
    return IconResolver.source("application-x-executable", "");
}

    implicitWidth: 44
    implicitHeight: 44
    IconImage {
        id: appIcon
        anchors.centerIn: parent
        implicitSize: root.iconSize
        transformOrigin: Item.Center
        scale: hover.hovered ? 1.07 : 1.0
        transform: Translate {
            y: hover.hovered ? -1 : 0
            Behavior on y {
                NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
            }
        }
        source: root.iconSource

        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: ShellLayout.dockIconTint ? 1.0 : 0.0
            colorizationColor: root.iconColor
            shadowEnabled: hover.hovered || shadowOpacity > 0.01
            shadowColor: Theme.glowColor
            shadowBlur: 0.55
            shadowOpacity: hover.hovered ? 0.80 : 0.0
            shadowHorizontalOffset: 0
            shadowVerticalOffset: 0

            Behavior on shadowOpacity {
                NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
            }
        }

        Behavior on scale {
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }
    }

    SequentialAnimation {
        id: hoverWobble
        loops: Animation.Infinite

        NumberAnimation {
            target: appIcon
            property: "rotation"
            to: 12
            duration: 90
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: appIcon
            property: "rotation"
            to: -9
            duration: 95
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: appIcon
            property: "rotation"
            to: 6
            duration: 85
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: appIcon
            property: "rotation"
            to: -3
            duration: 75
            easing.type: Easing.InOutQuad
        }
        NumberAnimation {
            target: appIcon
            property: "rotation"
            to: 0
            duration: 85
            easing.type: Easing.OutCubic
        }
        PauseAnimation { duration: 240 }
    }

    NumberAnimation {
        id: resetTilt
        target: appIcon
        property: "rotation"
        to: 0
        duration: 120
        easing.type: Easing.OutCubic
    }

    // Indicador de app abierta: punto del lado exterior, sin cápsula de
    // fondo. Bajo el icono con el dock abajo, sobre él si está arriba, y a
    // la izquierda o derecha según el borde lateral.
    Rectangle {
        id: runningDot
        visible: root.running
        x: root.side
            ? (root.atRight ? parent.width - width : 0)
            : Math.round((parent.width - width) / 2)
        y: root.side
            ? Math.round((parent.height - height) / 2)
            : (root.atTop ? 0 : parent.height - height)
        width: 4
        height: 4
        radius: ShellLayout.retroRadius(width / 2)
        color: root.dotColor
        opacity: root.focused ? 1.0 : 0.65

        Behavior on color {
            ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }

        Behavior on opacity {
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }
    }

    Rectangle {
        visible: root.instanceCount > 1
        anchors {
            right: parent.right
            top: parent.top
            rightMargin: -3
            // El contador se apoya en la esquina del icono, pero sin salirse
            // por arriba: el recorte del cristal lo partía por la mitad.
            topMargin: 3
        }
        width: 17
        height: 17
        radius: ShellLayout.retroRadius(width / 2)
        color: Theme.m3Primary
        border.width: 2
        border.color: Theme.surface

        Text {
            anchors.centerIn: parent
            text: root.instanceCount > 9 ? "9+" : String(root.instanceCount)
            color: Theme.m3Surface
            font.family: Theme.fontUI
            font.pixelSize: 9
            font.weight: Font.Bold
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: function(mouse) {
            root.hideTip();
            if (mouse.button === Qt.RightButton) {
                root.menuRequested(root);
                return;
            }
            root.activated(mouse.button === Qt.MiddleButton);
        }
    }

    HoverHandler {
        id: hover
        cursorShape: Qt.PointingHandCursor

        onHoveredChanged: {
            if (hovered) {
                resetTilt.stop();
                hoverWobble.restart();
                if (root.tipText !== "")
                    tipTimer.restart();
            } else {
                hoverWobble.stop();
                resetTilt.start();
                root.hideTip();
            }
        }
    }

    // Nombre de la app al pasar el puntero, igual que los iconitos
    // extra: mismo estilo, mismo aire y mismo retraso ligero.
    readonly property string tipText: root.app && root.app.name
        ? String(root.app.name) : ""
    property bool tipVisible: false

    function hideTip() {
        tipTimer.stop();
        root.tipVisible = false;
    }

    Timer {
        id: tipTimer
        interval: 900
        onTriggered: {
            if (hover.hovered && root.tipText !== "")
                root.tipVisible = true;
        }
    }

    Loader {
        active: root.tipVisible && root.tipText !== ""
        sourceComponent: PopupWindow {
            id: tipPopup

            readonly property int bleed: 14
            readonly property int gap: 16
            readonly property int anchorInset: bleed - gap
            readonly property int sideAlignInset: bleed - 6

            visible: true
            color: "transparent"
            grabFocus: false
            anchor.item: root
            anchor.edges: root.atTop
                ? Edges.Top
                : root.side
                    ? (root.atLeft
                        ? (Edges.Left | Edges.Top)
                        : (Edges.Right | Edges.Top))
                    : Edges.Bottom
            anchor.gravity: root.atTop
                ? Edges.Bottom
                : root.side
                    ? (root.atLeft
                        ? (Edges.Right | Edges.Bottom)
                        : (Edges.Left | Edges.Bottom))
                    : Edges.Top
            anchor.adjustment: root.side
                ? PopupAdjustment.SlideY
                : PopupAdjustment.SlideX
            anchor.rect.x: (root.side
                ? (root.atLeft
                    ? root.width - tipPopup.anchorInset
                    : tipPopup.anchorInset)
                : root.width / 2)
                - ShellLayout.popupAnchorOffsetX(screen)
            anchor.rect.y: (root.side
                ? -tipPopup.sideAlignInset
                : (root.atTop
                    ? root.height - tipPopup.anchorInset
                    : tipPopup.anchorInset))
                - ShellLayout.popupAnchorOffsetY(screen)
            anchor.rect.width: 1
            anchor.rect.height: 1
            implicitWidth: tipTextItem.implicitWidth + 28 + bleed * 2
            implicitHeight: 30 + bleed * 2
            mask: Region { item: tipBody }

            Item {
                id: tipBody
                x: tipPopup.bleed
                y: tipPopup.bleed
                width: tipTextItem.implicitWidth + 28
                height: 30

                GlassCard {
                    anchors.fill: parent
                    radius: ShellLayout.retroRadius(10)
                    fill: Theme.surface
                }
                Text {
                    id: tipTextItem
                    anchors.centerIn: parent
                    text: root.tipText
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 12
                }
            }
        }
    }
}
