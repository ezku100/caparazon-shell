// Escenarios del reparto del ancho de la barra horizontal.
//
// La lógica vive en modules/bar/BarFit.js, que QML carga como JavaScript.
// Aquí se ejecuta ese mismo archivo con node. Las medidas son las de una
// barra real: 6 anillos, 6 iconos en la bandeja y el reloj con la fecha.
//
// Salida por stdout: JSON con el resultado de cada escenario.

"use strict";

const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const modulePath = path.resolve(__dirname, "..", "..", "modules", "bar", "BarFit.js");
const context = vm.createContext({});
vm.runInContext(fs.readFileSync(modulePath, "utf8"), context, { filename: "BarFit.js" });

const base = {
    gap: 16,
    leftWide: 405,
    leftCompact: 345,
    centerWide: 160,
    centerCompact: 76,
    right: 524,
    rings: 228,
};

function layout(width, changes) {
    const metrics = Object.assign({ width: width }, base, changes || {});
    const fit = context.layoutFor(metrics);
    const center = fit.compact ? metrics.centerCompact : metrics.centerWide;
    const middle = width / 2 + fit.offset;
    return {
        compact: fit.compact,
        rings: fit.rings,
        offset: fit.offset,
        // Aire que queda a cada lado del grupo central.
        leftAir: middle - center / 2 - (fit.compact ? metrics.leftCompact : metrics.leftWide),
        rightAir: width - metrics.right - (fit.rings ? metrics.rings : 0) - (middle + center / 2),
    };
}

process.stdout.write(JSON.stringify({
    // 1920 px al 100 %, barra al 88 %.
    fhd: layout(1714),
    // El mismo monitor al 125 %: 1536 px lógicos.
    fhd125: layout(1376),
    // Al 125 % con la barra completa.
    fhd125Full: layout(1536),
    // Al 125 % con un aviso y una canción junto al reloj.
    fhd125Chips: layout(1376, { centerWide: 520, centerCompact: 436 }),
    // Al 150 %: 1280 px lógicos.
    fhd150: layout(1150),
    // Al 150 % con la bandeja plegada.
    fhd150Folded: layout(1150, { right: 320 }),
    // Un poco más angosta que al 125 %: cabe todo menos la fecha.
    narrow: layout(1280),
    // Lado izquierdo largo: el reloj se corre hacia la derecha.
    longLeft: layout(1376, { leftWide: 640, right: 320, rings: 0 }),
    // No cabe de ninguna forma: el resultado sigue siendo usable.
    tooNarrow: layout(700),
}));
