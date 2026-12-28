import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import "../../theme"
import "../../components"

// Pager de escritorios virtuales. El estado y el cambio de escritorio
// pasan por caparazon-wm (kwin o niri); este módulo sólo pinta y delega.
Grid {
    id: root

    // Vertical: los escritorios se apilan en columna.
    property bool vertical: false

    visible: true
    // Todos en una fila en horizontal; uno por fila en vertical. Grid se
    // dimensiona solo, sin atar width a implicitWidth (eso rompía la fila).
    columns: root.vertical ? 1 : Math.max(1, root.desks ? root.desks.length : 0)
    flow: Grid.LeftToRight
    columnSpacing: 4
    rowSpacing: 4

    property var service: null
    property string screenName: ""

    readonly property var desks: service
        ? service.desksForScreen(root.screenName) : []
    readonly property var occupiedIds: service ? service.occupiedIds(root.screenName) : []
    readonly property bool occupancyKnown: service ? service.occupancyKnown : false
    readonly property string screenCurrentId: service ? service.screenCurrentId(root.screenName) : ""
    readonly property bool screenFocused: service ? service.screenFocused(root.screenName) : true

    // Números en kanji (1-99): 1 → 一, 10 → 十, 21 → 二十一.
    function kanji(n) {
        const d = ["", "一", "二", "三", "四", "五", "六", "七", "八", "九"];
        if (n <= 0 || n > 99)
            return String(n);
        if (n < 10)
            return d[n];
        const tens = Math.floor(n / 10);
        const ones = n % 10;
        return (tens === 1 ? "" : d[tens]) + "十" + (ones ? d[ones] : "");
    }

    Repeater {
        model: root.desks

        delegate: Item {
            id: pill
            required property var modelData

            readonly property bool active: modelData.active !== undefined
                ? modelData.active
                : modelData.id === root.screenCurrentId
            readonly property bool hasApps: root.occupancyKnown
                && root.occupiedIds.indexOf(modelData.id) !== -1
            readonly property color activeColor: root.screenFocused
                ? Theme.m3Primary
                : Theme.text

            width: 26
            height: 26

            // Mismo círculo de cristal que el resto de iconos de la barra;
            // el escritorio activo se enciende con el acento claro.
            GlassCard {
                anchors.fill: parent
                radius: ShellLayout.retroRadius(width / 2)
                fill: Theme.chipHover
                active: pill.active && root.screenFocused
                bevel: 5
            }

            // Número nítido.
            Text {
                id: num
                anchors.centerIn: parent
                text: root.kanji(pill.modelData.pos + 1)
                color: pill.active && root.screenFocused
                    ? Theme.m3OnPrimary
                    : (root.occupancyKnown && !pill.hasApps
                        ? Qt.darker(Theme.textDim, 1.6)
                        : Theme.textDim)
                font.family: Theme.fontJP
                font.pixelSize: 15
                font.weight: Font.Bold
                font.hintingPreference: Font.PreferFullHinting
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached([
                    "caparazon-wm", "workspace-switch",
                    String(pill.modelData.pos + 1)
                ])
            }
        }
    }
}
