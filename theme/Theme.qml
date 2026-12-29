pragma Singleton
import QtQuick

// Caparazón — tema central. Todo el look sale de aquí.
QtObject {
    id: theme

    // ── Paleta Material 3 desde matugen (fallback en MatugenPalette) ─────
    // La paleta es opaca. La única excepción son las tarjetas interiores
    // (`chip`/`chipHover`) en Liquid Glass, que dejan pasar un poco de cristal.
    // Los tokens llevan prefijo m3 porque QML reserva "onXxx" para manejadores
    // de señales.
    readonly property color m3Surface:                 MatugenPalette.surface
    readonly property color m3SurfaceContainerLow:     MatugenPalette.surfaceContainerLow
    readonly property color m3SurfaceContainer:        MatugenPalette.surfaceContainer
    readonly property color m3SurfaceContainerHigh:    MatugenPalette.surfaceContainerHigh
    readonly property color m3SurfaceContainerHighest: MatugenPalette.surfaceContainerHighest
    readonly property color m3OnSurface:               MatugenPalette.fgSurface
    readonly property color m3Primary:                 MatugenPalette.primary
    readonly property color m3Secondary:               MatugenPalette.secondary
    readonly property color m3OnPrimary:               MatugenPalette.fgPrimary
    readonly property color m3Tertiary:                MatugenPalette.tertiary
    readonly property color m3OnSurfaceVariant:        MatugenPalette.fgSurfaceVariant
    readonly property color m3Outline:                 MatugenPalette.outline
    readonly property color m3OutlineVariant:          MatugenPalette.outlineVariant
    readonly property color m3Error:                   MatugenPalette.error
    readonly property color m3ErrorContainer:          MatugenPalette.errorContainer
    readonly property color m3OnErrorContainer:        MatugenPalette.fgErrorContainer

    // Estilo de color cristal líquido: barra, dock, menú y submenú sustituyen
    // su superficie por el shader LiquidGlass con los colores de esta paleta.
    readonly property bool liquidGlass: ThemeStyle.style === "liquid-glass"
        || ThemeStyle.style === "vidrio-mamba"
        || ThemeStyle.style === "cristal-anime"
        || ThemeStyle.style === "mamba-anime"
        || ThemeStyle.style === "neon"
    readonly property bool neonGlass:
        ThemeStyle.style === "neon"
    readonly property bool animeGlass:
        ThemeStyle.style === "cristal-anime"
        || ThemeStyle.style === "mamba-anime"
    // Estilo pixel: contorno escalonado, bisel y tramado por shader.
    readonly property bool pixel: ThemeStyle.style === "pixel"
        || ThemeStyle.style === "pixel-mamba"
    // Estilo acuarela: lavado, pigmento y tinta por shader.
    readonly property bool acuarela: ThemeStyle.style === "acuarela"
        || ThemeStyle.style === "acuarela-mamba"
    // Estilo terminal CRT: fósforo, scanlines y rejilla por shader.
    readonly property bool crt: ThemeStyle.style === "crt"
    // Estilo tela: tejido, acolchado y costura por shader.
    readonly property bool tela: ThemeStyle.style === "tela"
        || ThemeStyle.style === "tela-mamba"
    // Estilo nebulosa: gas y estrellas por shader.
    readonly property bool nebula: ThemeStyle.style === "nebula"
        || ThemeStyle.style === "nebula-mamba"
    // Estilo nevada: copos animados y escarcha por shader.
    readonly property bool nevada: ThemeStyle.style === "nevada"
        || ThemeStyle.style === "nevada-mamba"
    // Familia opaca con contorno (Cómic, Pixel, Acuarela, CRT y Tela): sombra dura, tarjetas
    // opacas y sin filo de énfasis. El shader concreto lo elige cada
    // superficie mirando `pixel` antes que `comic`.
    readonly property bool comic: ThemeStyle.style === "comic" || ThemeStyle.style === "tinta-mamba"
        || ThemeStyle.style === "pixel" || ThemeStyle.style === "pixel-mamba"
        || ThemeStyle.style === "acuarela" || ThemeStyle.style === "acuarela-mamba"
        || ThemeStyle.style === "crt"
        || ThemeStyle.style === "tela" || ThemeStyle.style === "tela-mamba"
        || ThemeStyle.style === "nebula" || ThemeStyle.style === "nebula-mamba"
        || ThemeStyle.style === "nevada" || ThemeStyle.style === "nevada-mamba"

    // Alias que usan los widgets
    readonly property color surface:  m3SurfaceContainer   // relleno de la barra
    readonly property color text:     m3OnSurface
    readonly property color textDim:  m3OnSurfaceVariant
    // Tarjetas interiores (filas, paneles de Configs, chips, rail, botones):
    // en Liquid Glass llevan una ligera transparencia para integrarse con el
    // cristal animado que tienen detrás; en el resto de estilos van opacas.
    // `surface` no se toca porque es la máscara alfa de la silueta del shader.
    readonly property real glassCardAlpha: liquidGlass ? 0.72 : 1.0
    readonly property real glassCardHoverAlpha: liquidGlass ? 0.84 : 1.0
    readonly property color chip: Qt.rgba(
        m3SurfaceContainerHigh.r,
        m3SurfaceContainerHigh.g,
        m3SurfaceContainerHigh.b,
        glassCardAlpha)
    readonly property color chipHover: Qt.rgba(
        m3SurfaceContainerHighest.r,
        m3SurfaceContainerHighest.g,
        m3SurfaceContainerHighest.b,
        glassCardHoverAlpha)
    readonly property color hairline: m3OutlineVariant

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
    // Sombra M3: negra, difusa y proyectada hacia abajo. No es un color de
    // superficie: se aplica con MultiEffect detrás de la barra.
    readonly property color shadowColor:   "#000000"
    readonly property real  shadowOpacity: 0.30
    // Filo de énfasis de la shell (barra, dock, menú y submenú): grosor y
    // color se eligen en Configs (ShellLayout). Sin color propio, el acento
    // de la paleta.
    readonly property real  shellOutlineWidth: ShellLayout.shellBorderWidth
    readonly property color shellOutlineColor:
        ShellLayout.shellBorderCustomColor !== ""
            ? ShellLayout.shellBorderCustomColor : m3Primary
    readonly property real  shadowBlur:    0.45   // 0..1 (MultiEffect)
    readonly property int   shadowOffsetY: 2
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

    // ── Métricas ─────────────────────────────────────────────────────────
    readonly property int barHeight: 40     // alto de la barra visible
    readonly property int dockHeight: 52    // alto del dock visible
    // Aire a cada lado entre los elementos del dock y el cristal en
    // Cápsula: el rectángulo redondeado muestra el aire que el labio
    // cóncavo de Caparazón disimulaba. Queda al mismo padding lateral que
    // la barra (Theme.padH).
    readonly property int dockPadCapsule: 14
    readonly property int dockHotEdge: 6    // franja sensible en el borde inferior
    readonly property int barHotEdge: 6     // franja sensible de la barra dinámica
    // En el estilo Retro todo lleva esquinas rectas: los tokens de radio
    // valen 0 (ShellLayout resuelve sin import, como MatugenPalette).
    readonly property int radius:    ShellLayout.shellRetro ? 0 : 16
    readonly property int radiusTop: 18     // radio superior INVERTIDO (cóncavo): nace del borde
    // Estilos Cápsula: rectángulo redondeado común a barra y dock. Radio de
    // las cuatro esquinas y aire por defecto respecto al filo cuando flotan
    // (las opciones que se ofrecen viven en ShellLayout.floatingGapOptions).
    // En Retro la silueta es la misma con las cuatro esquinas a 0.
    readonly property int capsuleRadius: ShellLayout.shellRetro ? 0 : 16
    readonly property int floatingGap: 10
    readonly property int padH:      14     // padding lateral
    // Barra flotante: fracción del ancho del monitor que ocupa.
    // 1.0 = ancho completo; 0.88 = deja aire a los lados.
    readonly property real barWidthFrac: 0.88

    // ── Animación ────────────────────────────────────────────────────────
    readonly property int durFast: GameMode.active ? 0 : 130
    readonly property int dur:     GameMode.active ? 0 : 220
    // Milisegundos de gracia antes de volver a apartar el dock: para que no
    // se esconda mientras el ratón va hacia la barra.
    readonly property int dockHideGrace: 600
    // Igual para la barra: no se aparta mientras el ratón va hacia ella.
    readonly property int barHideGrace: 600

    // ── Tipografía ───────────────────────────────────────────────────────
    readonly property string fontUI:   "Noto Sans Display"
    readonly property string fontSerif: "Noto Serif"
    readonly property string fontJP:   "Noto Sans CJK JP"
    readonly property int fontPx:      13
}
