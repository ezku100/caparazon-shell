// Lógica del menú central de aplicaciones que no depende de Qt:
// prefijos del buscador spotlight, estadísticas de uso y la cuenta de letras
// del índice alfabético. Se prueba con node, igual que InputMode.js.

function normalizeId(value) {
    return String(value || "").trim().toLowerCase().replace(/\.desktop$/, "");
}

// Variantes de un id para comparar entre Quickshell (que entrega el id sin
// el último ".desktop") y el dock (que lo guarda con extensión). Hay ids con
// doble extensión ("org.telegram.desktop" vive en
// "org.telegram.desktop.desktop"): no basta con recortar a ciegas.
function idVariants(value) {
    var raw = String(value || "").trim().toLowerCase();
    if (!raw)
        return [];
    var result = [];
    function add(item) {
        if (item && result.indexOf(item) === -1)
            result.push(item);
    }
    var stripped = raw.replace(/\.desktop$/, "");
    add(stripped);
    add(raw);
    add(stripped + ".desktop");
    add(raw + ".desktop");
    return result;
}

function idsMatch(left, right) {
    var a = idVariants(left);
    var b = idVariants(right);
    for (var i = 0; i < a.length; ++i) {
        if (b.indexOf(a[i]) !== -1)
            return true;
    }
    return false;
}

// El buscador tipo spotlight acepta prefijos para acotar la búsqueda:
//   <  emojis
//   =  calculadora
//   >  portapapeles
//   /  archivos
function parseQuery(text) {
    var raw = String(text || "");
    var trimmed = raw.replace(/^\s+/, "");
    var prefix = "";
    var scope = "";
    var query = trimmed.trim();

    if (trimmed.length > 0) {
        var first = trimmed.charAt(0);
        if (first === "<")
            scope = "emoji";
        else if (first === "=")
            scope = "calculator";
        else if (first === ">")
            scope = "clipboard";
        else if (first === "/")
            scope = "files";
        if (scope.length > 0) {
            prefix = first;
            query = trimmed.slice(1).trim();
        }
    }

    return {
        prefix: prefix,
        scope: scope,
        query: query,
        text: raw.trim()
    };
}

function startOfWeek(nowSeconds) {
    var date = new Date(nowSeconds * 1000);
    var offset = (date.getDay() + 6) % 7;
    date.setHours(0, 0, 0, 0);
    date.setDate(date.getDate() - offset);
    return date.getTime() / 1000;
}

function sameLocalDay(aSeconds, bSeconds) {
    var a = new Date(aSeconds * 1000);
    var b = new Date(bSeconds * 1000);
    return a.getFullYear() === b.getFullYear()
        && a.getMonth() === b.getMonth()
        && a.getDate() === b.getDate();
}

function usageStats(launches, id, nowSeconds) {
    var list = launches && typeof launches.length === "number" ? launches : [];
    var target = String(id || "").trim();
    var now = typeof nowSeconds === "number"
        ? nowSeconds
        : Date.now() / 1000;
    var weekStart = startOfWeek(now);
    var stats = { today: 0, week: 0, total: 0, lastUsed: 0 };
    if (!target)
        return stats;

    for (var i = 0; i < list.length; ++i) {
        var launch = list[i];
        if (!launch || !idsMatch(launch.id, target))
            continue;
        var ts = Number(launch.ts || 0);
        if (!isFinite(ts) || ts <= 0)
            continue;
        stats.total += 1;
        if (ts > stats.lastUsed)
            stats.lastUsed = ts;
        if (sameLocalDay(ts, now))
            stats.today += 1;
        if (ts >= weekStart)
            stats.week += 1;
    }
    return stats;
}

// Ids de las últimas apps lanzadas, sin repetir, de la más reciente a la
// más antigua. Se conserva el id tal como se guardó para resolverlo luego
// contra las entradas de escritorio.
function recentIds(launches, limit) {
    var list = launches && typeof launches.length === "number" ? launches : [];
    var max = typeof limit === "number" && limit > 0 ? limit : 5;
    var result = [];
    var seen = Object.create(null);
    for (var i = list.length - 1; i >= 0 && result.length < max; --i) {
        var launch = list[i];
        if (!launch || !launch.id)
            continue;
        var key = normalizeId(launch.id);
        if (!key || seen[key])
            continue;
        seen[key] = true;
        result.push(String(launch.id));
    }
    return result;
}

// Primera letra de cada app y su índice en la lista, para el índice
// alfabético lateral. Los nombres que no empiezan por letra van a "#".
function letterIndexes(entries) {
    var list = entries && typeof entries.length === "number" ? entries : [];
    var result = [];
    var seen = Object.create(null);
    for (var i = 0; i < list.length; ++i) {
        var entry = list[i];
        var name = String(entry && entry.name ? entry.name : "")
            .trim()
            .toUpperCase();
        var letter = name.charAt(0);
        if (!/[A-ZÁÉÍÓÚÜÑ]/.test(letter))
            letter = "#";
        else if ("ÁÀÄÂ".indexOf(letter) !== -1)
            letter = "A";
        else if ("ÉÈËÊ".indexOf(letter) !== -1)
            letter = "E";
        else if ("ÍÌÏÎ".indexOf(letter) !== -1)
            letter = "I";
        else if ("ÓÒÖÔ".indexOf(letter) !== -1)
            letter = "O";
        else if ("ÚÙÜÛ".indexOf(letter) !== -1)
            letter = "U";
        if (seen[letter])
            continue;
        seen[letter] = true;
        result.push({ letter: letter, index: i });
    }
    return result;
}

function lastUsedLabel(lastUsed, nowSeconds) {
    if (!lastUsed)
        return "Aún no la has abierto";
    var now = typeof nowSeconds === "number"
        ? nowSeconds
        : Date.now() / 1000;
    if (sameLocalDay(lastUsed, now))
        return "Usada hoy";
    var yesterday = new Date(now * 1000);
    yesterday.setDate(yesterday.getDate() - 1);
    if (sameLocalDay(lastUsed, yesterday.getTime() / 1000))
        return "Usada ayer";
    var days = Math.max(1, Math.floor((now - lastUsed) / 86400));
    return "Usada hace " + days + " días";
}

// Categoría que hay que enseñar con el puntero sobre `key`, o "" para no
// tocar nada (también con la opción de Configs apagada). Al salir de la columna se queda la última, para poder ir hasta
// sus apps. No cambia si el puntero no se ha movido (el menú se abrió debajo),
// ni con una búsqueda escrita o el menú de una app abierto, que se perderían.
function railTarget(key, state) {
    if (!state.enabled || !key || !state.moved || key === state.current)
        return "";
    if (state.mode !== "apps" || state.text.length > 0 || state.menuOpen)
        return "";
    return key;
}
