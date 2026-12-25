import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import "../../theme"
import "../icons"
import "DockRecolor.js" as DockRecolor
import "../../theme/TouchGestures.js" as TouchGestures

Item {
    id: root

    property var app: ({})
    property int instanceCount: 0
    property bool focused: false
    // El recolor de iconos se puede apagar desde Barra y dock; apagado deja
    // el icono original intacto (sin shader de paleta, ajustes ni halo). La
    // fuerza (0.2..1.0) mezcla la proyección con el icono original para que
    // el slider module el tinte sin volverlo imperceptible.
    property bool recolorEnabled: true
    property real recolorStrength: 1.0
    // Borde de la pantalla donde vive el dock: "bottom", "top", "left" o
    // "right". Coloca el punto de app abierta del lado exterior del icono,
    // hacia el filo del cristal.
    property string placement: "bottom"

    readonly property bool atTop: placement === "top"
    readonly property bool atLeft: placement === "left"
    readonly property bool atRight: placement === "right"
    readonly property bool side: atLeft || atRight

    signal activated(bool newInstance)
    signal menuRequested(var anchorItem)
    signal swipeRequested(string direction)

    readonly property bool running: root.instanceCount > 0
    // Estado visual de pulsación para dar respuesta al dedo en táctil,
    // donde no hay hover real.
    property bool touchPressed: false
    property bool longPressHandled: false
    // Arrastre para reordenar las apps ancladas del dock.
    property bool dragEnabled: true
    property bool swipeEnabled: false
    property bool dragCandidate: false
    property bool dragging: false
    property real dragDeltaX: 0
    property real dragDeltaY: 0
    property real dragPressX: 0
    property real dragPressY: 0

    signal dragStarted
    signal dragMoved(real sceneX, real sceneY)
    signal dragFinished(real sceneX, real sceneY, bool canceled)
    readonly property bool highlighted: hover.hovered || root.touchPressed
    readonly property color restingIconColor: hover.hovered ? Theme.iconTintHover : Theme.iconTintMuted
    // Tinta semántica histórica del dock (se conserva como contrato de tema).
    readonly property color iconColor: root.running ? (Theme.lightSurface ? Theme.iconTint : Theme.m3Primary) : root.restingIconColor
    // Estado que consume el algoritmo de recolor. La pulsación manda sobre el
    // hover para que el feedback táctil sea inmediato; después hover, foco de
    // ventana activa, app abierta y reposo.
    readonly property string iconState: root.touchPressed ? "pressed" : (hover.hovered ? "hovered" : (root.focused ? "focused" : (root.running ? "running" : "idle")))
    // Tokens del tema que usa DockRecolor.js. Se pasan como objeto para que
    // el plan se recalcule solo al cambiar de estilo (Perla/Ghost/OLED/...).
    readonly property var recolorTheme: ({
            surface: Theme.surface,
            surfaceContainer: Theme.surface,
            surfaceContainerHigh: Theme.chip,
            surfaceContainerHighest: Theme.chipHover,
            primary: Theme.m3Primary,
            onSurface: Theme.m3OnSurface,
            onPrimary: Theme.m3OnPrimary,
            iconTint: Theme.iconTint,
            iconTintMuted: Theme.iconTintMuted,
            iconTintHover: Theme.iconTintHover,
            glowColor: Theme.glowColor,
            lightSurface: Theme.lightSurface
        })
    // Plan reactivo (mezcla de paleta + ajustes + halo) generado por lógica
    // pura y testeable en modules/dock/DockRecolor.js. El color lo aplica
    // DockTint con la paleta real de Theme; aquí sólo se decide cuánto teñir
    // y cómo iluminar cada estado.
    readonly property var recolorPlan: DockRecolor.plan(root.iconState, root.recolorTheme, root.recolorEnabled, root.recolorStrength)
    readonly property color dotColor: root.focused ? Theme.m3Primary : Theme.textDim
    // Primero los candidatos de la entrada de .desktop (si llegan ya
    // preparados), después el Icon= de la app y, si es un pin antiguo sin
    // iconCandidates, su entryId y alias. El orden importa: el icono exacto
    // del .desktop manda sobre cualquier nombre genérico.
    readonly property var iconCandidates: collectIconCandidates()

    function collectIconCandidates() {
        const raw = [];
        if (root.app && Array.isArray(root.app.iconCandidates)) {
            for (let i = 0; i < root.app.iconCandidates.length; ++i)
                raw.push(root.app.iconCandidates[i]);
        }
        if (root.app) {
            raw.push(root.app.icon);
            if (!root.app.iconCandidates) {
                raw.push(String(root.app.entryId || "").replace(/\.desktop$/, ""));
                const matches = root.app.matches || [];
                for (let i = 0; i < matches.length; ++i)
                    raw.push(matches[i]);
            }
        }
        const result = [];
        for (let i = 0; i < raw.length; ++i) {
            if (raw[i] === undefined || raw[i] === null)
                continue;
            const text = String(raw[i]).trim();
            if (text.length === 0 || result.indexOf(text) !== -1)
                continue;
            result.push(text);
        }
        return result;
    }

    // La resolución es síncrona por candidatos directos: el icono correcto
    // está disponible en el primer fotograma, sin esperar a un índice
    // asíncrono ni mostrar primero el icono circular de Tela.
    readonly property string iconSource: iconSourceFromCandidates()

    // Prueba cada candidato de icono en orden: el de la entrada de .desktop,
    // el appId tal cual (los nombres de tema distinguen mayúsculas) y, por
    // último, el icono genérico.
    function iconSourceFromCandidates() {
        // appIcon prefiere los temas rectangulares (Papirus, Breeze,
        // Adwaita, hicolor/Flatpak) para que el dock no muestre los círculos
        // de Tela.
        for (let i = 0; i < root.iconCandidates.length; ++i) {
            const found = IconResolver.appIcon(String(root.iconCandidates[i] || ""));
            if (found.length > 0)
                return found;
        }
        return IconResolver.appIcon("application-x-executable");
    }

    implicitWidth: 44
    implicitHeight: 44
    // Contenedor del icono: la Image pide 128 px de fuente para que los SVG
    // no se rastericen a 29 px y se vean pixelados con escala; DockTint
    // aplica la proyección a la paleta y el MultiEffect de alrededor sólo
    // ajusta brillo/contraste/saturación y dibuja el halo de foco/hover.
    Item {
        id: appIcon
        anchors.centerIn: parent
        width: 29
        height: 29
        // Icono de la app un 20 % mayor: 24 × 1.2 = 28.8 → 29 px. El
        // contenedor táctil sigue siendo de 44×44.
        transformOrigin: Item.Center
        scale: root.highlighted ? 1.07 : 1.0
        transform: Translate {
            y: root.highlighted ? -1 : 0
            Behavior on y {
                NumberAnimation {
                    duration: Theme.durFast
                    easing.type: Easing.OutQuart
                }
            }
        }

        Image {
            id: appIconImage
            anchors.fill: parent
            fillMode: Image.PreserveAspectFit
            source: root.iconSource
            sourceSize.width: 128
            sourceSize.height: 128
            smooth: true
            mipmap: true
            // Carga local síncrona: el icono ya está listo en el primer
            // fotograma en vez de aparecer en dos tandas.
            asynchronous: false
            visible: root.iconSource !== ""
        }

        // Capa del icono tintado. DockTint (proyección a la paleta de Theme,
        // adaptación de AmBXST GPL-3.0) sustituye al antiguo tinte plano y
        // conserva la identidad del icono; el MultiEffect envuelve el
        // resultado para ajustes finos y el halo (shadow) centrado de
        // running/focused/hovered/pressed. Apagado el recolor la capa se
        // oculta y la Image original queda intacta, sin instanciar shader.
        Item {
            id: tintedIcon
            anchors.fill: parent
            visible: root.recolorEnabled

            DockTint {
                id: appTint
                anchors.fill: parent
                sourceItem: appIconImage
                active: root.recolorEnabled
                intensity: root.recolorPlan.paletteMix
                sharpness: 20.0
            }

            layer.enabled: true
            layer.smooth: true
            layer.effect: MultiEffect {
                brightness: root.recolorPlan.brightness
                contrast: root.recolorPlan.contrast
                saturation: root.recolorPlan.saturation
                shadowEnabled: root.recolorPlan.haloOpacity > 0.01
                shadowColor: root.recolorPlan.haloColor
                shadowBlur: root.recolorPlan.haloBlur
                shadowOpacity: root.recolorPlan.haloOpacity
                shadowHorizontalOffset: 0
                shadowVerticalOffset: 0

                Behavior on brightness {
                    NumberAnimation {
                        duration: Theme.durFast
                        easing.type: Easing.OutQuart
                    }
                }
                Behavior on contrast {
                    NumberAnimation {
                        duration: Theme.durFast
                        easing.type: Easing.OutQuart
                    }
                }
                Behavior on saturation {
                    NumberAnimation {
                        duration: Theme.durFast
                        easing.type: Easing.OutQuart
                    }
                }
                Behavior on shadowColor {
                    ColorAnimation {
                        duration: Theme.durFast
                        easing.type: Easing.OutQuart
                    }
                }
                Behavior on shadowOpacity {
                    NumberAnimation {
                        duration: Theme.durFast
                        easing.type: Easing.OutQuart
                    }
                }
                Behavior on shadowBlur {
                    NumberAnimation {
                        duration: Theme.durFast
                        easing.type: Easing.OutQuart
                    }
                }
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: Theme.durFast
                easing.type: Easing.OutQuart
            }
        }
    }

    // Feedback de arrastre: el icono sigue al dedo/ratón y se eleva un poco.
    transform: Translate {
        x: root.dragDeltaX
        y: root.dragDeltaY
    }
    z: root.dragging ? 20 : 0
    opacity: root.dragging ? 0.86 : 1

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
            easing.type: Easing.OutQuart
        }
        PauseAnimation {
            duration: 240
        }
    }

    NumberAnimation {
        id: resetTilt
        target: appIcon
        property: "rotation"
        to: 0
        duration: 120
        easing.type: Easing.OutQuart
    }

    // Indicador de app abierta: punto del lado exterior, sin cápsula de
    // fondo. Bajo el icono con el dock abajo, sobre él si está arriba, y a
    // la izquierda o derecha según el borde lateral.
    Rectangle {
        id: runningDot
        visible: root.running
        x: root.side ? (root.atRight ? parent.width - width : 0) : Math.round((parent.width - width) / 2)
        y: root.side ? Math.round((parent.height - height) / 2) : (root.atTop ? 0 : parent.height - height)
        width: 4
        height: 4
        radius: width / 2
        color: root.dotColor
        opacity: root.focused ? 1.0 : 0.65

        Behavior on color {
            ColorAnimation {
                duration: Theme.durFast
                easing.type: Easing.OutQuart
            }
        }

        Behavior on opacity {
            NumberAnimation {
                duration: Theme.durFast
                easing.type: Easing.OutQuart
            }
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
            color: Theme.m3OnPrimary
            font.family: Theme.fontUI
            font.pixelSize: 9
            font.weight: Font.Bold
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: root.dragging ? Qt.ClosedHandCursor : Qt.PointingHandCursor

        function scenePoint(mouse) {
            return root.mapToItem(null, mouse.x, mouse.y);
        }

        onPressed: function(mouse) {
            root.touchPressed = true;
            root.longPressHandled = false;
            root.dragging = false;
            root.dragDeltaX = 0;
            root.dragDeltaY = 0;
            root.dragCandidate = root.dragEnabled
                && mouse.button === Qt.LeftButton && root.app && root.app.pinned === true;
            const point = scenePoint(mouse);
            root.dragPressX = point.x;
            root.dragPressY = point.y;
        }
        onPositionChanged: function(mouse) {
            if (!pressed || !root.dragCandidate)
                return;
            const point = scenePoint(mouse);
            const dx = point.x - root.dragPressX;
            const dy = point.y - root.dragPressY;
            if (!root.dragging && (Math.abs(dx) > 8 || Math.abs(dy) > 8)) {
                root.dragging = true;
                root.longPressHandled = true;
                root.dragStarted();
            }
            if (!root.dragging)
                return;
            root.dragDeltaX = dx;
            root.dragDeltaY = dy;
            root.dragMoved(point.x, point.y);
        }
        onReleased: function(mouse) {
            root.touchPressed = false;
            const point = scenePoint(mouse);
            if (!root.dragging && root.swipeEnabled
                    && mouse.button === Qt.LeftButton) {
                const dir = TouchGestures.direction(root.dragPressX,
                    root.dragPressY, point.x, point.y,
                    Theme.touchSwipeThreshold);
                if (dir) {
                    root.longPressHandled = true;
                    root.dragCandidate = false;
                    root.swipeRequested(dir);
                    return;
                }
            }
            if (root.dragging) {
                root.dragging = false;
                root.dragDeltaX = 0;
                root.dragDeltaY = 0;
                root.dragCandidate = false;
                root.longPressHandled = true;
                root.dragFinished(point.x, point.y, false);
            }
            root.dragCandidate = false;
        }
        onCanceled: {
            root.touchPressed = false;
            if (root.dragging) {
                root.dragging = false;
                root.dragDeltaX = 0;
                root.dragDeltaY = 0;
                root.dragFinished(0, 0, true);
            }
            root.dragCandidate = false;
            root.longPressHandled = false;
        }
        // Pulsación larga = clic derecho en táctil: abre el menú de la app
        // (anclar, desanclar, nueva ventana).
        onPressAndHold: {
            if (root.dragging)
                return;
            root.longPressHandled = true;
            root.menuRequested(root);
        }
        onClicked: function(mouse) {
            if (root.longPressHandled) {
                root.longPressHandled = false;
                return;
            }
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
            } else {
                hoverWobble.stop();
                resetTilt.start();
            }
        }
    }
}
