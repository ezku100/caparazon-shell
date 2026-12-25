// Cuándo cambia de categoría el menú de aplicaciones al pasar el ratón.
//
// La lógica vive en modules/appmenu/AppMenuLogic.js, que QML carga como
// JavaScript. Aquí se ejecuta ese mismo archivo con node.
//
// Salida por stdout: JSON con el resultado de cada escenario.

"use strict";

const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const repositoryRoot = path.resolve(__dirname, "..", "..");
const modulePath = path.join(repositoryRoot, "modules", "appmenu", "AppMenuLogic.js");

let context;
try {
    context = vm.createContext({});
    vm.runInContext(fs.readFileSync(modulePath, "utf8"), context, {
        filename: "AppMenuLogic.js",
    });
} catch (error) {
    process.stderr.write(`no se pudo cargar ${modulePath}: ${error.message}\n`);
    process.exit(1);
}

const base = { enabled: true, moved: true, mode: "apps", current: "all", text: "", menuOpen: false };

function target(key, changes) {
    return context.railTarget(key, Object.assign({}, base, changes));
}

const cases = [
    {
        id: "senalada",
        detail: "el puntero sobre otra categoría la muestra",
        run: () => target("games"),
        expected: "games",
    },
    {
        id: "apagado",
        detail: "sin la opción de Configs hace falta el clic, como siempre",
        run: () => target("games", { enabled: false }),
        expected: "",
    },
    {
        id: "ya-elegida",
        detail: "la categoría que ya se ve no se vuelve a pedir",
        run: () => target("games", { current: "games" }),
        expected: "",
    },
    {
        id: "fuera",
        detail: "al salir de la columna se queda la última",
        run: () => target("", { current: "games" }),
        expected: "",
    },
    {
        id: "puntero-quieto",
        detail: "si el menú se abre debajo del puntero no cambia nada",
        run: () => target("games", { moved: false }),
        expected: "",
    },
    {
        id: "buscando",
        detail: "con texto en el buscador no se borra la búsqueda",
        run: () => target("games", { text: "fire" }),
        expected: "",
    },
    {
        id: "otra-pestana",
        detail: "en Emojis o Portapapeles sólo cambia con un clic",
        run: () => target("games", { mode: "emoji" }),
        expected: "",
    },
    {
        id: "menu-de-una-app",
        detail: "no se cierra el menú de una app al cruzar la columna",
        run: () => target("games", { menuOpen: true }),
        expected: "",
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
