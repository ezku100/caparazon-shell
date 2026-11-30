// Escenarios del contrato del saludo en japonés.
//
// El modulo vive en modules/secondmenu/Greeting.js, que QML carga como
// JavaScript. Aqui se ejecuta ese mismo archivo con node para comprobar que
// la hora decide entre mañana, tarde y noche.
//
// Salida por stdout: JSON con el numero de escenarios fallados.

"use strict";

const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const repositoryRoot = path.resolve(__dirname, "..", "..");
const modulePath = path.join(repositoryRoot, "modules", "secondmenu", "Greeting.js");

let context;
try {
    context = vm.createContext({});
    vm.runInContext(fs.readFileSync(modulePath, "utf8"), context, {
        filename: "Greeting.js",
    });
} catch (error) {
    process.stderr.write(`no se pudo cargar ${modulePath}: ${error.message}\n`);
    process.exit(1);
}

const { greeting } = context;

const scenarios = [
    { id: "a las seis de la mañana", hour: 6, want: "おはようございます" },
    { id: "a las cuatro de la madrugada", hour: 4, want: "こんばんは" },
    { id: "a las once de la mañana", hour: 11, want: "おはようございます" },
    { id: "al mediodia", hour: 12, want: "こんにちは" },
    { id: "a las cinco de la tarde", hour: 17, want: "こんにちは" },
    { id: "a las seis de la tarde", hour: 18, want: "こんばんは" },
    { id: "a medianoche", hour: 0, want: "こんばんは" },
    { id: "una hora imposible", hour: "abc", want: "こんにちは" },
];

let failed = 0;
for (const scenario of scenarios) {
    const got = JSON.stringify(greeting(scenario.hour));
    const want = JSON.stringify(scenario.want);
    if (got !== want) {
        failed += 1;
        process.stderr.write(`${scenario.id}: ${got} != ${want}\n`);
    }
}

process.stdout.write(JSON.stringify({ failed, total: scenarios.length }));
process.exit(failed === 0 ? 0 : 1);
