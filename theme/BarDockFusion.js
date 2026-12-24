"use strict";

// Cálculos puros para unir la barra y el dock cuando comparten borde.

function sameEdge(barPosition, dockPosition, dockVariant, marea) {
    if (marea === true)
        return false;
    if (String(barPosition || "") !== String(dockPosition || ""))
        return false;
    return String(dockVariant || "default") === "default";
}

function barEdgeInset(shape, frame, frameThickness, marea) {
    if (marea === true)
        return 0;
    if (shape === "lip")
        return 0;
    if (shape === "pill")
        return 4;
    const raw = Number(frameThickness);
    const border = isFinite(raw) && raw > 0
        ? Math.min(Math.round(raw), 4) : 0;
    if (shape === "contained" && frame === true && border > 0)
        return border;
    return 4;
}

function barGeometry(screenWidth, barWidthFrac) {
    const width = Math.max(0, Number(screenWidth) || 0);
    const frac = Number(barWidthFrac);
    const fraction = isFinite(frac) && frac > 0 && frac <= 1 ? frac : 1;
    const side = Math.round(width * (1 - fraction) / 2);
    return {
        side: side,
        width: Math.max(0, width - 2 * side)
    };
}

function geometry(info) {
    const sw = Math.max(0, Number(info.screenWidth) || 0);
    const sh = Math.max(0, Number(info.screenHeight) || 0);
    const position = String(info.position || "top");
    const vertical = position === "left" || position === "right";
    const bh = Math.max(0, Number(info.barHeight) || 0);
    const dh = Math.max(0, Number(info.dockHeight) || 0);
    const inset = Math.max(0, Number(info.barInset) || 0);
    const dockWidth = Math.max(0, Number(info.dockWidth) || 0);
    const dockLength = Math.max(0,
        Number(info.dockCollapsedLength) || dockWidth);
    const bar = barGeometry(sw, info.barWidthFrac);

    let bx;
    let by;
    let bw;
    let bheight;
    if (vertical) {
        bw = bh;
        bheight = sh;
        by = 0;
        bx = position === "left" ? inset : sw - inset - bw;
    } else {
        bw = bar.width;
        bheight = bh;
        bx = bar.side;
        by = position === "top" ? inset : sh - inset - bheight;
    }

    let dx;
    let dy;
    let dw;
    let dheight;
    if (vertical) {
        dw = dh;
        dheight = dockWidth;
        dx = position === "left" ? bx + bw : bx - dw;
        dy = Math.round((sh - dockLength) / 2);
    } else {
        dw = dockWidth;
        dheight = dh;
        dx = Math.round((sw - dw) / 2);
        dy = position === "top" ? by + bheight : by - dheight;
    }

    const left = Math.min(bx, dx);
    const top = Math.min(by, dy);
    const right = Math.max(bx + bw, dx + dw);
    const bottom = Math.max(by + bheight, dy + dheight);

    return {
        barX: bx,
        barY: by,
        barWidth: bw,
        barHeight: bheight,
        dockX: dx,
        dockY: dy,
        dockWidth: dw,
        dockHeight: dheight,
        unionX: left,
        unionY: top,
        unionWidth: Math.max(0, right - left),
        unionHeight: Math.max(0, bottom - top),
        barOriginX: bx - left,
        barOriginY: by - top,
        dockOriginX: dx - left,
        dockOriginY: dy - top
    };
}

function dockMargin(info) {
    if (!info.active || info.barAnchored || !info.barRevealed)
        return 0;
    return (Number(info.barHeight) || 0)
        + Math.max(0, Number(info.barInset) || 0);
}

function barMargin(info) {
    if (!info.active || info.barAnchored || !info.dockAnchored)
        return 0;
    const depth = info.barRevealed
        ? (Number(info.barHeight) || 0)
            + Math.max(0, Number(info.barInset) || 0)
        : 0;
    return -(depth + (Number(info.dockHeight) || 0));
}

if (typeof module !== "undefined" && module && module.exports)
    module.exports = {
        sameEdge: sameEdge,
        barEdgeInset: barEdgeInset,
        barGeometry: barGeometry,
        geometry: geometry,
        dockMargin: dockMargin,
        barMargin: barMargin
    };
