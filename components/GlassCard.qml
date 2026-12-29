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
    // Excepción: superficie plana sin shader del estilo, para tarjetas
    // con efecto propio (la de música lleva el fondo de la carátula y el
    // shader encima no combina).
    property bool plain: false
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

    readonly property bool glass: Theme.liquidGlass && !root.plain
    readonly property bool comic: Theme.comic && !root.plain
    readonly property bool pixel: Theme.pixel
    readonly property bool acuarela: Theme.acuarela
    readonly property bool crt: Theme.crt
    readonly property bool tela: Theme.tela
    readonly property bool nebula: Theme.nebula
    readonly property bool nevada: Theme.nevada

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
    layer.effect: root.pixel ? pixelEffect
        : (root.acuarela ? acuarelaEffect
            : (root.crt ? crtEffect
                : (root.nevada ? nevadaEffect
                    : (root.nebula ? nebulaEffect
                    : (root.tela ? telaEffect
                        : (root.comic ? comicEffect : liquidEffect))))))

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

    property Component pixelEffect: Component {
        PixelSurface {
            uW: root.width
            uH: root.height
            fill: root.active ? Theme.m3Primary
                : (root.hovered ? Theme.chipHover : root.fill)
            outline: root.comicOutline
            pixelSize: root.comicStrong ? 4 : 3
            dither: root.comicStrong ? 0.9 : 0.45
            tint: root.active ? 0.0 : (root.comicStrong ? 0.12 : 0.04)
        }
    }

    property Component acuarelaEffect: Component {
        AcuarelaSurface {
            uW: root.width
            uH: root.height
            fill: root.active ? Theme.m3Primary
                : (root.hovered ? Theme.chipHover : root.fill)
            outline: root.comicOutline
            wash: root.comicStrong ? 0.9 : 0.45
            grain: 0.35
            tint: root.active ? 0.0 : (root.comicStrong ? 0.15 : 0.05)
        }
    }

    property Component crtEffect: Component {
        CrtSurface {
            uW: root.width
            uH: root.height
            fill: root.active ? Qt.darker(Theme.m3Primary, 3.2)
                : (root.hovered ? "#101010" : "#000000")
            outline: Math.max(1.5, root.comicOutline - 0.5)
            scan: root.comicStrong ? 0.9 : 0.55
            grille: root.comicStrong ? 0.75 : 0.45
            glow: root.comicStrong ? 0.9 : 0.5
            tint: root.active ? 0.6 : (root.comicStrong ? 0.4 : 0.25)
        }
    }

    property Component telaEffect: Component {
        TelaSurface {
            uW: root.width
            uH: root.height
            fill: root.active ? Theme.m3Primary
                : (root.hovered ? Theme.chipHover : root.fill)
            outline: root.comicOutline
            weave: root.comicStrong ? 0.95 : 0.65
            quilt: root.comicStrong ? 0.9 : 0.55
            stitch: root.comicStrong ? 1.0 : 0.3
            tint: root.active ? 0.0 : (root.comicStrong ? 0.15 : 0.05)
        }
    }

    property Component nebulaEffect: Component {
        NebulaSurface {
            uW: root.width
            uH: root.height
            fill: root.active ? Theme.m3Primary
                : (root.hovered ? Theme.chipHover : root.fill)
            outline: root.comicOutline
            gas: root.comicStrong ? 0.95 : 0.6
            stars: root.comicStrong ? 0.9 : 0.45
            tint: root.active ? 0.0 : (root.comicStrong ? 0.15 : 0.05)
        }
    }

    property Component nevadaEffect: Component {
        NevadaSurface {
            uW: root.width
            uH: root.height
            fill: root.active ? Theme.m3Primary
                : (root.hovered ? Theme.chipHover : root.fill)
            outline: root.comicOutline
            snow: root.comicStrong ? 0.95 : 0.55
            tint: root.active ? 0.0 : (root.comicStrong ? 0.15 : 0.05)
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
