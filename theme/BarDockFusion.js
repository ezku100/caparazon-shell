"use strict";

// Reglas de la barra unificada: el dock vive dentro de la misma línea que
// la barra cuando ambos comparten borde, en lugar de superponerse o apilarse.

function sameEdge(barPosition, dockPosition, dockVariant, marea) {
    if (marea === true)
        return false;
    if (String(barPosition || "") !== String(dockPosition || ""))
        return false;
    const variant = String(dockVariant || "default");
    return variant === "default" || variant === "integrated";
}

function inlineRoom(leftEnd, rightStart, centerWidth, gap) {
    const left = Math.max(0, Number(leftEnd) || 0);
    const right = Math.max(0, Number(rightStart) || 0);
    const center = Math.max(0, Number(centerWidth) || 0);
    const spacing = Math.max(0, Number(gap) || 0);
    return Math.max(0, Math.floor(right - left - center - spacing));
}

function inlineDockWidth(naturalWidth, room) {
    const natural = Math.max(0, Number(naturalWidth) || 0);
    const available = Math.max(0, Number(room) || 0);
    return Math.min(natural, available);
}

if (typeof module !== "undefined" && module && module.exports)
    module.exports = {
        sameEdge: sameEdge,
        inlineRoom: inlineRoom,
        inlineDockWidth: inlineDockWidth
    };
