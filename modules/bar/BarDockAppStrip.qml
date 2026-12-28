import QtQuick
import "../../theme"
import "../dock"

// Tira de apps de la Barra dock, en horizontal o vertical.
//
// Plan de contingencia cuando las apps no caben:
//   1. Los iconos se encogen por pasos (lo decide BarDockLayout: 36 ->
//      32 -> 28) antes de esconder ninguna app.
//   2. Si aun así sobran, la tira se desplaza con la rueda (o arrastrando)
//      y el botón «⋯» abre sólo las escondidas. El orden con
//      desbordamiento da prioridad a la enfocada y a las abiertas, luego
//      a las ancladas: lo que está en uso nunca queda fuera de la vista
//      inicial. Sin desbordamiento se respeta el orden de siempre.
//   3. El «⋯» lleva contador de escondidas y punto si alguna está
//      abierta o enfocada.
Item {
    id: root

    property var apps: null
    property var plan: null
    property bool vertical: false
    property string placement: "top"
    property bool overflowOpened: false

    signal launchRequested(var app, bool newInstance)
    signal menuRequested(var app, var anchorItem)
    signal overflowRequested()

    readonly property int itemSize: root.plan ? root.plan.itemSize : 36
    readonly property int itemSpacing: root.plan ? root.plan.itemSpacing : 5
    readonly property int visibleCount: root.plan ? root.plan.visibleApps : 0
    readonly property bool overflow: root.plan ? root.plan.overflow : false
    readonly property int step: root.itemSize + root.itemSpacing

    // Orden de la tira. Con desbordamiento: enfocada, abiertas, ancladas,
    // resto (estable dentro de cada grupo). Sin él, el orden guardado.
    readonly property var orderedApps: {
        const list = root.apps ? root.apps.dockApps : [];
        if (!root.overflow || !root.apps)
            return list;
        const ranked = list.map(function(app, index) {
            let rank = 3;
            if (root.apps.isFocused(app))
                rank = 0;
            else if (root.apps.countFor(app) > 0)
                rank = 1;
            else if (root.apps.isPinned(app))
                rank = 2;
            return { app: app, index: index, rank: rank };
        });
        ranked.sort(function(a, b) {
            return a.rank - b.rank || a.index - b.index;
        });
        return ranked.map(function(entry) { return entry.app; });
    }

    readonly property int maxOffset: Math.max(0,
        root.orderedApps.length - root.visibleCount)
    property int scrollOffset: 0

    onMaxOffsetChanged: {
        if (root.scrollOffset > root.maxOffset)
            root.scrollOffset = root.maxOffset;
    }

    // La enfocada siempre a la vista: si el foco cambia a una app fuera
    // de la ventana de scroll, la tira se desplaza hasta ella.
    readonly property string focusedId: root.apps
        ? root.apps.activeAppId : ""
    onFocusedIdChanged: root.revealFocused()

    function revealFocused() {
        if (!root.overflow || !root.apps)
            return;
        for (let i = 0; i < root.orderedApps.length; ++i) {
            if (!root.apps.isFocused(root.orderedApps[i]))
                continue;
            if (i < root.scrollOffset)
                root.scrollOffset = i;
            else if (i >= root.scrollOffset + root.visibleCount)
                root.scrollOffset = Math.min(root.maxOffset,
                    i - root.visibleCount + 1);
            return;
        }
    }

    // Escondidas: las que quedan fuera de la ventana de scroll, separadas
    // para el menú «⋯» (abiertas primero, luego ancladas sin abrir).
    readonly property var hiddenApps: {
        const result = [];
        for (let i = 0; i < root.orderedApps.length; ++i) {
            if (i < root.scrollOffset
                    || i >= root.scrollOffset + root.visibleCount)
                result.push(root.orderedApps[i]);
        }
        return result;
    }
    readonly property var hiddenRunning: root.hiddenApps.filter(
        function(app) { return root.apps && root.apps.countFor(app) > 0; })
    readonly property var hiddenPinned: root.hiddenApps.filter(
        function(app) {
            return root.apps && root.apps.countFor(app) === 0
                && root.apps.isPinned(app);
        })
    readonly property bool hiddenAlert: root.hiddenRunning.length > 0

    property alias overflowButton: overflowButton

    implicitWidth: root.vertical ? root.itemSize
        : (root.plan ? root.plan.centerLength : 0)
    implicitHeight: root.vertical
        ? (root.plan ? root.plan.centerLength : 0)
        : root.itemSize
    width: implicitWidth
    height: implicitHeight

    Flickable {
        id: flick

        x: 0
        y: 0
        width: root.vertical ? root.itemSize
            : Math.max(0, root.width
                - (root.overflow ? root.step : 0))
        height: root.vertical
            ? Math.max(0, root.height
                - (root.overflow ? root.step : 0))
            : root.itemSize
        clip: true
        interactive: root.overflow
        boundsBehavior: Flickable.StopAtBounds
        flickDeceleration: 2500
        contentWidth: root.vertical ? root.itemSize
            : stripRow.implicitWidth
        contentHeight: root.vertical ? stripColumn.implicitHeight
            : root.itemSize

        Behavior on contentX {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }
        Behavior on contentY {
            NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
        }

        onMovementEnded: {
            const pos = root.vertical ? contentY : contentX;
            root.scrollOffset = Math.max(0, Math.min(root.maxOffset,
                Math.round(pos / root.step)));
            root.syncScroll();
        }

        Row {
            id: stripRow
            visible: !root.vertical
            spacing: root.itemSpacing

            Repeater {
                model: root.vertical ? [] : root.orderedApps
                delegate: appDelegate
            }
        }

        Column {
            id: stripColumn
            visible: root.vertical
            spacing: root.itemSpacing

            Repeater {
                model: root.vertical ? root.orderedApps : []
                delegate: appDelegate
            }
        }
    }

    Component {
        id: appDelegate

        DockApp {
            required property var modelData

            width: root.itemSize
            height: root.itemSize
            iconSize: root.itemSize >= 36 ? 24
                : (root.itemSize >= 32 ? 22 : 20)
            app: modelData
            instanceCount: root.apps ? root.apps.countFor(modelData) : 0
            focused: root.apps ? root.apps.isFocused(modelData) : false
            placement: root.placement
            onActivated: function(newInstance) {
                root.launchRequested(modelData, newInstance);
            }
            onMenuRequested: function(anchor) {
                root.menuRequested(modelData, anchor);
            }
        }
    }

    BarDockOverflowButton {
        id: overflowButton

        visible: root.overflow
        opened: root.overflowOpened
        cellSize: root.itemSize
        hiddenCount: root.hiddenApps.length
        hiddenAlert: root.hiddenAlert
        x: root.vertical ? 0 : root.width - root.itemSize
        y: root.vertical ? root.height - root.itemSize : 0
        onActivated: root.overflowRequested()
    }

    function syncScroll() {
        if (root.vertical)
            flick.contentY = root.scrollOffset * root.step;
        else
            flick.contentX = root.scrollOffset * root.step;
    }

    onScrollOffsetChanged: root.syncScroll()
    onStepChanged: root.syncScroll()
    onVerticalChanged: root.syncScroll()

    // Rueda sobre la tira: una app por paso, sin abrir el «⋯».
    WheelHandler {
        enabled: root.overflow
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        onWheel: function(event) {
            const delta = event.angleDelta.y !== 0
                ? event.angleDelta.y : event.angleDelta.x;
            if (delta === 0)
                return;
            root.scrollOffset = Math.max(0, Math.min(root.maxOffset,
                root.scrollOffset + (delta < 0 ? 1 : -1)));
            event.accepted = true;
        }
    }
}
