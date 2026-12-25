import QtQuick
import QtQuick.Layouts
import "../../theme"
import "../../components"

/*
  Forma del shell: barra, dock y esquinas se eligen por separado del estilo
  visual y de la paleta de colores. "Del estilo" (auto) respeta la forma que
  trae el perfil activo; cualquier otra opción la sobrescribe y se guarda en
  style.json (shapeBar, shapeDock, shapeCorners) sin tocar el perfil ni la
  paleta.

  Cada forma tiene una tarjeta con su dibujo real (labio, contenida, píldora;
  clásico/labio, isla o integrado) para elegir barra y dock de forma
  independiente: por ejemplo, barra con labio y dock con isla.
*/
ColumnLayout {
    id: shapePanel

    spacing: 10

    readonly property var barOptions: [
        { key: "auto", label: "Del estilo", note: "Respeta la forma de barra del perfil visual." },
        { key: "lip", label: "Labio", note: "Barra clásica nacida del borde con labio cóncavo." },
        { key: "contained", label: "Contenida", note: "Barra a ancho completo separada del filo, con marco opcional." },
        { key: "pill", label: "Píldora", note: "Barra flotante a ancho completo con extremos redondeados." }
    ]

    readonly property var dockOptions: [
        { key: "auto", label: "Del estilo", note: "Respeta la forma de dock del perfil visual." },
        { key: "default", label: "Clásico", note: "Dock unido al borde de la pantalla con labio clásico." },
        { key: "floating", label: "Isla", note: "Dock flotante en forma de isla, separado del borde y de los lados." },
        { key: "integrated", label: "Integrado", note: "Dock pegado al borde, sin labio ni margen flotante." }
    ]

    readonly property var cornerOptions: [
        { key: "auto", label: "Del estilo", note: "Respeta las esquinas del perfil visual." },
        { key: "round", label: "Redondeadas", note: "Esquinas redondeadas con el radio del perfil." },
        { key: "square", label: "Rectas", note: "Esquinas a 90° sin redondeo." },
        { key: "cut", label: "Chaflán 45°", note: "Corte recto a 45° en las esquinas." }
    ]

    readonly property bool hasOverride:
        ThemeStyle.shapeBar !== "auto"
            || ThemeStyle.shapeDock !== "auto"
            || ThemeStyle.shapeCorners !== "auto"

    readonly property real shapeCardWidth: Math.max(72,
        (shapePanel.width - 3 * 8) / 4)

    function labelFor(rows, key) {
        for (let i = 0; i < rows.length; ++i) {
            if (rows[i].key === key)
                return rows[i].label;
        }
        return "";
    }

    function noteFor(rows, key) {
        for (let i = 0; i < rows.length; ++i) {
            if (rows[i].key === key)
                return rows[i].note;
        }
        return "";
    }

    function pickBar(key) {
        ThemeStyle.setShapeBar(key);
    }

    function pickDock(key) {
        ThemeStyle.setShapeDock(key);
    }

    function pickCorners(key) {
        ThemeStyle.setShapeCorners(key);
    }

    // ── Dibujo de las vistas previas (Canvas, sin imágenes externas) ────
    function roundedPath(ctx, x, y, w, h, r) {
        const rr = Math.max(0, Math.min(r, Math.min(w, h) / 2));
        ctx.beginPath();
        if (rr <= 0.01) {
            ctx.rect(x, y, w, h);
            return;
        }
        ctx.moveTo(x + rr, y);
        ctx.lineTo(x + w - rr, y);
        ctx.quadraticCurveTo(x + w, y, x + w, y + rr);
        ctx.lineTo(x + w, y + h - rr);
        ctx.quadraticCurveTo(x + w, y + h, x + w - rr, y + h);
        ctx.lineTo(x + rr, y + h);
        ctx.quadraticCurveTo(x, y + h, x, y + h - rr);
        ctx.lineTo(x, y + rr);
        ctx.quadraticCurveTo(x, y, x + rr, y);
        ctx.closePath();
    }

    function barLipPath(ctx, x, y, w, h, rt, rb) {
        ctx.beginPath();
        ctx.moveTo(x, y);
        ctx.lineTo(x + w, y);
        ctx.quadraticCurveTo(x + w - rt, y, x + w - rt, y + rt);
        ctx.lineTo(x + w - rt, y + h - rb);
        ctx.quadraticCurveTo(x + w - rt, y + h, x + w - rt - rb, y + h);
        ctx.lineTo(x + rt + rb, y + h);
        ctx.quadraticCurveTo(x + rt, y + h, x + rt, y + h - rb);
        ctx.lineTo(x + rt, y + rt);
        ctx.quadraticCurveTo(x + rt, y, x, y);
        ctx.closePath();
    }

    function dockLipPath(ctx, x, y, w, h, rt, rb) {
        ctx.beginPath();
        ctx.moveTo(x, y + h);
        ctx.quadraticCurveTo(x + rb, y + h, x + rb, y + h - rb);
        ctx.lineTo(x + rb, y + rt);
        ctx.quadraticCurveTo(x + rb, y, x + rb + rt, y);
        ctx.lineTo(x + w - rb - rt, y);
        ctx.quadraticCurveTo(x + w - rb, y, x + w - rb, y + rt);
        ctx.lineTo(x + w - rb, y + h - rb);
        ctx.quadraticCurveTo(x + w - rb, y + h, x + w, y + h);
        ctx.closePath();
    }

    function drawBarShape(ctx, w, h, key, ink, edge) {
        const effective = key === "auto" ? Theme.barShape : key;
        ctx.save();
        ctx.strokeStyle = edge;
        ctx.lineWidth = 1;
        ctx.beginPath();
        ctx.moveTo(2, 1);
        ctx.lineTo(w - 2, 1);
        ctx.stroke();

        ctx.fillStyle = ink;
        if (effective === "contained") {
            ctx.globalAlpha = 0.28;
            rootRoundedFill(ctx, 3, 5, w - 6, 22, 6);
            ctx.globalAlpha = 0.9;
            rootRoundedFill(ctx, 7, 9, w - 14, 14, 4);
        } else if (effective === "pill") {
            ctx.globalAlpha = 0.92;
            rootRoundedFill(ctx, 10, 7, w - 20, 17, 8.5);
        } else {
            ctx.globalAlpha = 0.92;
            barLipPath(ctx, 8, 4, w - 16, 24, 6, 6);
            ctx.fill();
        }
        ctx.restore();
    }

    function drawDockShape(ctx, w, h, key, ink, edge) {
        const effective = key === "auto" ? Theme.dockVariant : key;
        ctx.save();
        ctx.strokeStyle = edge;
        ctx.lineWidth = 1;
        ctx.beginPath();
        ctx.moveTo(2, h - 1);
        ctx.lineTo(w - 2, h - 1);
        ctx.stroke();

        ctx.fillStyle = ink;
        if (effective === "floating") {
            ctx.globalAlpha = 0.92;
            rootRoundedFill(ctx, 11, h - 23, w - 22, 16, 8);
        } else if (effective === "integrated") {
            ctx.globalAlpha = 0.22;
            rootRoundedFill(ctx, 3, h - 24, w - 6, 22, 7);
            ctx.globalAlpha = 0.9;
            ctx.beginPath();
            ctx.moveTo(7, h - 2);
            ctx.lineTo(7, h - 18);
            ctx.quadraticCurveTo(7, h - 23, 12, h - 23);
            ctx.lineTo(w - 12, h - 23);
            ctx.quadraticCurveTo(w - 7, h - 23, w - 7, h - 18);
            ctx.lineTo(w - 7, h - 2);
            ctx.closePath();
            ctx.fill();
        } else {
            ctx.globalAlpha = 0.92;
            dockLipPath(ctx, 8, 4, w - 16, 24, 6, 6);
            ctx.fill();
        }
        ctx.restore();
    }

    // Rellena un rectángulo redondeado reutilizando roundedPath.
    function rootRoundedFill(ctx, x, y, w, h, r) {
        roundedPath(ctx, x, y, w, h, r);
        ctx.fill();
    }

    function paintPreview(ctx, w, h, kind, key, ink, edge) {
        ctx.clearRect(0, 0, w, h);
        if (kind === "dock")
            drawDockShape(ctx, w, h, key, ink, edge);
        else
            drawBarShape(ctx, w, h, key, ink, edge);
    }

    readonly property string currentCornersLabel: Theme.cutCorners
        ? "Chaflán 45°"
        : (Theme.roundness === 0 ? "Rectas" : "Redondeadas")

    component ShapePreviewCard: StyledSurface {
        id: card

        required property var optionData
        required property string kind
        required property bool selected
        property bool hovered: false
        readonly property string optionKey: card.optionData
            ? String(card.optionData.key || "") : ""
        readonly property string optionLabel: card.optionData
            ? String(card.optionData.label || "") : ""
        readonly property color ink: card.selected
            ? Theme.surfaceItemColor("primary") : Theme.text
        readonly property color edge: card.selected
            ? Qt.rgba(card.ink.r, card.ink.g, card.ink.b, 0.45)
            : Theme.m3OutlineVariant
        // La tarjeta "Del estilo" dibuja la forma efectiva del perfil: se
        // repinta si el perfil cambia de barra o de dock.
        readonly property string previewBarShape: Theme.barShape
        readonly property string previewDockVariant: Theme.dockVariant

        signal picked(string key)

        implicitHeight: 74
        radius: 12
        variant: card.selected
            ? "primary" : (card.hovered ? "focus" : "internalbg")
        showBorder: false

        // En el perfil caparazon focus e internalbg comparten tono; esta capa
        // de estado mantiene el hover visible sin salir de los tokens.
        StyledSurface {
            anchors.fill: parent
            radius: 12
            variant: "primary"
            showBorder: false
            opacity: card.hovered && !card.selected ? 0.16 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Theme.durFast
                    easing.type: Easing.OutQuart
                }
            }
        }

        Canvas {
            id: preview

            x: 8
            y: 6
            width: Math.max(0, card.width - 16)
            height: 38
            antialiasing: true
            onPaint: shapePanel.paintPreview(getContext("2d"), width, height,
                card.kind, card.optionKey, card.ink, card.edge)
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            width: Math.max(0, parent.width - 10)
            horizontalAlignment: Text.AlignHCenter
            text: card.optionLabel
            color: card.ink
            font.family: Theme.fontUI
            font.pixelSize: 10
            font.weight: card.selected ? Font.DemiBold : Font.Medium
            elide: Text.ElideRight
        }

        onSelectedChanged: preview.requestPaint()
        onInkChanged: preview.requestPaint()
        onEdgeChanged: preview.requestPaint()
        onOptionKeyChanged: preview.requestPaint()
        onPreviewBarShapeChanged: preview.requestPaint()
        onPreviewDockVariantChanged: preview.requestPaint()

        HoverHandler {
            id: cardHover
            cursorShape: Qt.PointingHandCursor
            onHoveredChanged: card.hovered = hovered
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: card.picked(card.optionKey)
        }
    }

    Text {
        Layout.fillWidth: true
        text: "Ahora: barra " + shapePanel.labelFor(shapePanel.barOptions, ThemeStyle.shapeBar).toLowerCase()
            + " · dock " + shapePanel.labelFor(shapePanel.dockOptions, ThemeStyle.shapeDock).toLowerCase()
            + " · esquinas " + shapePanel.currentCornersLabel.toLowerCase()
        color: Theme.textDim
        font.family: Theme.fontUI
        font.pixelSize: 10
        wrapMode: Text.WordWrap
        maximumLineCount: 2
        elide: Text.ElideRight
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        Text {
            text: "Barra"
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }

        Row {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: shapePanel.barOptions

                delegate: ShapePreviewCard {
                    required property var modelData

                    width: shapePanel.shapeCardWidth
                    optionData: modelData
                    kind: "bar"
                    selected: ThemeStyle.shapeBar === modelData.key
                    onPicked: (key) => shapePanel.pickBar(key)
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: shapePanel.noteFor(shapePanel.barOptions, ThemeStyle.shapeBar)
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 10
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        Text {
            text: "Dock"
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }

        Row {
            Layout.fillWidth: true
            spacing: 8

            Repeater {
                model: shapePanel.dockOptions

                delegate: ShapePreviewCard {
                    required property var modelData

                    width: shapePanel.shapeCardWidth
                    optionData: modelData
                    kind: "dock"
                    selected: ThemeStyle.shapeDock === modelData.key
                    onPicked: (key) => shapePanel.pickDock(key)
                }
            }
        }

        Text {
            Layout.fillWidth: true
            text: shapePanel.noteFor(shapePanel.dockOptions, ThemeStyle.shapeDock)
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 10
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
        }
    }

    ColumnLayout {
        Layout.fillWidth: true
        spacing: 4

        Text {
            text: "Esquinas"
            color: Theme.text
            font.family: Theme.fontUI
            font.pixelSize: 12
            font.weight: Font.DemiBold
        }

        SegmentedChoice {
            Layout.fillWidth: true
            options: shapePanel.cornerOptions
            value: ThemeStyle.shapeCorners
            onPicked: (key) => shapePanel.pickCorners(key)
        }

        Text {
            Layout.fillWidth: true
            text: shapePanel.noteFor(shapePanel.cornerOptions, ThemeStyle.shapeCorners)
            color: Theme.textDim
            font.family: Theme.fontUI
            font.pixelSize: 10
            wrapMode: Text.WordWrap
            elide: Text.ElideRight
        }
    }

    SettingSwitch {
        Layout.fillWidth: true
        label: "Esquinas de pantalla"
        note: "Cuñas redondeadas en las esquinas del monitor, también en pantalla completa."
        value: ThemeStyle.screenCorners
        available: Theme.roundness > 0 && !Theme.cutCorners
        onToggled: ThemeStyle.setScreenCorners(!ThemeStyle.screenCorners)
    }

    StyledSurface {
        Layout.fillWidth: true
        Layout.preferredHeight: 36
        visible: shapePanel.hasOverride
        radius: 12
        showBorder: false
        variant: resetHover.hovered ? "focus" : "chip"

        Text {
            anchors.centerIn: parent
            text: "Restablecer forma del estilo"
            color: Theme.surfaceItemColor("chip")
            font.family: Theme.fontUI
            font.pixelSize: 11
            font.weight: Font.DemiBold
        }

        HoverHandler {
            id: resetHover
            cursorShape: Qt.PointingHandCursor
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: ThemeStyle.setShape("auto", "auto", "auto")
        }
    }
}
