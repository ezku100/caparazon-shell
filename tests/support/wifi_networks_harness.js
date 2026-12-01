// Escenarios de los datos de una red WiFi.
//
// La lógica vive en modules/secondmenu/WifiNetworks.js, que QML carga como
// JavaScript. Aquí se ejecuta con node.
//
// Salida por stdout: una línea por escenario, "id\tPASS|FAIL\tdetalle".

"use strict";

const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const repositoryRoot = path.resolve(__dirname, "..", "..");
const modulePath = path.join(repositoryRoot, "modules", "secondmenu", "WifiNetworks.js");

const source = fs
    .readFileSync(modulePath, "utf8")
    .replace(/^\s*\.pragma\s+library\s*$/gm, "");

let context;
try {
    context = vm.createContext({});
    vm.runInContext(source, context, { filename: "WifiNetworks.js" });
} catch (error) {
    process.stderr.write(`no se pudo cargar ${modulePath}: ${error.message}\n`);
    process.exit(1);
}

const { signalIcon, label, connectedName } = context;

const cases = [
    {
        id: "signal-strong",
        detail: "señal alta: icono excelente",
        run: () => signalIcon(0.9)[0],
        expected: "network-wireless-signal-excellent",
    },
    {
        id: "signal-good",
        detail: "señal media: icono good",
        run: () => signalIcon(0.6)[0],
        expected: "network-wireless-signal-good",
    },
    {
        id: "signal-weak",
        detail: "señal floja: icono weak",
        run: () => signalIcon(0.3)[0],
        expected: "network-wireless-signal-weak",
    },
    {
        id: "signal-low",
        detail: "señal mínima: icono low",
        run: () => signalIcon(0.1)[0],
        expected: "network-wireless-signal-low",
    },
    {
        id: "signal-unknown",
        detail: "señal desconocida: icono excellent",
        run: () => signalIcon(undefined)[0],
        expected: "network-wireless-signal-excellent",
    },
    {
        id: "label-name",
        detail: "la red muestra su nombre",
        run: () => label({ name: "Casa" }),
        expected: "Casa",
    },
    {
        id: "label-hidden",
        detail: "una red sin nombre es una red oculta",
        run: () => label({ name: "  " }),
        expected: "Red oculta",
    },
    {
        id: "label-none",
        detail: "sin red, un nombre neutro",
        run: () => label(null),
        expected: "Red",
    },
    {
        id: "connected-name",
        detail: "la red conectada devuelve su nombre",
        run: () => connectedName({ name: "Casa", connected: true }),
        expected: "Casa",
    },
    {
        id: "connected-none",
        detail: "una red no conectada no devuelve nombre",
        run: () => connectedName({ name: "Casa", connected: false }),
        expected: "",
    },
];

let failed = 0;
for (const testCase of cases) {
    let verdict = "PASS";
    let detail = "";
    try {
        const result = testCase.run();
        if (result !== testCase.expected) {
            verdict = "FAIL";
            detail = `esperado ${testCase.expected}, obtenido ${result}`;
        } else {
            detail = testCase.detail;
        }
    } catch (error) {
        verdict = "FAIL";
        detail = error.message;
    }
    if (verdict === "FAIL")
        failed += 1;
    process.stdout.write(`${testCase.id}\t${verdict}\t${detail}\n`);
}

process.exit(failed === 0 ? 0 : 1);
