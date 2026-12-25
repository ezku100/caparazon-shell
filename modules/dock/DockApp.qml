import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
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
    // Reordenamiento de apps ancladas: índice actual, total de ancladas y
    // desplazamiento temporal mientras se arrastra otro icono.
    property int pinnedIndex: -1
    property int pinnedCount: 0
    property int slotShift: 0
    property int slotPitch: 50

    readonly property bool atTop: placement === "top"
    readonly property bool atLeft: placement === "left"
    readonly property bool atRight: placement === "right"
    readonly property bool side: atLeft || atRight
    readonly property bool canReorder: root.pinnedIndex >= 0 && root.pinnedCount > 1

    property bool dragging: false
    property bool wasDragged: false
    property real dragStartAxis: 0
    property real dragOffset: 0

    signal activated(bool newInstance)
    signal menuRequested(var anchorItem)
    signal dragStarted()
    signal dragMoved(int targetIndex)
    signal dragFinished(int fromIndex, int toIndex)
    signal dragCanceled()

    z: root.dragging ? 10 : 0

    transform: Translate {
        x: root.side
            ? 0
            : (root.dragging ? root.dragOffset : root.slotShift * root.slotPitch)
        y: root.side
            ? (root.dragging ? root.dragOffset : root.slotShift * root.slotPitch)
            : 0

        Behavior on x {
            enabled: !root.dragging
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }

        Behavior on y {
            enabled: !root.dragging
            NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
        }
    }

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
        implicitSize: 24
        transformOrigin: Item.Center
        scale: root.dragging ? 1.12 : (hover.hovered ? 1.07 : 1.0)
        transform: Translate {
            y: hover.hovered ? -1 : 0
            Behavior on y {
                NumberAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
            }
        }
        source: root.iconSource

        layer.enabled: true
        layer.effect: MultiEffect {
            colorization: 1.0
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
        radius: width / 2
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
        radius: width / 2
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
        cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        onPressed: function(mouse) {
            root.wasDragged = false;
            if (mouse.button !== Qt.LeftButton || !root.canReorder)
                return;
            const pt = root.mapToItem(root.parent, mouse.x, mouse.y);
            root.dragStartAxis = root.side ? pt.y : pt.x;
            root.dragOffset = 0;
        }
        onPositionChanged: function(mouse) {
            if (!(mouse.buttons & Qt.LeftButton) || !root.canReorder)
                return;
            const pt = root.mapToItem(root.parent, mouse.x, mouse.y);
            const axis = root.side ? pt.y : pt.x;
            const delta = axis - root.dragStartAxis;
            if (!root.dragging && Math.abs(delta) < 8)
                return;
            if (!root.dragging) {
                root.dragging = true;
                hoverWobble.stop();
                resetTilt.start();
                root.dragStarted();
            }
            const minOffset = -root.pinnedIndex * root.slotPitch;
            const maxOffset = (root.pinnedCount - 1 - root.pinnedIndex) * root.slotPitch;
            root.dragOffset = Math.max(minOffset, Math.min(maxOffset, delta));
            const target = Math.max(0, Math.min(root.pinnedCount - 1,
                root.pinnedIndex + Math.round(root.dragOffset / root.slotPitch)));
            root.dragMoved(target);
        }
        onReleased: function(mouse) {
            if (!root.dragging)
                return;
            const target = Math.max(0, Math.min(root.pinnedCount - 1,
                root.pinnedIndex + Math.round(root.dragOffset / root.slotPitch)));
            const from = root.pinnedIndex;
            root.dragging = false;
            root.wasDragged = true;
            root.dragOffset = 0;
            root.dragFinished(from, target);
        }
        onCanceled: {
            if (!root.dragging)
                return;
            root.dragging = false;
            root.wasDragged = false;
            root.dragOffset = 0;
            root.dragCanceled();
        }
        onClicked: function(mouse) {
            if (mouse.button === Qt.RightButton) {
                root.menuRequested(root);
                return;
            }
            if (root.wasDragged) {
                root.wasDragged = false;
                return;
            }
            root.activated(mouse.button === Qt.MiddleButton);
        }
    }

    HoverHandler {
        id: hover
        cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        onHoveredChanged: {
            if (hovered && !root.dragging) {
                resetTilt.stop();
                hoverWobble.restart();
            } else {
                hoverWobble.stop();
                resetTilt.start();
            }
        }
    }
}
