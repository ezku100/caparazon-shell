// Dónde queda un globo o menú con la shell escalada.
//
// La lógica vive en theme/PopupOffset.js, que QML carga como JavaScript. Aquí
// se ejecuta ese mismo archivo con node y se le aplica la misma cuenta que
// hace Quickshell 0.3.2 con el ancla (QHighDpi::toNativePixels).
//
// Salida por stdout: JSON con el resultado de cada escenario.

"use strict";

const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const repositoryRoot = path.resolve(__dirname, "..", "..");
const modulePath = path.join(repositoryRoot, "theme", "PopupOffset.js");

let context;
try {
    const source = fs.readFileSync(modulePath, "utf8").replace(/^\.pragma library$/m, "");
    context = vm.createContext({});
    vm.runInContext(source, context, { filename: "PopupOffset.js" });
} catch (error) {
    process.stderr.write(`no se pudo cargar ${modulePath}: ${error.message}\n`);
    process.exit(1);
}

const shift = context.shift;

// Lo que Quickshell le manda al compositor para un punto de la ventana.
function sent(point, origin, scale) {
    return (point - origin) * scale + origin;
}

function lands(origin, scale) {
    const point = 793;
    const error = sent(point + shift(origin, scale), origin, scale) - point * scale;
    return Math.abs(error) < 0.001;
}

const cases = [
    {
        id: "segundo-monitor-125",
        detail: "monitor que empieza en 1920 con la shell al 125 %",
        run: () => lands(1920, 1.25),
        expected: true,
    },
    {
        id: "segundo-monitor-90",
        detail: "monitor que empieza en 1920 con la shell al 90 %",
        run: () => lands(1920, 0.9),
        expected: true,
    },
    {
        id: "tercer-monitor-150",
        detail: "monitor que empieza en 4480 con la shell al 150 %",
        run: () => lands(4480, 1.5),
        expected: true,
    },
    {
        id: "sin-escala",
        detail: "al 100 % no se corre nada",
        run: () => shift(1920, 1),
        expected: 0,
    },
    {
        id: "primer-monitor",
        detail: "el monitor que empieza en 0 ya salía bien",
        run: () => shift(0, 1.25),
        expected: 0,
    },
    {
        id: "escala-invalida",
        detail: "sin una escala legible no se toca nada",
        run: () => [shift(1920, 0), shift(1920, NaN), shift(1920, undefined)].join(),
        expected: "0,0,0",
    },
];

const results = {};
for (const scenario of cases) {
    const value = scenario.run();
    results[scenario.id] = {
        ok: value === scenario.expected,
        expected: scenario.expected,
        value,
        detail: scenario.detail,
    };
}
process.stdout.write(JSON.stringify(results));
