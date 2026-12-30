// Conversiones del buscador universal: "10 km a millas", "100 f a c",
// "5 kg en libras", "2 gb a mb". Sin red y sin eval.

var UNITS = {
    // longitud, base metro
    mm: { group: "longitud", factor: 0.001, label: "mm" },
    cm: { group: "longitud", factor: 0.01, label: "cm" },
    m: { group: "longitud", factor: 1, label: "m" },
    km: { group: "longitud", factor: 1000, label: "km" },
    pulgada: { group: "longitud", factor: 0.0254, label: "pulgadas" },
    pulgadas: { group: "longitud", factor: 0.0254, label: "pulgadas" },
    pie: { group: "longitud", factor: 0.3048, label: "pies" },
    pies: { group: "longitud", factor: 0.3048, label: "pies" },
    yarda: { group: "longitud", factor: 0.9144, label: "yardas" },
    yardas: { group: "longitud", factor: 0.9144, label: "yardas" },
    milla: { group: "longitud", factor: 1609.344, label: "millas" },
    millas: { group: "longitud", factor: 1609.344, label: "millas" },
    // peso, base gramo
    g: { group: "peso", factor: 1, label: "g" },
    kg: { group: "peso", factor: 1000, label: "kg" },
    libra: { group: "peso", factor: 453.59237, label: "libras" },
    libras: { group: "peso", factor: 453.59237, label: "libras" },
    onza: { group: "peso", factor: 28.349523125, label: "onzas" },
    onzas: { group: "peso", factor: 28.349523125, label: "onzas" },
    tonelada: { group: "peso", factor: 1000000, label: "toneladas" },
    toneladas: { group: "peso", factor: 1000000, label: "toneladas" },
    // datos, base byte
    b: { group: "datos", factor: 1, label: "B" },
    kb: { group: "datos", factor: 1000, label: "KB" },
    mb: { group: "datos", factor: 1000000, label: "MB" },
    gb: { group: "datos", factor: 1000000000, label: "GB" },
    tb: { group: "datos", factor: 1000000000000, label: "TB" },
    kib: { group: "datos", factor: 1024, label: "KiB" },
    mib: { group: "datos", factor: 1048576, label: "MiB" },
    gib: { group: "datos", factor: 1073741824, label: "GiB" },
    // volumen, base litro
    ml: { group: "volumen", factor: 0.001, label: "ml" },
    l: { group: "volumen", factor: 1, label: "L" },
    litro: { group: "volumen", factor: 1, label: "litros" },
    litros: { group: "volumen", factor: 1, label: "litros" },
    galon: { group: "volumen", factor: 3.785411784, label: "galones" },
    galones: { group: "volumen", factor: 3.785411784, label: "galones" }
};

function format(value) {
    if (!isFinite(value))
        return "";
    if (Math.abs(value - Math.round(value)) < 1e-10)
        return String(Math.round(value));
    return String(parseFloat(value.toPrecision(10)));
}

function convert(text) {
    var raw = String(text || "").trim().toLowerCase()
        .replace(/á/g, "a").replace(/é/g, "e").replace(/í/g, "i")
        .replace(/ó/g, "o").replace(/ú/g, "u").replace(/°/g, "");
    var match = raw.match(/^(-?[\d]+(?:[.,][\d]+)?)\s*([a-z]+)\s+(?:a|en|to)\s+([a-z]+)$/);
    if (!match)
        return { ok: false };
    var value = Number(match[1].replace(",", "."));
    var from = match[2];
    var to = match[3];

    var temp = { c: "c", celsius: "c", f: "f", fahrenheit: "f", k: "k", kelvin: "k" };
    if (temp[from] && temp[to]) {
        var celsius = temp[from] === "c" ? value
            : temp[from] === "f" ? (value - 32) * 5 / 9 : value - 273.15;
        var result = temp[to] === "c" ? celsius
            : temp[to] === "f" ? celsius * 9 / 5 + 32 : celsius + 273.15;
        var labels = { c: "°C", f: "°F", k: "K" };
        return { ok: true, value: result,
            text: format(result) + " " + labels[temp[to]],
            detail: format(value) + " " + labels[temp[from]]
                + " = " + format(result) + " " + labels[temp[to]] };
    }

    var a = UNITS[from];
    var b = UNITS[to];
    if (!a || !b || a.group !== b.group)
        return { ok: false };
    var converted = value * a.factor / b.factor;
    return { ok: true, value: converted,
        text: format(converted) + " " + b.label,
        detail: format(value) + " " + a.label + " = "
            + format(converted) + " " + b.label };
}
