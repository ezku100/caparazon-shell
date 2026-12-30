import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../../components"
import "../../theme"
import "../icons"

// Bandeja del sistema (StatusNotifier). Consume los items que ya
// publica el watcher de la sesión (kded6 en Plasma 6).
Item {
    id: root

    property var trayMenuState: null

    // Plegada o desplegada. El estado se recuerda en
    // ~/.config/caparazon/tray.json, así que sobrevive al reinicio.
    property bool collapsed: false
    // La Barra dock pliega la bandeja por falta de sitio sin pisar la
    // preferencia guardada del usuario.
    property bool persistCollapsed: true
    // Plegado automático por falta de espacio: se suma al del usuario.
    property bool layoutCollapsed: false
    property bool userCollapsed: false
    readonly property int itemCount: rep.count

    // Barra dock vertical sin alto para desplegar la columna: el botón de
    // la bandeja abre una burbuja hacia el interior de la pantalla con los
    // iconos en cuadrícula, en vez de quedarse muerto por el plegado que
    // impone el layout. En línea todo sigue igual cuando sí hay sitio.
    readonly property bool popupMode: root.vertical && root.layoutCollapsed
    property bool popupOpened: false
    property bool popupHovered: false

    function closePopup() {
        if (!root.popupOpened)
            return;
        root.popupOpened = false;
        const active = root.trayMenuState ? root.trayMenuState.active : null;
        if (active && typeof active.close === "function")
            active.close();
    }

    function togglePopup() {
        if (root.popupOpened)
            root.closePopup();
        else
            root.popupOpened = true;
    }

    function refreshCollapsed() {
        const next = root.layoutCollapsed || root.userCollapsed;
        if (root.collapsed === next)
            return;
        root.collapsed = next;
    }

    onLayoutCollapsedChanged: {
        root.syncing = true;
        root.refreshCollapsed();
        root.syncing = false;
        // Si el layout vuelve a dar sitio, la columna se despliega en
        // línea y la burbuja sobra.
        if (!root.popupMode)
            root.closePopup();
    }
    // Barra abajo: los menús de bandeja tienen que abrir hacia arriba.
    property bool menusAbove: false
    // Barra vertical: la cápsula se apila en columna y crece hacia arriba.
    property bool vertical: false
    // Barra pegada al borde izquierdo: los menús salen hacia la derecha.
    property bool barAtLeft: false
    property int barThickness: Theme.barHeight
    property bool syncing: false

    readonly property string configDir: Quickshell.env("HOME") + "/.config/caparazon"
    readonly property string configPath: root.configDir + "/tray.json"

    function setCollapsed(value) {
        if (root.layoutCollapsed && !value)
            return;
        root.userCollapsed = value;
        root.refreshCollapsed();
    }

    function save() {
        writer.command = [
            "bash", "-c",
            "printf '%s\\n' \"$1\" > \"$2.tmp\" && mv \"$2.tmp\" \"$2\"",
            "bash",
            "{\"collapsed\":" + (root.collapsed ? "true" : "false") + "}",
            root.configPath
        ];
        writer.running = true;
    }

    onCollapsedChanged: if (!root.syncing && root.persistCollapsed) root.save()

    Process {
        id: ensureFile
        running: true
        command: [
            "bash", "-c",
            "mkdir -p \"$1\"; [ -f \"$2\" ] || printf '%s\\n' '{\"collapsed\":false}' > \"$2\"",
            "bash",
            root.configDir,
            root.configPath
        ]
        onExited: file.reload()
    }

    Process {
        id: writer
    }

    FileView {
        id: file
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: root.configPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: adapter
            property bool collapsed: false
        }
    }

    Connections {
        target: file
        function onLoaded() {
            // Si cambia desde otra barra, se aplica sin reescribir.
            root.syncing = true;
            root.userCollapsed = adapter.collapsed === true;
            root.refreshCollapsed();
            root.syncing = false;
        }
    }

    // Cápsula común para toda la bandeja. Usa el mismo acento que los
    // medidores de audio, con baja opacidad para no competir con los iconos.
    readonly property int capsulePad: 6
    readonly property int capsuleHeight: 32
    readonly property color capsuleColor: Qt.rgba(
        Theme.m3Primary.r, Theme.m3Primary.g, Theme.m3Primary.b, 0.16)

    // Plegado: la cápsula se encoge, recorta a los iconos y éstos se funden
    // escalonados empezando por el borde de la flecha. `open` va de 1
    // (desplegada) a 0 (plegada) con la misma curva que el ancho.
    readonly property int foldDuration: 260
    property real open: root.collapsed ? 0 : 1

    Behavior on open {
        NumberAnimation {
            duration: root.foldDuration
            easing.type: Easing.OutCubic
        }
    }

    // Plegada ocupa lo mismo que un círculo de estado; desplegada, la
    // cápsula de siempre. El ancho se anima para que el resto de la barra
    // acompañe en vez de saltar.
    implicitWidth: root.width
    implicitHeight: 26
    // En vertical el ancho no cambia al desplegarse: la celda crece en alto
    // y hacia arriba desde el borde inferior, donde viven los botones de
    // sistema. Así el borde de abajo nunca se mueve. Si el ancho variase,
    // el grupo de la barra se re-anchuraba y la bandeja y los botones de
    // sistema se iban de lado.
    width: root.vertical
        ? 26
        : (root.collapsed ? 26 : trayRow.implicitWidth + capsulePad * 2)
    // En vertical el alto es explícito y animado: la bandeja se abre hacia
    // arriba y los anillos que se apoyan en ella la acompañan en el mismo
    // plazo, sin saltos.
    readonly property real expandedHeight:
        trayRow.implicitHeight + capsulePad * 2
    // En vertical el alto deriva de open: un solo progreso manda en
    // alto, opacidades e isla. Con Behavior propio el alto perseguía
    // al fundido y la isla se desincronizaba.
    height: root.vertical
        ? 26 + (root.expandedHeight - 26) * root.open
        : 26
    // `shown` lo usa la barra para montar la bandeja solo en la vertical;
    // el conteo de items manda igualmente.
    property bool shown: true
    visible: root.shown && rep.count > 0

    Behavior on width {
        NumberAnimation {
            duration: root.foldDuration
            easing.type: Easing.OutCubic
        }
    }

    // Sin Behavior en vertical: el alto ya sigue a open cuadro a cuadro.

    // El contenido vive dentro de la cápsula para que el recorte acompañe
    // al encogimiento: los iconos se meten detrás del borde redondeado.
    Rectangle {
        id: capsule
        anchors.verticalCenter: root.vertical ? undefined : parent.verticalCenter
        anchors.horizontalCenter: root.vertical ? parent.horizontalCenter : undefined
        anchors.right: root.vertical ? undefined : parent.right
        anchors.bottom: parent.bottom
        width: root.vertical ? 26 : root.width
        // En vertical la cápsula llena la celda y se ancla al borde
        // inferior: al plegarse se encoge hacia arriba y su base no se
        // mueve. Ahí el alto ya lo anima el contenedor.
        height: root.vertical
            ? root.height
            : (root.collapsed ? 26 : root.capsuleHeight)
        radius: ShellLayout.retroRadius(Math.min(width, height) / 2)
        clip: true
        // El fondo de cristal vive dentro: la cápsula sólo recorta la fila
        // de iconos. Plegada usa el acento claro; desplegada, vidrio oscuro
        // teñido con el acento.
        color: "transparent"

        GlassCard {
            anchors.fill: parent
            radius: capsule.radius
            fill: Theme.chip
            active: root.collapsed
            hovered: toggleHover.hovered
            bevel: 5
        }

        Behavior on height {
            enabled: !root.vertical
            NumberAnimation {
                duration: Theme.durFast
                easing.type: Easing.OutCubic
            }
        }
    }

    // Recorte del pliegue: la fila vive fuera de la cápsula (que sólo
    // pinta el fondo), así que sin este clip los iconos rezagados del
    // fundido escalonado se veían unos ms fuera de la isla ya plegada.
    // El clip sigue el ancho/alto animado de la bandeja cuadro a cuadro.
    Item {
        id: trayClip
        clip: true
        anchors.verticalCenter: root.vertical ? undefined : parent.verticalCenter
        anchors.horizontalCenter: root.vertical ? parent.horizontalCenter : undefined
        anchors.right: root.vertical ? undefined : parent.right
        anchors.bottom: root.vertical ? parent.bottom : undefined
        width: root.vertical ? 26 : root.width
        height: root.vertical ? root.height : 26

    Grid {
        id: trayRow
        // Una fila en horizontal; una columna en vertical.
        columns: root.vertical ? 1 : Math.max(1, rep.count + 1)
        flow: Grid.LeftToRight
        anchors.verticalCenter: root.vertical ? undefined : parent.verticalCenter
        anchors.horizontalCenter: root.vertical ? parent.horizontalCenter : undefined
        anchors.right: root.vertical ? undefined : parent.right
        anchors.rightMargin: root.capsulePad * root.open
        anchors.bottom: root.vertical ? parent.bottom : undefined
        anchors.bottomMargin: root.vertical ? root.capsulePad * root.open : 0
        columnSpacing: 2
        rowSpacing: 2

        Repeater {
            id: rep
            model: SystemTray.items

            delegate: TrayItem {
                itemCount: rep.count
                collapsed: root.collapsed
                trayMenuState: root.trayMenuState
                menusAbove: root.menusAbove
                vertical: root.vertical
                barAtLeft: root.barAtLeft
                barThickness: root.barThickness
            }
        }

        // Plegar/desplegar la bandeja. Vive en el borde derecho de la
        // cápsula: al plegarla, los iconos se van hacia la izquierda.
        HoverChip {
            id: toggle

            implicitWidth: root.collapsed ? 26 : 22
            implicitHeight: 26
            color: "transparent"
            HoverHandler {
                id: toggleHover
                cursorShape: Qt.PointingHandCursor
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    if (root.popupMode)
                        root.togglePopup();
                    else
                        root.setCollapsed(!root.collapsed);
                }
            }
        }

    }
    }

    // Chevron dibujado en vez del icono del tema: el glifo traía aire
    // asimétrico y al girarlo el trazo quedaba 2 px fuera del centro del
    // círculo. Va anclado a la cápsula (el propio círculo) y el trazo se
    // dibuja alrededor de su centro exacto.
    Shape {
        id: chevron
        readonly property real thickness: 1.8
        readonly property real halfWidth: (root.collapsed ? 5 : 4.5) / 2
        readonly property real halfHeight: (root.collapsed ? 9 : 8) / 2
        readonly property real centerX: width / 2
        readonly property real centerY: height / 2
        width: 26
        height: 26
        anchors.right: root.vertical ? undefined : capsule.right
        anchors.verticalCenter: root.vertical ? undefined : capsule.verticalCenter
        anchors.bottom: root.vertical ? capsule.bottom : undefined
        anchors.horizontalCenter: root.vertical ? capsule.horizontalCenter : undefined
        preferredRendererType: Shape.CurveRenderer
        rotation: root.vertical
            ? ((root.collapsed && !root.popupOpened) ? -90 : 90)
            : (root.collapsed ? 180 : 0)
        transformOrigin: Item.Center

        Behavior on rotation {
            NumberAnimation {
                duration: root.foldDuration - 80
                easing.type: Easing.OutCubic
            }
        }

        ShapePath {
            strokeWidth: chevron.thickness
            strokeColor: root.collapsed && !root.popupOpened
                ? Theme.m3OnPrimary
                : Theme.iconTintMuted
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            startX: chevron.centerX - chevron.halfWidth
            startY: chevron.centerY - chevron.halfHeight
            PathLine {
                x: chevron.centerX + chevron.halfWidth
                y: chevron.centerY
            }
            PathLine {
                x: chevron.centerX - chevron.halfWidth
                y: chevron.centerY + chevron.halfHeight
            }
        }
    }

    // Burbuja de bandeja para la Barra dock vertical apretada: misma
    // gramática visual que los controles de música y el menú «⋯» —cristal
    // anclado al botón, creciendo hacia el interior y alineada por abajo
    // para no salirse por el borde inferior de la pantalla.
    PopupWindow {
        id: trayPopup

        readonly property int bleed: 12
        // Aire entre el cristal de la barra y el cuerpo de la burbuja.
        // El botón vive centrado en la barra, así que el ancla tiene que
        // descontar ese margen interior o la burbuja queda pegada al filo.
        readonly property int barGap: 6
        readonly property int anchorInset: Math.max(0, bleed - barGap)
        readonly property int anchorSideOffset:
            Math.round((Theme.barHeight - root.width) / 2) + barGap - bleed
        readonly property int columns: root.itemCount <= 4 ? 2 : 3
        readonly property int maxHeight: Math.min(
            380, (screen ? screen.height : 1080) - 160)

        visible: root.popupOpened
        color: "transparent"
        grabFocus: false

        anchor.item: root
        anchor.edges: root.barAtLeft
            ? (Edges.Left | Edges.Bottom)
            : (Edges.Right | Edges.Bottom)
        anchor.gravity: root.barAtLeft
            ? (Edges.Right | Edges.Top)
            : (Edges.Left | Edges.Top)
        anchor.adjustment: PopupAdjustment.SlideY
        anchor.rect.x: (root.barAtLeft
            ? root.width + trayPopup.anchorSideOffset
            : -trayPopup.anchorSideOffset)
            - ShellLayout.popupAnchorOffsetX(trayPopup.screen)
        anchor.rect.y: root.height + trayPopup.anchorInset
            - ShellLayout.popupAnchorOffsetY(trayPopup.screen)
        anchor.rect.width: 1
        anchor.rect.height: 1

        implicitWidth: popupBody.width + bleed * 2
        implicitHeight: popupBody.height + bleed * 2
        mask: Region { item: popupBody }

        Shortcut {
            sequence: "Escape"
            enabled: root.popupOpened
            onActivated: root.closePopup()
        }

        Item {
            anchors.fill: parent
            opacity: root.popupOpened ? 1 : 0
            Behavior on opacity {
                NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
            }

            Item {
                id: popupBody
                x: trayPopup.bleed
                y: trayPopup.bleed
                width: popupGrid.implicitWidth + 12
                height: Math.max(44, Math.min(
                    popupGrid.implicitHeight + 12, trayPopup.maxHeight))

                MultiEffect {
                    source: popupBubble
                    anchors.fill: popupBubble
                    blurMax: 24
                    shadowEnabled: true
                    shadowColor: Theme.shadowColor
                    shadowOpacity: 0.20
                    shadowBlur: 0.32
                    shadowHorizontalOffset: root.barAtLeft ? 3 : -3
                    shadowVerticalOffset: 0
                }

                Rectangle {
                    id: popupBubble
                    anchors.fill: parent
                    color: "transparent"

                    GlassCard {
                        anchors.fill: parent
                        radius: ShellLayout.retroRadius(16)
                        fill: Theme.surface
                    }
                }

                HoverHandler {
                    onHoveredChanged: root.popupHovered = hovered
                }

                Flickable {
                    anchors.fill: parent
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    contentWidth: popupGrid.implicitWidth + 12
                    contentHeight: popupGrid.implicitHeight + 12
                    interactive: contentHeight > height

                    Grid {
                        id: popupGrid
                        x: 6
                        y: 6
                        columns: trayPopup.columns
                        columnSpacing: 2
                        rowSpacing: 2

                        Repeater {
                            model: SystemTray.items

                            delegate: TrayItem {
                                itemCount: root.itemCount
                                collapsed: root.collapsed
                                inPopup: true
                                cellSize: 34
                                popupColumns: trayPopup.columns
                                trayMenuState: root.trayMenuState
                                menusAbove: root.menusAbove
                                vertical: root.vertical
                                barAtLeft: root.barAtLeft
                                barThickness: root.barThickness
                                onChosen: root.closePopup()
                            }
                        }
                    }
                }
            }
        }
    }
}
