"use strict";

// Gestos táctiles compartidos por barra, dock y paneles (ROG Ally y touch).
// Direcciones: deslizar arriba abre apps, abajo Configs rápidas y a los lados
// cambia de escritorio. Un desplazamiento corto no cuenta como gesto.

var SWIPE_THRESHOLD = 36;
// En diagonales gana el eje horizontal para que un deslizamiento lateral con
// algo de desvío vertical no se confunda con abrir apps/Configs.
var HORIZONTAL_BIAS = 0.65;

function direction(startX, startY, x, y, threshold) {
    const limit = Number(threshold) > 0 ? Number(threshold) : SWIPE_THRESHOLD;
    const dx = (Number(x) || 0) - (Number(startX) || 0);
    const dy = (Number(y) || 0) - (Number(startY) || 0);
    if (!isFinite(dx) || !isFinite(dy))
        return "";
    const ax = Math.abs(dx);
    const ay = Math.abs(dy);
    if (Math.max(ax, ay) < limit)
        return "";
    if (ax >= ay * HORIZONTAL_BIAS)
        return dx < 0 ? "left" : "right";
    return dy < 0 ? "up" : "down";
}

function actionForSwipe(dir) {
    switch (String(dir || "")) {
    case "up": return "apps";
    case "down": return "quick";
    case "left": return "workspace-next";
    case "right": return "workspace-prev";
    }
    return "";
}

function workspaceStep(dir) {
    if (dir === "left")
        return 1;
    if (dir === "right")
        return -1;
    return 0;
}

function isDismissSwipe(dir) {
    return dir === "down";
}

if (typeof module !== "undefined" && module && module.exports)
    module.exports = {
        SWIPE_THRESHOLD: SWIPE_THRESHOLD,
        HORIZONTAL_BIAS: HORIZONTAL_BIAS,
        direction: direction,
        actionForSwipe: actionForSwipe,
        workspaceStep: workspaceStep,
        isDismissSwipe: isDismissSwipe
    };
