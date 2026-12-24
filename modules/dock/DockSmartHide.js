// Estados del dock inteligente.
//
// El dock está oculto por defecto y sale al acercar el puntero al borde donde
// vive (inferior, superior, izquierda o derecha); se puede usar encima de
// cualquier ventana y se retira al dejarlo. El modo anclado se elige en
// Configs de Caparazón Shell: visible y reservando su franja, como el dock de
// siempre. Los lados izquierdo y derecho lo convierten en una columna.
//
// Aquí sólo vive el cálculo: qué estado corresponde a cada situación, dónde
// queda la zona clicable y cuánto espacio reserva el dock. Sin QML, para que
// se pueda comprobar con node.
//
// Las coordenadas son las de la ventana del dock: a lo ancho ocupa toda la
// pantalla cuando está arriba/abajo, y a lo alto cuando está en un lado.

function stateFor(dockPinned, pointerOnDock) {
    if (dockPinned) {
        return "anchored";
    }
    return pointerOnDock ? "revealed" : "hidden";
}

// Modo inteligente: anclado sigue fijo; si no, se revela al pasar el ratón,
// se oculta cuando una ventana se acerca a su zona y se queda visible en un
// escritorio sin ventanas cercanas (modo "dodge windows").
function smartStateFor(dockPinned, pointerOnDock, nearWindow) {
    if (dockPinned) {
        return "anchored";
    }
    if (pointerOnDock) {
        return "revealed";
    }
    return nearWindow ? "hidden" : "revealed";
}

// Rectángulo visible del dock en coordenadas de la pantalla, centrado a lo
// largo del borde donde vive.
function bodyRect(metrics) {
    var e = edges(metrics);
    var screenWidth = Number(metrics.screenWidth) || Number(metrics.surfaceWidth) || 0;
    var screenHeight = Number(metrics.screenHeight) || Number(metrics.surfaceHeight) || 0;
    var thickness = Number(metrics.dockThickness) || 0;
    var length = Number(metrics.dockLength) || 0;

    if (e.vertical) {
        var y = Math.round((screenHeight - length) / 2);
        return {
            x: e.left ? 0 : screenWidth - thickness,
            y: y,
            width: thickness,
            height: length,
        };
    }
    var x = Math.round((screenWidth - length) / 2);
    return {
        x: x,
        y: e.top ? 0 : screenHeight - thickness,
        width: length,
        height: thickness,
    };
}

// ¿La ventana pertenece a esta pantalla y está visible (no minimizada ni en
// otro escritorio)?
function windowMatches(metrics, win) {
    if (!win || typeof win !== "object") {
        return false;
    }
    if (win.minimized === true || win.visible === false) {
        return false;
    }
    var screenName = String(metrics.screenName || "");
    var winOutput = String(win.output || "");
    return !screenName || !winOutput || winOutput === screenName;
}

function windowNear(metrics, win, margin) {
    if (!windowMatches(metrics, win)) {
        return false;
    }
    var x = Number(win.x);
    var y = Number(win.y);
    var width = Number(win.width);
    var height = Number(win.height);
    if (!isFinite(x) || !isFinite(y) || !isFinite(width) || !isFinite(height)) {
        return false;
    }
    if (width <= 0 || height <= 0) {
        return false;
    }

    var pad = margin === undefined ? 24 : Number(margin);
    if (!isFinite(pad)) {
        pad = 0;
    }
    var rect = bodyRect(metrics);
    return x < rect.x + rect.width + pad
        && x + width > rect.x - pad
        && y < rect.y + rect.height + pad
        && y + height > rect.y - pad;
}

function anyWindowNear(metrics, windows, margin) {
    if (!Array.isArray(windows) || windows.length === 0) {
        return false;
    }
    for (var i = 0; i < windows.length; ++i) {
        if (windowNear(metrics, windows[i], margin)) {
            return true;
        }
    }
    return false;
}

// Qué borde ocupa y sobre qué eje se extiende.
function edges(metrics) {
    var position = metrics.position || "bottom";
    var vertical = position === "left" || position === "right";
    return {
        position: position,
        vertical: vertical,
        left: position === "left",
        right: position === "right",
        top: position === "top",
        bottom: position === "bottom",
    };
}

// Posición del dock a lo largo de su eje: centrado en la pantalla.
function alongOffset(metrics) {
    var axis = edges(metrics).vertical ? metrics.surfaceHeight : metrics.surfaceWidth;
    return Math.round((axis - metrics.dockLength) / 2);
}

// Rectángulo de la parte visible del dock (cuerpo o franja sensible),
// relativo a la ventana. El cuerpo se pega al filo y el aire de la sombra
// queda del lado de dentro.
function maskRect(state, metrics) {
    var e = edges(metrics);
    var along = alongOffset(metrics);
    var length = metrics.dockLength;
    var thickness = metrics.dockThickness;
    var hot = metrics.hotEdge;

    if (state === "hidden") {
        if (e.vertical) {
            return {
                x: e.left ? 0 : metrics.surfaceWidth - hot,
                y: along,
                width: hot,
                height: length,
            };
        }
        return {
            x: along,
            y: e.top ? 0 : metrics.surfaceHeight - hot,
            width: length,
            height: hot,
        };
    }

    if (e.vertical) {
        return {
            x: e.left ? 0 : metrics.surfaceWidth - thickness,
            y: along,
            width: thickness,
            height: length,
        };
    }
    return {
        x: along,
        y: e.top ? 0 : metrics.shadowPad,
        width: length,
        height: thickness,
    };
}

// Distancia que recorre el dock para salirse de la pantalla (la misma en los
// cuatro bordes: atraviesa su grosor más el aire de la sombra).
function dockOffset(state, metrics) {
    return state === "hidden"
        ? metrics.dockThickness + metrics.shadowPad
        : 0;
}

// Franja que el compositor le reserva: sólo cuando el dock está anclado.
function exclusiveZone(dockPinned, metrics) {
    return dockPinned ? metrics.dockThickness + metrics.bottomGap : 0;
}
