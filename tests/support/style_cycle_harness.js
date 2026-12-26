// Escenarios del ciclo rápido de estilos de color.
//
// La lógica vive en modules/secondmenu/StyleCycle.js, que QML carga como
// JavaScript. Aquí se ejecuta con node (sin la directiva .pragma library,
// que sólo entiende QML).
//
// Salida por stdout: una línea por escenario, "id\tPASS|FAIL\tdetalle".

"use strict";

const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const repositoryRoot = path.resolve(__dirname, "..", "..");
const modulePath = path.join(repositoryRoot, "modules", "secondmenu", "StyleCycle.js");

const source = fs
    .readFileSync(modulePath, "utf8")
    .replace(/^\s*\.pragma\s+library\s*$/gm, "");

let context;
try {
    context = vm.createContext({});
    vm.runInContext(source, context, { filename: "StyleCycle.js" });
} catch (error) {
    process.stderr.write(`no se pudo cargar ${modulePath}: ${error.message}\n`);
    process.exit(1);
}

const { next, label } = context;

const ALL = ["material", "oled", "perla", "ghost", "mamba-negra", "liquid-glass"];

const cases = [
    {
        id: "next-of-material",
        detail: "de material se pasa a oled",
        run: () => next("material", ALL),
        expected: "oled",
    },
    {
        id: "next-of-oled",
        detail: "de oled se pasa a perla",
        run: () => next("oled", ALL),
        expected: "perla",
    },
    {
        id: "next-of-perla",
        detail: "de perla se pasa a ghost",
        run: () => next("perla", ALL),
        expected: "ghost",
    },
    {
        id: "next-of-ghost",
        detail: "de ghost se pasa a mamba negra",
        run: () => next("ghost", ALL),
        expected: "mamba-negra",
    },
    {
        id: "next-of-mamba-negra",
        detail: "de mamba negra se pasa a liquid glass",
        run: () => next("mamba-negra", ALL),
        expected: "liquid-glass",
    },
    {
        id: "next-of-liquid-glass",
        detail: "de liquid glass se vuelve a material",
        run: () => next("liquid-glass", ALL),
        expected: "material",
    },
    {
        id: "next-skips-missing",
        detail: "si un estilo no está disponible se salta",
        run: () => next("material", ["material", "perla"]),
        expected: "perla",
    },
    {
        id: "next-unknown-current",
        detail: "si el estilo actual no está en la lista, empieza por el primero",
        run: () => next("desconocido", ALL),
        expected: "material",
    },
    {
        id: "next-empty",
        detail: "sin estilos disponibles no hay siguiente",
        run: () => next("material", []),
        expected: "",
    },
    {
        id: "label-known",
        detail: "el estilo se muestra con su nombre",
        run: () => label("oled"),
        expected: "OLED",
    },
    {
        id: "label-ghost",
        detail: "ghost se muestra con su nombre",
        run: () => label("ghost"),
        expected: "Ghost",
    },
    {
        id: "label-mamba-negra",
        detail: "mamba negra se muestra con su nombre",
        run: () => label("mamba-negra"),
        expected: "Mamba Negra",
    },
    {
        id: "label-liquid-glass",
        detail: "liquid glass se muestra con su nombre",
        run: () => label("liquid-glass"),
        expected: "Liquid Glass",
    },
    {
        id: "label-unknown",
        detail: "un estilo desconocido se muestra tal cual",
        run: () => label("raro"),
        expected: "raro",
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
