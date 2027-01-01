import Quickshell
import Quickshell.Widgets
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import "../../theme"
import "../../components"
import "../dock"

// Menú de desbordamiento «⋯» de la tira de apps de la Barra dock.
// Muestra sólo las apps escondidas (fuera de la ventana de scroll de la
// tira), separadas en abiertas y ancladas. Con muchas escondidas aparece
// un buscador para filtrar por nombre.
PopupWindow {
    id: root

    property Item anchorItem: null
    // Escondidas separadas por la tira; `apps` es el total (para contar).
    property var apps: []
    property var runningApps: []
    property var pinnedApps: []
    property var appsApi: null
    // Borde de la barra donde vive la tira: decide hacia dónde crece.
    property string placement: "top"
    property bool opened: false

    signal launchRequested(var app, bool newInstance)
    signal menuRequested(var app, var anchorItem)

    readonly property bool atTop: placement === "top"
    readonly property bool atLeft: placement === "left"
    readonly property bool atRight: placement === "right"
    readonly property bool side: atLeft || atRight

    readonly property int bleed: 12
    readonly property int gap: 16
    readonly property int anchorInset: bleed - gap
    readonly property int sideAlignInset: bleed - 8
    readonly property int maxHeight: Math.min(420, (screen ? screen.height : 1080) - 160)
    readonly property bool searchVisible: root.apps.length > 15
    property string searchText: ""

    function matches(app) {
        if (root.searchText === "")
            return true;
        const name = String(app && app.name ? app.name : "").toLowerCase();
        return name.indexOf(root.searchText.toLowerCase()) !== -1;
    }

    readonly property var shownRunning: root.runningApps.filter(
        function(app) { return root.matches(app); })
    readonly property var shownPinned: root.pinnedApps.filter(
        function(app) { return root.matches(app); })
    readonly property int columns: Math.min(5, Math.max(1,
        root.shownRunning.length, root.shownPinned.length))

    function show() {
        root.searchText = "";
        FloatingMenus.activate(root);
        opened = true;
    }
    function close() {
        if (!opened)
            return;
        opened = false;
        FloatingMenus.deactivate(root);
    }

    visible: opened
    color: "transparent"
    // Con buscador hace falta teclado; sin él, como el resto de burbujas.
    grabFocus: root.searchVisible

    anchor.item: root.anchorItem
    anchor.edges: root.atTop
        ? Edges.Top
        : root.side
            ? (root.atLeft ? (Edges.Left | Edges.Top) : (Edges.Right | Edges.Top))
            : Edges.Bottom
    anchor.gravity: root.atTop
        ? Edges.Bottom
        : root.side
            ? (root.atLeft ? (Edges.Right | Edges.Bottom) : (Edges.Left | Edges.Bottom))
            : Edges.Top
    anchor.adjustment: root.side
        ? PopupAdjustment.SlideY
        : PopupAdjustment.SlideX
    anchor.rect.x: (!root.anchorItem
        ? 0
        : root.side
            ? (root.atLeft
                ? root.anchorItem.width - root.anchorInset
                : root.anchorInset)
            : root.anchorItem.width / 2) - ShellLayout.popupAnchorOffsetX(root.screen)
    anchor.rect.y: (!root.anchorItem
        ? 0
        : root.side
            ? -root.sideAlignInset
            : (root.atTop
                ? root.anchorItem.height - root.anchorInset
                : root.anchorInset)) - ShellLayout.popupAnchorOffsetY(root.screen)
    anchor.rect.width: 1
    anchor.rect.height: 1

    implicitWidth: body.width + bleed * 2
    implicitHeight: body.height + bleed * 2
    mask: Region { item: body }

    Shortcut {
        sequence: "Escape"
        enabled: root.opened
        onActivated: root.close()
    }

    Item {
        anchors.fill: parent
        opacity: root.opened ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: 110; easing.type: Easing.OutCubic }
        }

        Item {
            id: body
            x: root.bleed
            y: root.bleed
            width: content.implicitWidth + 20
            height: Math.max(52, Math.min(content.implicitHeight + 20,
                root.maxHeight))

            MultiEffect {
                source: bubble
                anchors.fill: bubble
                blurMax: 24
                shadowEnabled: true
                shadowColor: Theme.shadowColor
                shadowOpacity: 0.20
                shadowBlur: 0.32
                shadowHorizontalOffset: 0
                shadowVerticalOffset: root.atTop ? 3 : -3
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

            Flickable {
                anchors.fill: parent
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                contentWidth: content.implicitWidth + 20
                contentHeight: content.implicitHeight + 20
                interactive: contentHeight > height

                Column {
                    id: content
                    x: 10
                    y: 10
                    spacing: 6

                    // Buscador: sólo cuando las escondidas son muchas.
                    Rectangle {
                        visible: root.searchVisible
                        width: Math.max(180, root.columns * 46 - 2)
                        height: 30
                        radius: ShellLayout.retroRadius(10)
                        color: Theme.chip

                        Text {
                            anchors {
                                left: parent.left
                                leftMargin: 10
                                verticalCenter: parent.verticalCenter
                            }
                            visible: searchInput.text === ""
                            text: "Buscar app…"
                            color: Theme.textDim
                            font.family: Theme.fontUI
                            font.pixelSize: 12
                        }

                        TextInput {
                            id: searchInput
                            anchors {
                                fill: parent
                                leftMargin: 10
                                rightMargin: 10
                            }
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            font.family: Theme.fontUI
                            font.pixelSize: 12
                            clip: true
                            onTextChanged: root.searchText = text
                            Keys.onEscapePressed: root.close()
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.IBeamCursor
                            onClicked: searchInput.forceActiveFocus()
                        }
                    }

                    Text {
                        visible: root.shownRunning.length > 0
                        text: "Abiertas"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    Grid {
                        visible: root.shownRunning.length > 0
                        columns: root.columns
                        columnSpacing: 2
                        rowSpacing: 2

                        Repeater {
                            model: root.shownRunning
                            delegate: appDelegate
                        }
                    }

                    Text {
                        visible: root.shownPinned.length > 0
                        text: "Ancladas"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                    }

                    Grid {
                        visible: root.shownPinned.length > 0
                        columns: root.columns
                        columnSpacing: 2
                        rowSpacing: 2

                        Repeater {
                            model: root.shownPinned
                            delegate: appDelegate
                        }
                    }

                    Text {
                        visible: root.shownRunning.length === 0
                            && root.shownPinned.length === 0
                        text: "Sin resultados"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 12
                    }
                }
            }
        }
    }

    Component {
        id: appDelegate

        DockApp {
            required property var modelData

            app: modelData
            instanceCount: root.appsApi ? root.appsApi.countFor(modelData) : 0
            focused: root.appsApi ? root.appsApi.isFocused(modelData) : false
            placement: root.placement
            onActivated: function(newInstance) {
                root.close();
                root.launchRequested(modelData, newInstance);
            }
            onMenuRequested: function(anchor) {
                root.close();
                root.menuRequested(modelData, root.anchorItem || anchor);
            }
        }
    }
}
