// Ajuste del dock al monitor: tamaño elegido por el usuario + auto-fit.
//
// El dock nunca debe salirse de la pantalla aunque se acumulen apps abiertas
// o ancladas. `visualScale` aplica el tamaño pedido (compacto/normal/grande)
// y lo reduce solo si el contenido no cabe en el largo disponible.

"use strict";

function normalizeScale(value) {
    var scale = Number(value);
    if (!isFinite(scale) || scale < 0.75 || scale > 1.25)
        return 1.0;
    return scale;
}

function availableLength(screenWidth, screenHeight, vertical, shadowPad) {
    var total = Number(vertical ? screenHeight : screenWidth);
    if (!isFinite(total) || total <= 0)
        total = vertical ? 1080 : 1920;
    var pad = Number(shadowPad);
    if (!isFinite(pad) || pad < 0)
        pad = 12;
    return Math.max(180, total - 2 * pad - 24);
}

function fitScale(naturalLength, available, userScale) {
    var length = Number(naturalLength);
    if (!isFinite(length) || length <= 0)
        return 1.0;
    var wanted = normalizeScale(userScale);
    var room = Number(available);
    if (!isFinite(room) || room <= 0)
        return wanted;
    return Math.min(1.0, room / (length * wanted));
}

function visualScale(naturalLength, available, userScale) {
    return normalizeScale(userScale) * fitScale(naturalLength, available, userScale);
}

function targetLength(naturalLength, available, userScale, minimum) {
    var length = Number(naturalLength);
    if (!isFinite(length) || length <= 0)
        return Math.max(0, Number(minimum) || 0);
    var room = Number(available);
    var scaled = length * visualScale(length, room, userScale);
    var base = Math.max(Number(minimum) || 0, scaled);
    if (isFinite(room) && room > 0)
        base = Math.min(room, base);
    return Math.max(1, Math.round(base));
}

if (typeof module !== "undefined" && module && module.exports) {
    module.exports = {
        normalizeScale: normalizeScale,
        availableLength: availableLength,
        fitScale: fitScale,
        visualScale: visualScale,
        targetLength: targetLength
    };
}
