.pragma library

// Cálculo puro del reparto de espacio de la Barra dock.
//
// El orden de prioridad es deliberado:
//   1. La tira de apps del centro conserva su sitio (si no cabe, se colapsa
//      a un botón de desbordamiento «⋯»).
//   2. La música se encoge: completa -> mini -> oculta.
//   3. La bandeja se pliega.
//   4. Los iconos de estado inactivos se ocultan.
//   5. La fecha se reduce a la hora.
//
// Se trabaja en píxeles a lo largo del eje de la barra (horizontal: ancho
// visible; vertical: alto visible). Las medidas de cada pieza son las que
// declaran los componentes reales de la barra.

var defaultItemSize = 36;
var defaultItemSpacing = 5;
var defaultOverflowSize = 36;

function stripFull(count, itemSize, itemSpacing) {
    const n = Math.max(0, Math.floor(Number(count) || 0));
    if (n <= 0)
        return 0;
    return n * itemSize + (n - 1) * itemSpacing;
}

// Cuántas apps caben en `maxLength` reservando el botón «⋯» cuando sobran.
function stripPlan(count, maxLength, itemSize, itemSpacing, overflowSize) {
    const n = Math.max(0, Math.floor(Number(count) || 0));
    const size = itemSize || defaultItemSize;
    const gap = itemSpacing !== undefined ? itemSpacing : defaultItemSpacing;
    const overflow = overflowSize || defaultOverflowSize;
    if (n <= 0)
        return { length: 0, visibleCount: 0, overflow: false };

    const full = stripFull(n, size, gap);
    if (full <= maxLength + 0.01)
        return { length: full, visibleCount: n, overflow: false };

    // n apps visibles + el botón «⋯»: (visible + 1) piezas y `visible` huecos.
    if (maxLength < overflow)
        return { length: 0, visibleCount: 0, overflow: false };
    const available = maxLength - overflow;
    let visible = Math.floor(available / (size + gap));
    if (visible < 0)
        visible = 0;
    if (visible > n)
        visible = n;
    const length = visible * size + overflow + visible * gap;
    return { length: length, visibleCount: visible, overflow: true };
}

// Plan de contingencia de la tira: antes de esconder apps en el «⋯» los
// iconos se encogen por pasos (36 -> 32 -> 28, con el hueco acompañando).
// Sólo cuando ni al tamaño mínimo caben todas aparece el desbordamiento,
// y entonces se elige el tamaño que más apps deja a la vista.
// `maxVisible` (0 = sin límite) es el máximo que el usuario quiere ver:
// con límite, el «⋯» aparece aunque cupieran más encogiendo.
function stripPlanAdaptive(count, maxLength, itemSize, itemSpacing,
        maxVisible) {
    const n = Math.max(0, Math.floor(Number(count) || 0));
    const baseSize = itemSize || defaultItemSize;
    const baseGap = itemSpacing !== undefined
        ? itemSpacing : defaultItemSpacing;
    const cap = Math.floor(Number(maxVisible) || 0);
    const target = cap > 0 ? Math.min(n, cap) : n;

    const steps = [];
    for (let size = baseSize, gap = baseGap, i = 0; i < 3; ++i) {
        steps.push({ size: size, gap: gap });
        size = Math.max(28, size - 4);
        gap = Math.max(3, gap - 1);
    }

    if (n <= 0)
        return { length: 0, visibleCount: 0, overflow: false,
            itemSize: baseSize, itemSpacing: baseGap };

    // ¿Caben las que se quieren ver (con «⋯» si sobran) a algún tamaño?
    for (let i = 0; i < steps.length; ++i) {
        const step = steps[i];
        const length = n > target
            ? target * step.size + step.size + target * step.gap
            : stripFull(target, step.size, step.gap);
        if (length <= maxLength + 0.01)
            return { length: length, visibleCount: target,
                overflow: n > target, itemSize: step.size,
                itemSpacing: step.gap };
    }

    // Ni al mínimo caben: el tamaño que más apps deje visibles manda.
    let best = null;
    for (let i = 0; i < steps.length; ++i) {
        const step = steps[i];
        const candidate = stripPlan(n, maxLength, step.size, step.gap,
            step.size);
        if (candidate.visibleCount > target)
            candidate.visibleCount = target;
        candidate.length = candidate.visibleCount * step.size
            + step.size + candidate.visibleCount * step.gap;
        candidate.itemSize = step.size;
        candidate.itemSpacing = step.gap;
        if (!best || candidate.visibleCount > best.visibleCount)
            best = candidate;
    }
    if (maxLength < best.itemSize)
        return { length: 0, visibleCount: 0, overflow: false,
            itemSize: best.itemSize, itemSpacing: best.itemSpacing };
    return best;
}

function statusLength(count, itemLength, spacing) {
    const n = Math.max(0, Math.floor(Number(count) || 0));
    return n > 0 ? n * itemLength + (n - 1) * spacing : 0;
}

function plan(input) {
    const length = Math.max(0, Number(input.length) || 0);
    const margin = Number(input.margin) || 0;
    const clusterGap = input.clusterGap !== undefined
        ? Number(input.clusterGap) : 14;

    const launcher = Number(input.launcher) || 0;
    const workspaces = Number(input.workspaces) || 0;
    const clockFull = Number(input.clockFull) || 0;
    const clockCompact = Number(input.clockCompact) || 0;
    const itemGap = input.itemGap !== undefined ? Number(input.itemGap) : 14;

    const hasTrack = input.hasTrack === true;
    const musicFull = Number(input.musicFull) || 0;
    const musicMini = Number(input.musicMini) || 0;

    const trayCount = Math.max(0, Math.floor(Number(input.trayCount) || 0));
    // Horizontal: ancho = iconos 26 + huecos 2 + chevron 22 + aire 12;
    // vertical: alto = iconos 26 + huecos 2 + chevron 26 + aire 12.
    // Se redondea al alza para no prometer más sitio del que ocupa.
    const trayExpanded = trayCount > 0
        ? (input.trayExpanded !== undefined
            ? Number(input.trayExpanded)
            : trayCount * 28 + 38)
        : 0;
    const trayCollapsedLen = trayCount > 0
        ? (input.trayCollapsed !== undefined
            ? Number(input.trayCollapsed) : 26)
        : 0;
    const trayGap = trayCount > 0 ? (input.trayGap !== undefined
        ? Number(input.trayGap) : 16) : 0;

    const statusItemLen = Number(input.statusItemLen) || 28;
    const statusSpacing = input.statusSpacing !== undefined
        ? Number(input.statusSpacing) : 4;
    const statusAll = Math.max(0, Math.floor(Number(input.statusAll) || 0));
    const statusActive = Math.max(0,
        Math.floor(Number(input.statusActive) || 0));

    const centerCount = Math.max(0,
        Math.floor(Number(input.centerCount) || 0));
    const itemSize = input.itemSize !== undefined
        ? Number(input.itemSize) : defaultItemSize;
    const itemSpacing = input.itemSpacing !== undefined
        ? Number(input.itemSpacing) : defaultItemSpacing;
    const overflowSize = input.overflowSize !== undefined
        ? Number(input.overflowSize) : defaultOverflowSize;
    const maxVisible = Math.max(0,
        Math.floor(Number(input.maxVisible) || 0));
    // En pantallas grandes la tira puede crecer más allá del centro
    // geométrico aprovechando el lado que menos ocupa, desplazándose
    // hacia él. En resoluciones pequeñas se conserva el reparto
    // simétrico de siempre.
    const expandCenter = input.expandCenter === true;

    function leftWidth(musicState, dateCompact) {
        let width = launcher + itemGap + workspaces + itemGap
            + (dateCompact ? clockCompact : clockFull);
        if (hasTrack && musicState !== "hidden") {
            width += itemGap
                + (musicState === "complete" ? musicFull : musicMini);
        }
        return width;
    }

    function rightWidth(trayCollapsed, hideInactive) {
        const statusCount = hideInactive ? statusActive : statusAll;
        return (trayCollapsed ? trayCollapsedLen : trayExpanded)
            + trayGap
            + statusLength(statusCount, statusItemLen, statusSpacing);
    }

    // El centro se queda con lo que necesita hasta dejar a ambos lados el
    // mínimo imprescindible (sin música, bandeja plegada, estados activos y
    // hora sin fecha). Si ni así cabe, la tira de apps colapsa a «⋯».
    const minLeft = leftWidth("hidden", true);
    const minRight = rightWidth(true, true);
    const minSide = Math.max(minLeft, minRight);
    const maxCenter = Math.max(0, expandCenter
        ? length - 2 * margin - 2 * clusterGap - minLeft - minRight
        : length - 2 * margin - 2 * clusterGap - 2 * minSide);
    const strip = stripPlanAdaptive(centerCount, maxCenter, itemSize,
        itemSpacing, maxVisible);
    const centerLength = strip.length;
    // Posición de la tira: centrada si cabe así; con expansión se
    // desplaza lo justo para no pisar ningún grupo lateral mínimo.
    const stripStartMin = margin + minLeft + clusterGap;
    const stripStartMax = length - margin - minRight - clusterGap
        - centerLength;
    const stripStart = expandCenter
        ? Math.max(stripStartMin,
            Math.min(stripStartMax, (length - centerLength) / 2))
        : (length - centerLength) / 2;
    const centerOffset = stripStart + centerLength / 2;
    const leftCapacity = stripStart - margin - clusterGap;
    const rightCapacity = length - margin - stripStart - centerLength
        - clusterGap;
    const sideCapacity = Math.min(leftCapacity, rightCapacity);

    let music = hasTrack ? "complete" : "hidden";
    let trayCollapsed = false;
    let hideInactive = false;
    let dateCompact = false;

    function fits() {
        return leftWidth(music, dateCompact) <= leftCapacity + 0.5
            && rightWidth(trayCollapsed, hideInactive)
                <= rightCapacity + 0.5;
    }

    // Prioridad: música -> bandeja -> estados inactivos -> fecha.
    if (!fits() && hasTrack) {
        music = "mini";
        if (!fits())
            music = "hidden";
    }
    if (!fits())
        trayCollapsed = true;
    if (!fits())
        hideInactive = true;
    if (!fits())
        dateCompact = true;

    return {
        centerLength: centerLength,
        overflow: strip.overflow,
        visibleApps: strip.visibleCount,
        hiddenApps: Math.max(0, centerCount - strip.visibleCount),
        itemSize: strip.itemSize,
        itemSpacing: strip.itemSpacing,
        music: music,
        trayCollapsed: trayCollapsed,
        hideInactiveStatus: hideInactive,
        dateCompact: dateCompact,
        sideCapacity: sideCapacity,
        leftCapacity: leftCapacity,
        rightCapacity: rightCapacity,
        centerOffset: centerOffset,
        leftLength: leftWidth(music, dateCompact),
        rightLength: rightWidth(trayCollapsed, hideInactive)
    };
}
