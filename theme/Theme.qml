pragma Singleton
import QtQuick
import "StyleProfiles.js" as StyleProfiles

// Caparazón — tema central. Todo el look sale de aquí.
QtObject {
    id: theme

    // ── Perfil visual activo ─────────────────────────────────────────────
    // Los perfiles viven en StyleProfiles.js. "caparazon" conserva el aspecto
    // clásico; los estilos inspirados en Ambxst cambian forma, textura,
    // sombra, tipografía y disposición de barra/dock.
    readonly property string profileId: ThemeStyle.profile
    // La forma (barra, dock, esquinas) se puede sobrescribir desde Apariencia
    // → Forma sin cambiar el perfil visual ni la paleta. "auto" respeta la
    // forma propia del perfil.
    // Propiedades string explícitas para que QML registre la dependencia de
    // ThemeStyle aunque su FileView cargue después de crear Theme.
    readonly property string shapeBarPreference: ThemeStyle.shapeBar || "auto"
    readonly property string shapeDockPreference: ThemeStyle.shapeDock || "auto"
    readonly property string shapeCornersPreference: ThemeStyle.shapeCorners || "auto"
    readonly property var shapeOverrides: ({
        bar: theme.shapeBarPreference,
        dock: theme.shapeDockPreference,
        corners: theme.shapeCornersPreference
    })
    readonly property var styleProfile: StyleProfiles.applyShape(
        StyleProfiles.profile(theme.profileId),
        ({ bar: theme.shapeBarPreference,
           dock: theme.shapeDockPreference,
           corners: theme.shapeCornersPreference }))
    readonly property string profileName: theme.styleProfile.name
    readonly property string profileKanji: theme.styleProfile.kanji
    readonly property int roundness: StyleProfiles.roundnessOf(theme.styleProfile)
    // Geometría de esquina del perfil activo: "round" usa radius; "cut"
    // dibuja chaflanes a 45° de `chamfer` px (Lithic y futuros perfiles).
    readonly property string corners: StyleProfiles.cornersOf(theme.styleProfile)
    readonly property int chamfer: StyleProfiles.chamferOf(theme.styleProfile)
    readonly property bool cutCorners: theme.corners === "cut"

    // ── Paleta Material 3 desde matugen (fallback en MatugenPalette) ─────
    // Colores 100% opacos: nada de transparencias. Los tokens llevan prefijo
    // m3 porque QML reserva "onXxx" para manejadores de señales. Si el perfil
    // activo trae colores propios (Frutiger Aqua, Manga, Retro, GNOME...),
    // resuelvePalette los superpone a la paleta dinámica.
    readonly property var basePalette: ({
        surface: MatugenPalette.surface,
        surfaceContainerLowest: MatugenPalette.surfaceContainerLowest,
        surfaceContainerLow: MatugenPalette.surfaceContainerLow,
        surfaceContainer: MatugenPalette.surfaceContainer,
        surfaceContainerHigh: MatugenPalette.surfaceContainerHigh,
        surfaceContainerHighest: MatugenPalette.surfaceContainerHighest,
        fgSurface: MatugenPalette.fgSurface,
        fgSurfaceVariant: MatugenPalette.fgSurfaceVariant,
        outline: MatugenPalette.outline,
        outlineVariant: MatugenPalette.outlineVariant,
        primary: MatugenPalette.primary,
        fgPrimary: MatugenPalette.fgPrimary,
        secondary: MatugenPalette.secondary,
        tertiary: MatugenPalette.tertiary,
        error: MatugenPalette.error,
        errorContainer: MatugenPalette.errorContainer,
        fgErrorContainer: MatugenPalette.fgErrorContainer
    })
    readonly property var m3Colors: StyleProfiles.resolvePalette(theme.styleProfile, theme.basePalette)

    readonly property color m3Surface:                 theme.m3Colors.surface
    readonly property color m3SurfaceContainerLowest:  theme.m3Colors.surfaceContainerLowest
    readonly property color m3SurfaceContainerLow:     theme.m3Colors.surfaceContainerLow
    readonly property color m3SurfaceContainer:        theme.m3Colors.surfaceContainer
    readonly property color m3SurfaceContainerHigh:    theme.m3Colors.surfaceContainerHigh
    readonly property color m3SurfaceContainerHighest: theme.m3Colors.surfaceContainerHighest
    readonly property color m3SurfaceDim:              theme.m3Colors.surfaceDim
    readonly property color m3SurfaceBright:           theme.m3Colors.surfaceBright
    readonly property color m3Background:              theme.m3Colors.background
    readonly property color m3OnSurface:               theme.m3Colors.fgSurface
    readonly property color m3Primary:                 theme.m3Colors.primary
    readonly property color m3Secondary:               theme.m3Colors.secondary
    readonly property color m3OnPrimary:               theme.m3Colors.fgPrimary
    readonly property color m3Tertiary:                theme.m3Colors.tertiary
    readonly property color m3PrimaryContainer:        theme.m3Colors.primaryContainer
    readonly property color m3OnSurfaceVariant:        theme.m3Colors.fgSurfaceVariant
    readonly property color m3Outline:                 theme.m3Colors.outline
    readonly property color m3OutlineVariant:          theme.m3Colors.outlineVariant
    readonly property color m3Error:                   theme.m3Colors.error
    readonly property color m3ErrorContainer:          theme.m3Colors.errorContainer
    readonly property color m3OnErrorContainer:        theme.m3Colors.fgErrorContainer
    readonly property color m3OverBackground:          theme.m3Colors.overBackground
    readonly property color m3Shadow:                  theme.m3Colors.shadow
    readonly property color m3Red:                     theme.m3Colors.red
    readonly property color m3LightRed:                theme.m3Colors.lightRed
    readonly property color m3Green:                   theme.m3Colors.green
    readonly property color m3LightGreen:              theme.m3Colors.lightGreen
    readonly property color m3Blue:                    theme.m3Colors.blue
    readonly property color m3LightBlue:               theme.m3Colors.lightBlue
    readonly property color m3Yellow:                  theme.m3Colors.yellow
    readonly property color m3LightYellow:             theme.m3Colors.lightYellow
    readonly property color m3Cyan:                    theme.m3Colors.cyan
    readonly property color m3LightCyan:               theme.m3Colors.lightCyan
    readonly property color m3Magenta:                 theme.m3Colors.magenta
    readonly property color m3LightMagenta:            theme.m3Colors.lightMagenta

    // Alias que usan los widgets
    readonly property color surface:  m3SurfaceContainer   // relleno de la barra
    readonly property color text:     m3OnSurface
    readonly property color textDim:  m3OnSurfaceVariant
    readonly property color chip:     m3SurfaceContainerHigh
    readonly property color chipHover: m3SurfaceContainerHighest
    readonly property color hairline: m3OutlineVariant

    // ── Superficies resueltas por variante ───────────────────────────────
    // Cada entrada expone kind (solid/linear/radial/halftone), stops con
    // colores ya resueltos, halftone, borde y opacidad. Cambia al cambiar
    // el perfil o la paleta activa.
    readonly property var surfaces: StyleProfiles.resolveSurfaces(theme.styleProfile, theme.m3Colors)

    // Superficies resueltas de un perfil concreto usando la paleta base actual
    // (sin cambiar el tema activo). Un id inválido cae a "caparazon". Útil para
    // tarjetas de vista previa en el selector de estilos.
    function surfacesFor(id) {
        const profile = StyleProfiles.profile(StyleProfiles.normalizeId(id));
        return StyleProfiles.resolveSurfaces(
            profile,
            StyleProfiles.resolvePalette(profile, theme.basePalette));
    }

    function surfaceFor(name) {
        const key = String(name || "card");
        const list = theme.surfaces;
        if (list && list[key])
            return list[key];
        return list ? list.common : ({});
    }

    // Tinta (itemColor) resuelta para una superficie del perfil activo. Los
    // botones la usan para que el texto/icono sobre primary/focus/chip siga
    // el contraste que define el tema (p. ej. blanco en Frutiger Aqua).
    function surfaceItemColor(name) {
        const surface = theme.surfaceFor(name);
        return surface && surface.itemColor ? surface.itemColor : theme.m3OnSurface;
    }

    // ── Tintado de iconos ─────────────────────────────────────────────────
    // Sobre superficie clara el acento de la paleta es un tono profundo (el
    // 40 de M3) y dejaba los iconos pesados sobre el papel. Se lava con la
    // propia superficie: el mismo color de acento, un tono más claro, sin
    // inventar una escala de intensidades. Un solo tinte para todos los
    // iconos y el hover marcado con la tinta fuerte.
    // La decisión sale de la propia paleta, así que un estilo nuevo se
    // adapta solo.
    readonly property bool lightSurface:
        (m3SurfaceContainer.r * 0.299
            + m3SurfaceContainer.g * 0.587
            + m3SurfaceContainer.b * 0.114) > 0.5
    readonly property real iconTintWash: 0.30
    readonly property real iconTintWashLightHover: 0.50
    readonly property color colorMixHoverLight: {
        const wash = theme.iconTintWashLightHover;
        return Qt.rgba(
            m3Primary.r * (1 - wash) + m3SurfaceContainer.r * wash,
            m3Primary.g * (1 - wash) + m3SurfaceContainer.g * wash,
            m3Primary.b * (1 - wash) + m3SurfaceContainer.b * wash,
            1);
    }
    readonly property color iconTint: {
        if (!lightSurface)
            return m3OnSurface;
        const wash = theme.iconTintWash;
        return Qt.rgba(
            m3Primary.r * (1 - wash) + m3SurfaceContainer.r * wash,
            m3Primary.g * (1 - wash) + m3SurfaceContainer.g * wash,
            m3Primary.b * (1 - wash) + m3SurfaceContainer.b * wash,
            1);
    }
    readonly property color iconTintMuted: lightSurface ? iconTint : m3OnSurfaceVariant
    readonly property color iconTintHover: lightSurface ? colorMixHoverLight : m3OnSurface

    // ── Elevación ────────────────────────────────────────────────────────
    // Sombra M3 del perfil activo. No es un color de superficie: se aplica
    // con MultiEffect detrás de la barra. Caparazón conserva la difuminada de
    // siempre; Dotsquared/Retro usan un desplazamiento duro sin blur.
    readonly property color shadowColor: theme.styleProfile.shadows.color || "#000000"
    // Color de las cuñas de las esquinas de pantalla (Ambxst usa negro de
    // bisel; aquí sale de la sombra del perfil para no fijar un hex).
    readonly property color screenCornerColor: theme.shadowColor
    readonly property real shadowOpacity: theme.styleProfile.shadows.opacity
    readonly property real shadowBlur: theme.styleProfile.shadows.blur
    readonly property int shadowOffsetY: theme.styleProfile.shadows.offsetY
    readonly property int shadowOffsetX: theme.styleProfile.shadows.offsetX
    // Aire extra de la ventana para que la sombra no se recorte. No se ve:
    // la ventana es transparente y el mask sólo deja clicable la barra.
    readonly property int   shadowPad:     12

    // ── Glow del escritorio activo ───────────────────────────────────────
    // Halo suave alrededor del kanji enfocado (MultiEffect, sin cápsula).
    readonly property color glowColor:   m3Primary
    readonly property real  glowOpacity: 1.0
    readonly property real  glowBlur:    0.65   // 0..1 (MultiEffect)
    readonly property int   glowMax:     32
    readonly property int   glowPad:     14      // aire para que no se recorte

    // ── Disposición de barra y dock según el perfil ──────────────────────
    readonly property var barStyle: theme.styleProfile.bar
    readonly property var dockStyle: theme.styleProfile.dock
    readonly property string barShape: theme.barStyle.shape
    readonly property string dockVariant: theme.dockStyle.variant

    // ── Métricas ─────────────────────────────────────────────────────────
    readonly property int barHeight: 40     // alto de la barra visible
    readonly property int dockHeight: 52    // alto del dock visible
    // Franja sensible más ancha que antes para que un dedo pueda revelar la
    // barra o el dock en la pantalla táctil de la ROG Ally.
    readonly property int dockHotEdge: 16   // franja sensible en el borde inferior
    readonly property int barHotEdge: 16    // franja sensible de la barra dinámica
    // Margen alrededor de la barra/dock para ocultarse cuando una ventana
    // abierta o en movimiento se acerca a su zona. Cero: primero tiene que
    // tocar/invadir la zona visible; antes se ocultaba en cuanto se acercaba.
    readonly property int smartHideMargin: 0
    readonly property int radius:    theme.roundness  // radio inferior (convexo)
    readonly property int radiusTop: theme.roundness === 0 ? 0 : theme.roundness + 2
    readonly property int radiusSmall: theme.roundness === 0 ? 0 : Math.max(theme.roundness - 4, 4)
    readonly property int radiusLarge: theme.roundness === 0 ? 0 : theme.roundness + 4
    readonly property int radiusCard:  theme.roundness
    readonly property int radiusPill:  theme.roundness === 0 ? 0 : Math.round(theme.roundness * 0.75)
    readonly property int padH:      14     // padding lateral
    // Barra flotante: fracción del ancho del monitor que ocupa.
    // 1.0 = ancho completo; 0.88 = deja aire a los lados.
    readonly property real barWidthFrac: 0.88

    // ── Animación ────────────────────────────────────────────────────────
    readonly property int durFast: 130
    readonly property int dur:     220
    // Milisegundos de gracia antes de volver a apartar el dock: para que no
    // se esconda mientras el ratón va hacia la barra.
    readonly property int dockHideGrace: 600
    // Igual para la barra: no se aparta mientras el ratón va hacia ella.
    readonly property int barHideGrace: 600
    // Tras un toque en el filo, la barra o el dock se quedan visibles este
    // tiempo para poder pulsar sus botones sin depender del hover del ratón.
    readonly property int touchRevealHold: 6000
    // Distancia mínima de un gesto táctil para abrir apps/Configs o cambiar
    // de escritorio en la barra y el dock.
    readonly property int touchSwipeThreshold: 48

    // ── Tipografía ───────────────────────────────────────────────────────
    // El perfil caparazon conserva el aspecto de siempre. Su serif por defecto
    // sigue siendo el histórico (readonly property string fontSerif: "Noto Serif")
    // y los demás perfiles pueden cambiarlo desde StyleProfiles.js.
    readonly property string fontUI:   theme.styleProfile.fonts.family || "Noto Sans Display"
    readonly property string fontSerif: theme.styleProfile.fonts.serif || "Noto Serif"
    readonly property string fontJP:   theme.styleProfile.fonts.jp || "Noto Sans CJK JP"
    readonly property int fontPx:      theme.styleProfile.fonts.size || 13
}
