// Escenarios del contrato de las ayudas de Bluetooth.
//
// El modulo vive en modules/secondmenu/BluetoothDevice.js, que QML carga como
// JavaScript. Aqui se ejecuta ese mismo archivo con node para comprobar como
// traduce el icono que da BlueZ al nombre del tema y cuando aparece la
// bateria.
//
// Salida por stdout: JSON con el numero de escenarios fallados.

"use strict";

const fs = require("node:fs");
const path = require("node:path");
const vm = require("node:vm");

const repositoryRoot = path.resolve(__dirname, "..", "..");
const modulePath = path.join(
    repositoryRoot, "modules", "secondmenu", "BluetoothDevice.js");

let context;
try {
    context = vm.createContext({});
    vm.runInContext(fs.readFileSync(modulePath, "utf8"), context, {
        filename: "BluetoothDevice.js",
    });
} catch (error) {
    process.stderr.write(`no se pudo cargar ${modulePath}: ${error.message}\n`);
    process.exit(1);
}

const { iconNames, batteryText, deviceName } = context;

const scenarios = [
    {
        id: "el auricular de BlueZ se traduce al nombre del tema",
        got: iconNames({ icon: "audio-headset" }),
        want: ["audio-headset", "audio-headphones", "audio-headset"],
    },
    {
        id: "el movil cae en el icono de telefono",
        got: iconNames({ icon: "phone" }),
        want: ["phone", "phone"],
    },
    {
        id: "el teclado cae en el icono de teclado",
        got: iconNames({ icon: "input-keyboard" }),
        want: ["input-keyboard", "input-keyboard"],
    },
    {
        id: "un dispositivo sin icono no propone ninguno",
        got: iconNames({}),
        want: [],
    },
    {
        id: "la bateria se redondea y lleva su unidad",
        got: batteryText({ batteryAvailable: true, battery: 77.6 }),
        want: "78 %",
    },
    {
        id: "sin bateria publicada no hay texto",
        got: batteryText({ batteryAvailable: false, battery: 50 }),
        want: "",
    },
    {
        id: "un dispositivo sin nombre devuelve vacio",
        got: deviceName({}),
        want: "",
    },
    {
        id: "el nombre cae en deviceName cuando no hay name",
        got: deviceName({ deviceName: "Altavoz" }),
        want: "Altavoz",
    },
];

let failed = 0;
for (const scenario of scenarios) {
    const got = JSON.stringify(scenario.got);
    const want = JSON.stringify(scenario.want);
    if (got !== want) {
        failed += 1;
        process.stderr.write(`${scenario.id}: ${got} != ${want}\n`);
    }
}

process.stdout.write(JSON.stringify({ failed, total: scenarios.length }));
process.exit(failed === 0 ? 0 : 1);
