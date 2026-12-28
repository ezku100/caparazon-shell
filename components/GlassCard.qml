import QtQuick
import "../theme"

/*
  Tarjeta de cristal líquido para el interior de menú, submenú, dock y
  barra. Se coloca como fondo (primera hija o hermana detrás del
  contenido), nunca como padre del texto: el ShaderEffect opera sobre la
  capa completa del rectángulo y sustituiría también lo que hubiera encima.

  Frente al cristal exterior, estas tarjetas van más teñidas con el color
  de énfasis y bastante menos transparentes (`veil` alto) para que conserven
  el color actual y la lectura. Fuera de Liquid Glass pintan el relleno
  plano de siempre (`fill`/`active`/`hovered`), así que el resto de estilos
  no cambia.
*/
Rectangle {
    id: root

    // Relleno de siempre (chip, hover, acento...). Sólo se usa si el estilo
    // activo no es Liquid Glass.
    property color fill: Theme.chip
    // Estados que las tarjetas planas ya reflejaban en su color.
    property bool active: false
    property bool hovered: false
    // Velo extra para estados propios de quien usa la tarjeta.
    property real lift: 0.0
    // Cristal interior: bisel algo más fino que el exterior, brillo
    // contenido, velo alto y tinte de énfasis muy marcado.
    property real bevel: 6
    property real comicOutline: 2
    property bool comicStrong: false
    property real rim: 0.34
    property real veil: 0.90
    property real tint: 0.32
    property real glassAlpha: 0.97

    readonly property bool glass: Theme.liquidGlass
    readonly property bool comic: Theme.comic

    radius: Theme.radius
    // En Liquid Glass el relleno es la máscara alfa opaca del shader (su
    // color no se ve); el acento lo pone el propio shader.
    color: root.glass && !GameMode.active
        ? Theme.m3SurfaceContainer
        : (root.active ? Theme.m3Primary
            : (root.hovered ? Theme.chipHover : root.fill))

    Behavior on color {
        enabled: !root.glass
        ColorAnimation { duration: Theme.durFast; easing.type: Easing.OutCubic }
    }

    layer.enabled: (root.glass || root.comic) && !GameMode.active
    layer.effect: root.comic ? comicEffect : liquidEffect

    property Component comicEffect: Component {
        ComicSurface {
            uW: root.width
            uH: root.height
            fill: root.active ? Theme.m3Primary
                : (root.hovered ? Theme.chipHover : root.fill)
            outline: root.comicOutline
            dotSize: 6
            dotAmount: root.comicStrong ? 0.9 : 0.16
            shine: root.comicStrong ? 0.35 : 0.08
            tint: root.active ? 0.0 : (root.comicStrong ? 0.15 : 0.04)
        }
    }

    property Component liquidEffect: Component {
        LiquidGlass {
        uW: root.width
        uH: root.height
        glassAlpha: root.glassAlpha
        bevel: root.bevel
        // El filo de énfasis de la shell es sólo de las superficies
        // exteriores (barra, dock, menú y submenú); las tarjetas internas
        // llevan el acento en el tinte, nunca en el contorno.
        borderStrength: 0.0
        // Activo = acento claro (el texto/icono de quien lo usa ya pasa a
        // onPrimary); inactivo = vidrio oscuro teñido de acento.
        accentFill: root.active ? 1.0 : 0.0
        rim: root.rim + ((root.hovered || root.active) ? 0.08 : 0.0)
        veil: root.veil + (root.hovered ? 0.03 : 0.0)
            + (root.active ? 0.02 : 0.0) + root.lift
        tint: root.tint
        }
    }
}
