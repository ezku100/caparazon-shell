import QtQuick
import "../../theme"

/*
  Cuña inversa de una esquina de pantalla redondeada (idea de Ambxst,
  reimplementada con Canvas y tokens de Caparazón). Pinta el trozo de monitor
  que queda fuera del arco de la esquina; el color sale del tema, nunca de un
  literal.
*/
Item {
    id: root

    // "topLeft", "topRight", "bottomLeft", "bottomRight"
    property string corner: "topLeft"
    property color color: Theme.screenCornerColor

    implicitWidth: root.size
    implicitHeight: root.size
    width: root.size
    height: root.size

    property int size: 20

    onColorChanged: canvas.requestPaint()
    onCornerChanged: canvas.requestPaint()
    onSizeChanged: canvas.requestPaint()
    onVisibleChanged: if (visible) canvas.requestPaint()

    Canvas {
        id: canvas

        anchors.fill: parent
        antialiasing: true

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            const w = canvas.width;
            const h = canvas.height;
            const r = Math.min(w, h);
            ctx.clearRect(0, 0, w, h);
            if (r <= 0.5)
                return;

            ctx.beginPath();
            if (root.corner === "topRight") {
                ctx.moveTo(w, 0);
                ctx.lineTo(w - r, 0);
                ctx.arc(w - r, r, r, -Math.PI / 2, 0, false);
                ctx.lineTo(w, 0);
            } else if (root.corner === "bottomLeft") {
                ctx.moveTo(0, h);
                ctx.lineTo(0, h - r);
                ctx.arc(r, h - r, r, Math.PI, Math.PI / 2, true);
                ctx.lineTo(0, h);
            } else if (root.corner === "bottomRight") {
                ctx.moveTo(w, h);
                ctx.lineTo(w, h - r);
                ctx.arc(w - r, h - r, r, 0, Math.PI / 2, false);
                ctx.lineTo(w, h);
            } else {
                ctx.moveTo(0, 0);
                ctx.lineTo(r, 0);
                ctx.arc(r, r, r, -Math.PI / 2, -Math.PI, true);
                ctx.lineTo(0, 0);
            }
            ctx.closePath();
            ctx.fillStyle = root.color;
            ctx.fill();
        }
    }
}
