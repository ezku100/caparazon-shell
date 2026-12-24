import Quickshell
import Quickshell.Io
import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"
import "../bar/BarConfig.js" as BarConfig
import "../icons"

// Panel «Barra y dock»: punto único para toda la configuración de la barra y
// del dock. Incluye modo, posición, monitores, ancho de barra (deslizante),
// módulos visibles/reordenables, tamaño del dock y apps ancladas. Todo se
// aplica en caliente y persiste en display.json, bar.json y dock.json.
Flickable {
    id: root

    clip: true
    contentWidth: width
    contentHeight: body.implicitHeight
    boundsBehavior: Flickable.StopAtBounds
    interactive: contentHeight > height

    signal closeRequested()

    readonly property string dockPath: ThemeStyle.configDir + "/dock.json"
    property var pinnedApps: []
    property real dockScale: 1.0
    property bool dockRecolor: true
    property real dockRecolorStrength: 1.0
    property bool dockLoaded: false
    // Elemento cuyo modo/posición se edita en la tarjeta Disposición.
    property string configuring: "bar"

    readonly property bool dockAnchored: dockAdapter.dockPinned === true

    readonly property var barPositionRows: [
        {
            key: "top",
            label: "Arriba",
            note: "Nace del borde superior; la curva cóncava queda arriba."
        },
        {
            key: "bottom",
            label: "Abajo",
            note: "Espejada: nace del borde inferior, con la sombra hacia arriba."
        },
        {
            key: "left",
            label: "Izquierda",
            note: "Vertical: todo el alto del monitor y el mismo grosor que la horizontal."
        },
        {
            key: "right",
            label: "Derecha",
            note: "Vertical espejada: nace del borde derecho."
        }
    ]

    readonly property var dockPositionRows: [
        {
            key: "top",
            label: "Arriba",
            note: "Espejado: se oculta hacia arriba y el borde caliente es el superior.",
            disabled: ShellLayout.mareaActive
        },
        {
            key: "bottom",
            label: "Abajo",
            note: "Se oculta y sube al acercar el ratón al borde inferior."
        },
        {
            key: "left",
            label: "Izquierda",
            note: "Columna vertical: se oculta hacia la izquierda."
        },
        {
            key: "right",
            label: "Derecha",
            note: "Columna vertical: se oculta hacia la derecha."
        }
    ]

    readonly property var dockModeRows: [
        {
            key: "dynamic",
            label: "Dinámico",
            note: "Se oculta y sube al acercar el ratón al borde."
        },
        {
            key: "anchored",
            label: "Anclado",
            note: "Siempre visible y reserva su franja en pantalla."
        }
    ]

    readonly property var barModeRows: [
        {
            key: "dynamic",
            label: "Dinámica",
            note: "Se oculta y sale al acercar el ratón al borde.",
            disabled: ShellLayout.mareaActive
        },
        {
            key: "anchored",
            label: "Anclada",
            note: "Siempre visible y reserva su franja en pantalla."
        }
    ]

    readonly property var hiddenModules: {
        const layout = {
            left: BarLayout.leftModules,
            center: BarLayout.centerModules,
            right: BarLayout.rightModules
        };
        return BarConfig.hidden(layout);
    }

    function listFrom(value) {
        if (Array.isArray(value))
            return value.slice();
        if (!value || typeof value !== "object"
                || typeof value.length !== "number")
            return [];
        const out = [];
        for (let i = 0; i < value.length; ++i)
            out.push(value[i]);
        return out;
    }

    function normalizeDockScale(value) {
        const scale = Number(value);
        return isFinite(scale) && scale >= 0.8 && scale <= 1.2 ? scale : 1.0;
    }

    function normalizeRecolorStrength(value) {
        const strength = Number(value);
        return isFinite(strength)
            ? Math.max(0.2, Math.min(1.0, strength)) : 1.0;
    }

    function labelFor(rows, key) {
        for (let i = 0; i < rows.length; i++) {
            if (rows[i].key === key)
                return rows[i].label;
        }
        return "";
    }

    function setDockAnchored(anchored) {
        if (root.dockAnchored === anchored)
            return;
        dockWriter.command = [
            "caparazon-state", "set", root.dockPath,
            "dockPinned", anchored ? "true" : "false"
        ];
        dockWriter.running = true;
    }

    function setDockScale(value) {
        const wanted = root.normalizeDockScale(value);
        if (Math.abs(wanted - root.dockScale) < 0.001)
            return;
        root.dockScale = wanted;
        dockWriter.command = [
            "caparazon-state", "set", root.dockPath, "dockScale", String(wanted)
        ];
        dockWriter.running = true;
    }

    function setDockRecolor(enabled) {
        const wanted = enabled === true;
        if (root.dockRecolor === wanted)
            return;
        root.dockRecolor = wanted;
        dockWriter.command = [
            "caparazon-state", "set", root.dockPath,
            "dockRecolor", wanted ? "true" : "false"
        ];
        dockWriter.running = true;
    }

    function setDockRecolorStrength(value) {
        const wanted = root.normalizeRecolorStrength(value);
        if (Math.abs(wanted - root.dockRecolorStrength) < 0.001)
            return;
        root.dockRecolorStrength = wanted;
        dockWriter.command = [
            "caparazon-state", "set", root.dockPath,
            "dockRecolorStrength", String(wanted)
        ];
        dockWriter.running = true;
    }

    function movePinned(index, delta) {
        const list = root.pinnedApps || [];
        const destination = index + delta;
        if (index < 0 || destination < 0 || destination >= list.length)
            return;
        dockWriter.command = [
            "caparazon-state", "list-move", root.dockPath,
            "pinned", String(index), delta < 0 ? "-1" : "1"
        ];
        dockWriter.running = true;
    }

    function removePinned(index) {
        if (index < 0 || index >= (root.pinnedApps || []).length)
            return;
        dockWriter.command = [
            "caparazon-state", "list-remove", root.dockPath,
            "pinned", String(index)
        ];
        dockWriter.running = true;
    }

    function pinLabel(app) {
        if (!app)
            return "Aplicación";
        return String(app.name || app.key || app.entryId || "Aplicación");
    }

    onDockPathChanged: dockFile.reload()

    // Mientras este panel está abierto la barra entra en modo edición y sus
    // módulos se pueden arrastrar directamente para reordenarlos o cambiar
    // de carril.
    Component.onCompleted: BarLayout.beginEdit()
    Component.onDestruction: BarLayout.endEdit()

    Component {
        id: targetSegmented

        SegmentedChoice {
            options: [
                { key: "bar", label: "Barra" },
                { key: "dock", label: "Dock" }
            ]
            value: root.configuring
            onPicked: (key) => root.configuring = key
        }
    }

    Column {
        id: body
        width: root.width
        spacing: 10

        RowLayout {
            width: parent.width
            spacing: 8

            Text {
                Layout.fillWidth: true
                text: "Barra y dock"
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 11
                elide: Text.ElideRight
            }

            StyledSurface {
                id: closePanelButton
                Layout.preferredWidth: closePanelLabel.implicitWidth + 20
                Layout.preferredHeight: 28
                radius: 10
                variant: closePanelHover.hovered ? "focus" : "chip"
                showBorder: false

                Text {
                    id: closePanelLabel
                    anchors.centerIn: parent
                    text: "Cerrar"
                    color: Theme.text
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    font.weight: Font.DemiBold
                }

                HoverHandler {
                    id: closePanelHover
                    cursorShape: Qt.PointingHandCursor
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.closeRequested()
                }
            }
        }

        // ── Disposición: modo, posición y monitores ────────────────────
        ConfigCard {
            width: root.width
            height: implicitHeight
            title: "Disposición"
            subtitle: root.configuring === "bar"
                ? "Barra: "
                    + root.labelFor(root.barPositionRows, ShellLayout.barPosition).toLowerCase()
                    + ", " + (ShellLayout.barAnchored ? "anclada" : "dinámica")
                : "Dock: "
                    + root.labelFor(root.dockPositionRows, ShellLayout.dockPosition).toLowerCase()
                    + ", " + (root.dockAnchored ? "anclado" : "dinámico")
            iconKind: "layout"
            headerAction: targetSegmented

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                // Vista previa del escritorio: la barra y el dock en su
                // borde; la del elemento elegido se resalta.
                Rectangle {
                    id: desktopPreview

                    Layout.preferredWidth: 150
                    Layout.preferredHeight: 148
                    radius: 14
                    color: Theme.m3SurfaceContainer
                    clip: true

                    Rectangle {
                        id: previewSurface

                        anchors.fill: parent
                        anchors.margins: 5
                        radius: 10
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop {
                                position: 0.0
                                color: Theme.m3SurfaceContainerHigh
                            }
                            GradientStop {
                                position: 1.0
                                color: Theme.m3SurfaceContainerHighest
                            }
                        }

                        Rectangle {
                            id: previewBar

                            readonly property bool horizontal:
                                ShellLayout.barPosition === "top"
                                || ShellLayout.barPosition === "bottom"

                            width: previewBar.horizontal
                                ? previewSurface.width - 18
                                : 12
                            height: previewBar.horizontal
                                ? 12
                                : previewSurface.height - 18
                            x: ShellLayout.barPosition === "left"
                                ? 7
                                : ShellLayout.barPosition === "right"
                                    ? previewSurface.width - width - 7
                                    : (previewSurface.width - width) / 2
                            y: ShellLayout.barPosition === "top"
                                ? 7
                                : ShellLayout.barPosition === "bottom"
                                    ? previewSurface.height - height - 7
                                    : (previewSurface.height - height) / 2
                            radius: 4
                            color: Theme.m3Primary
                            opacity: root.configuring === "bar" ? 1 : 0.45

                            Behavior on opacity {
                                NumberAnimation { duration: Theme.durFast }
                            }
                        }

                        Rectangle {
                            id: previewDock

                            readonly property bool horizontal:
                                ShellLayout.dockPosition === "top"
                                || ShellLayout.dockPosition === "bottom"

                            width: previewDock.horizontal ? 52 : 10
                            height: previewDock.horizontal ? 10 : 52
                            x: ShellLayout.dockPosition === "left"
                                ? 7
                                : ShellLayout.dockPosition === "right"
                                    ? previewSurface.width - width - 7
                                    : (previewSurface.width - width) / 2
                            y: ShellLayout.dockPosition === "top"
                                ? 7
                                : ShellLayout.dockPosition === "bottom"
                                    ? previewSurface.height - height - 7
                                    : (previewSurface.height - height) / 2
                            radius: 5
                            color: Theme.m3OnSurface
                            opacity: root.configuring === "dock" ? 1 : 0.45

                            Behavior on opacity {
                                NumberAnimation { duration: Theme.durFast }
                            }
                        }
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 5

                    Text {
                        text: "Modo"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                    }

                    SegmentedChoice {
                        Layout.fillWidth: true
                        height: 32
                        options: root.configuring === "bar"
                            ? root.barModeRows : root.dockModeRows
                        value: root.configuring === "bar"
                            ? (ShellLayout.effectiveBarAnchored ? "anchored" : "dynamic")
                            : (root.dockAnchored ? "anchored" : "dynamic")
                        onPicked: (key) => {
                            if (root.configuring === "bar")
                                ShellLayout.setBarAnchored(key === "anchored");
                            else
                                root.setDockAnchored(key === "anchored");
                        }
                    }

                    Text {
                        text: "Posición"
                        color: Theme.textDim
                        font.family: Theme.fontUI
                        font.pixelSize: 11
                    }

                    PositionPicker {
                        Layout.fillWidth: true
                        options: root.configuring === "bar"
                            ? root.barPositionRows : root.dockPositionRows
                        value: root.configuring === "bar"
                            ? ShellLayout.barPosition : ShellLayout.effectiveDockPosition
                        onPicked: (key) => {
                            if (root.configuring === "bar")
                                ShellLayout.setBarPosition(key);
                            else
                                ShellLayout.setDockPosition(key);
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        CompactToggle {
                            Layout.fillWidth: true
                            label: "Principal"
                            description: root.configuring === "bar"
                                ? "Barra en el monitor principal"
                                : "Dock en el monitor principal"
                            value: root.configuring === "bar"
                                ? ShellLayout.barOnPrimary : ShellLayout.dockOnPrimary
                            available: root.configuring === "bar"
                                ? (!ShellLayout.barOnPrimary
                                    || ShellLayout.barPrimaryCanTurnOff)
                                : true
                            onToggled: {
                                if (root.configuring === "bar")
                                    ShellLayout.setBarOnPrimary(!ShellLayout.barOnPrimary);
                                else
                                    ShellLayout.setDockOnPrimary(!ShellLayout.dockOnPrimary);
                            }
                        }

                        CompactToggle {
                            Layout.fillWidth: true
                            label: "Secund."
                            description: root.configuring === "bar"
                                ? "Barra en monitores secundarios"
                                : "Dock en monitores secundarios"
                            value: root.configuring === "bar"
                                ? ShellLayout.barOnSecondary : ShellLayout.dockOnSecondary
                            onToggled: {
                                if (root.configuring === "bar")
                                    ShellLayout.setBarOnSecondary(!ShellLayout.barOnSecondary);
                                else
                                    ShellLayout.setDockOnSecondary(!ShellLayout.dockOnSecondary);
                            }
                        }
                    }
                }
            }

            SettingSlider {
                Layout.fillWidth: true
                visible: root.configuring === "bar"
                label: "Ancho de la barra"
                labelWidth: 132
                from: 55
                to: 100
                step: 1
                suffix: " %"
                available: !ShellLayout.mareaActive
                value: Math.round(ShellLayout.barWidth * 100)
                onCommitted: (value) => ShellLayout.barWidth = value / 100
            }

            Text {
                visible: ShellLayout.mareaActive
                Layout.fillWidth: true
                text: root.configuring === "bar"
                    ? "En Modo Marea la barra va anclada arriba: la opción Dinámica está desactivada hasta desactivar el modo."
                    : "En Modo Marea el dock no puede ir arriba: ese borde es de la barra."
                color: Theme.textDim
                font.family: Theme.fontUI
                font.pixelSize: 10
                wrapMode: Text.WordWrap
            }
        }

        // ── Módulos, ancho y reset de barra ────────────────────────────
        ConfigCard {
            width: root.width
            height: implicitHeight
            title: "Módulos de la barra"
            subtitle: "Muestra, oculta y reordena cada módulo"
            iconKind: "layout"

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 10

                    BarModuleList {
                        lane: "left"
                        title: BarConfig.laneLabel("left")
                        moduleIds: BarLayout.leftModules
                        reorderable: true
                        onMoveRequested: (id, delta) =>
                            BarLayout.moveModule("left", id, delta)
                        onHideRequested: (id) => BarLayout.hideModule("left", id)
                    }

                    BarModuleList {
                        lane: "center"
                        title: BarConfig.laneLabel("center")
                        moduleIds: BarLayout.centerModules
                        reorderable: true
                        onMoveRequested: (id, delta) =>
                            BarLayout.moveModule("center", id, delta)
                        onHideRequested: (id) => BarLayout.hideModule("center", id)
                    }

                    BarModuleList {
                        lane: "right"
                        title: BarConfig.laneLabel("right")
                        moduleIds: BarLayout.rightModules
                        reorderable: true
                        onMoveRequested: (id, delta) =>
                            BarLayout.moveModule("right", id, delta)
                        onHideRequested: (id) => BarLayout.hideModule("right", id)
                    }
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    spacing: 10

                    BarModuleList {
                        lane: "hidden"
                        title: "Ocultos"
                        moduleIds: root.hiddenModules
                        hiddenLane: true
                        onShowRequested: (id) => BarLayout.showModule(id)
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    Layout.fillWidth: true
                    text: ShellLayout.mareaActive
                        ? "En Modo Marea la barra ocupa el 100 % del ancho."
                        : "Arrastra los módulos directamente en la barra mientras este panel está abierto para cambiar de carril u orden. También puedes usar ↑/↓ aquí."
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                    elide: Text.ElideRight
                }

                StyledSurface {
                    id: resetBarButton
                    Layout.preferredWidth: resetBarLabel.implicitWidth + 20
                    Layout.preferredHeight: 32
                    radius: 10
                    variant: resetBarHover.hovered ? "focus" : "chip"
                    showBorder: false

                    Text {
                        id: resetBarLabel
                        anchors.centerIn: parent
                        text: "Restablecer"
                        color: Theme.text
                        font.family: Theme.fontUI
                        font.pixelSize: 10
                        font.weight: Font.DemiBold
                    }

                    HoverHandler {
                        id: resetBarHover
                        cursorShape: Qt.PointingHandCursor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: BarLayout.reset()
                    }
                }
            }
        }

        // ── Dock: tamaño y apps ancladas ───────────────────────────────
        ConfigCard {
            width: root.width
            height: implicitHeight
            title: "Dock"
            subtitle: "Tamaño y orden de apps ancladas · "
                + Math.round(root.dockScale * 100) + " %"
            iconKind: "layout"

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                SettingSlider {
                    Layout.fillWidth: true
                    label: "Tamaño del dock"
                    labelWidth: 132
                    from: 80
                    to: 120
                    step: 5
                    suffix: " %"
                    value: Math.round(root.dockScale * 100)
                    onCommitted: (value) => root.setDockScale(value / 100)
                }

                Text {
                    Layout.fillWidth: true
                    text: "El dock reduce su escala automáticamente si hay muchas apps para no salirse del monitor."
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }

                SettingSwitch {
                    Layout.fillWidth: true
                    label: "Recolorear iconos"
                    note: "Tiñe los iconos con la paleta elegida y su estado. Apágalo para ver sus colores originales."
                    value: root.dockRecolor
                    onToggled: root.setDockRecolor(!root.dockRecolor)
                }

                SettingSlider {
                    Layout.fillWidth: true
                    label: "Intensidad del tinte"
                    labelWidth: 132
                    from: 20
                    to: 100
                    step: 5
                    suffix: " %"
                    available: root.dockRecolor
                    value: Math.round(root.dockRecolorStrength * 100)
                    onCommitted: (value) => root.setDockRecolorStrength(value / 100)
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 1
                    color: Theme.hairline
                }

                Text {
                    text: "Apps ancladas"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 11
                }

                Repeater {
                    model: root.pinnedApps || []

                    delegate: StyledSurface {
                        id: pinnedRow

                        required property var modelData
                        required property int index

                        Layout.fillWidth: true
                        Layout.preferredHeight: 40
                        radius: 12
                        variant: "internalbg"
                        showBorder: false

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 5
                            spacing: 4

                            Text {
                                Layout.fillWidth: true
                                text: root.pinLabel(pinnedRow.modelData)
                                color: Theme.text
                                font.family: Theme.fontUI
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }

                            StyledSurface {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 30
                                radius: 9
                                variant: pinUpHover.hovered && pinnedRow.index > 0
                                    ? "primary" : "chip"
                                showBorder: false
                                opacity: pinnedRow.index > 0 ? 1 : 0.35

                                Text {
                                    anchors.centerIn: parent
                                    text: "↑"
                                    color: pinUpHover.hovered && pinnedRow.index > 0
                                        ? Theme.surfaceItemColor("primary")
                                        : Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }

                                HoverHandler {
                                    id: pinUpHover
                                    enabled: pinnedRow.index > 0
                                    cursorShape: Qt.PointingHandCursor
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: pinnedRow.index > 0
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.movePinned(pinnedRow.index, -1)
                                }
                            }

                            StyledSurface {
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 30
                                radius: 9
                                variant: pinDownHover.hovered
                                    && pinnedRow.index < root.pinnedApps.length - 1
                                    ? "primary" : "chip"
                                showBorder: false
                                opacity: pinnedRow.index < root.pinnedApps.length - 1
                                    ? 1 : 0.35

                                Text {
                                    anchors.centerIn: parent
                                    text: "↓"
                                    color: pinDownHover.hovered
                                        && pinnedRow.index < root.pinnedApps.length - 1
                                        ? Theme.surfaceItemColor("primary")
                                        : Theme.text
                                    font.family: Theme.fontUI
                                    font.pixelSize: 13
                                    font.weight: Font.DemiBold
                                }

                                HoverHandler {
                                    id: pinDownHover
                                    enabled: pinnedRow.index < root.pinnedApps.length - 1
                                    cursorShape: Qt.PointingHandCursor
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    enabled: pinnedRow.index < root.pinnedApps.length - 1
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.movePinned(pinnedRow.index, 1)
                                }
                            }

                            StyledSurface {
                                Layout.preferredWidth: 58
                                Layout.preferredHeight: 30
                                radius: 9
                                variant: pinRemoveHover.hovered
                                    ? "focus" : "chip"
                                showBorder: false

                                Text {
                                    anchors.centerIn: parent
                                    text: "Quitar"
                                    color: Theme.m3Error
                                    font.family: Theme.fontUI
                                    font.pixelSize: 10
                                    font.weight: Font.DemiBold
                                }

                                HoverHandler {
                                    id: pinRemoveHover
                                    cursorShape: Qt.PointingHandCursor
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.removePinned(pinnedRow.index)
                                }
                            }
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    visible: !root.pinnedApps || root.pinnedApps.length === 0
                    text: root.dockLoaded
                        ? "No hay apps ancladas en dock.json. Ancla apps con clic derecho o pulsación larga en el dock."
                        : "Cargando apps ancladas…"
                    color: Theme.textDim
                    font.family: Theme.fontUI
                    font.pixelSize: 10
                    wrapMode: Text.WordWrap
                }
            }
        }

        Item {
            width: parent.width
            height: 8
        }
    }

    FileView {
        id: dockFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: root.dockPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: dockAdapter
            property var pinned: []
            property real dockScale: 1.0
            property bool dockPinned: false
            property bool dockRecolor: true
            property real dockRecolorStrength: 1.0
        }
    }

    Connections {
        target: dockFile

        function onLoaded() {
            root.pinnedApps = root.listFrom(dockAdapter.pinned);
            root.dockScale = root.normalizeDockScale(dockAdapter.dockScale);
            root.dockRecolor = dockAdapter.dockRecolor !== false;
            root.dockRecolorStrength =
                root.normalizeRecolorStrength(dockAdapter.dockRecolorStrength);
            root.dockLoaded = true;
        }
    }

    Process {
        id: dockWriter
        onExited: dockFile.reload()
    }
}
