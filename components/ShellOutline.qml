import QtQuick
import QtQuick.Shapes

/*
  Filo de énfasis de la shell con las esquinas suaves: un trazo Shape
  (antialiased) sobre la silueta de una tarjeta redondeada.

  El `border` de un Rectangle no se antialiasa en las curvas y el filo se
  ve pixelado justamente en las esquinas (más aún sobre paletas oscuras
  como OLED, donde el contraste lo delata). Un trazo de Shape con
  CurveRenderer y antialiasing dibuja la misma línea lisa, igual que el
  filo de la barra y el dock.

  Se coloca encima de la superficie de la tarjeta (hermana, después de
  ella) y sigue su radio. En Liquid Glass no se usa: ahí el filo lo pinta
  el shader de la propia superficie.
*/
Shape {
    id: root

    // Radio de las esquinas de la silueta que se recorre.
    property real radius: 0
    // Color y grosor del filo (tokens del tema: Theme.shellOutlineColor y
    // Theme.shellOutlineWidth).
    property color outlineColor: "transparent"
    property real outlineWidth: 1.5

    antialiasing: true
    preferredRendererType: Shape.CurveRenderer

    ShapePath {
        strokeColor: root.outlineColor
        strokeWidth: root.outlineWidth
        fillColor: "transparent"
        capStyle: ShapePath.FlatCap
        joinStyle: ShapePath.RoundJoin

        // Rectángulo redondeado en sentido horario (y hacia abajo): las
        // cuatro esquinas son arcos Clockwise. Con radius 0 los arcos
        // quedan degenerados y el contorno sale cuadrado (estilo Retro).
        startX: root.radius
        startY: 0

        PathLine {
            x: root.width - root.radius
            y: 0
        }
        PathArc {
            x: root.width
            y: root.radius
            radiusX: root.radius
            radiusY: root.radius
            direction: PathArc.Clockwise
            useLargeArc: false
        }
        PathLine {
            x: root.width
            y: root.height - root.radius
        }
        PathArc {
            x: root.width - root.radius
            y: root.height
            radiusX: root.radius
            radiusY: root.radius
            direction: PathArc.Clockwise
            useLargeArc: false
        }
        PathLine {
            x: root.radius
            y: root.height
        }
        PathArc {
            x: 0
            y: root.height - root.radius
            radiusX: root.radius
            radiusY: root.radius
            direction: PathArc.Clockwise
            useLargeArc: false
        }
        PathLine {
            x: 0
            y: root.radius
        }
        PathArc {
            x: root.radius
            y: 0
            radiusX: root.radius
            radiusY: root.radius
            direction: PathArc.Clockwise
            useLargeArc: false
        }
    }
}
