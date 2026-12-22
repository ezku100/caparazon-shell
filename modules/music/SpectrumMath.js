.pragma library

// Lógica del espectro de audio del modo compacto de Música.
//
// El espectro viene de cava: el sampler (modules/music/spectrumfeed.py,
// adaptado del wavefeed.py del plugin de Noctalia) publica 128 bytes por
// frame en waves.json. Aquí se traducen a niveles 0..1, se suavizan para que
// no parpadeen y se interpolan los colores del tema a lo ancho.
//
// Es JavaScript puro a propósito: se puede probar con node sin levantar la
// shell (tests/support/spectrum_math_harness.js).

// Bandas que pide cava al sampler: un byte por banda en cada frame.
var SOURCE_BARS = 128;

// Barras que pinta el espectro compacto por defecto. Las bandas de cava se
// promedian por grupos para repartir todo el espectro entre estas barras.
var BARS = 32;

// Cuánto sube una barra hacia un pico nuevo y cuánto baja después. Subir
// rápido hace que los golpes se noten; bajar despacio deja ver la cola, como
// en un VU. Con un único factor las barras llegaban tarde al golpe y el
// espectro parecía no seguir el ritmo.
var ATTACK = 0.45;
var RELEASE = 0.35;

// Un byte de cava (0..255) como nivel 0..1. Lo que no sea un número vale 0
// y lo que se salga del rango se recorta.
function levelFromByte(value) {
    var level = Number(value);
    if (!isFinite(level))
        return 0;
    if (level < 0)
        level = 0;
    if (level > 255)
        level = 255;
    return level / 255;
}

// Un paso de suavizado: se mueve una fracción del camino que falta.
function smooth(current, target, factor) {
    var from = Number(current);
    var to = Number(target);
    if (!isFinite(from))
        from = 0;
    if (!isFinite(to))
        to = 0;
    return from + (to - from) * factor;
}

// El espectro puede llegar como array de JavaScript (en node) o como la lista
// que QML expone para un `property var` del JsonAdapter: esa lista tiene
// length y se indexa igual, pero `Array.isArray()` devuelve false y el
// suavizado se quedaba sin datos (barras planas). Por eso se acepta
// cualquier colección con length numérico.
function asLevels(source) {
    if (source === null || source === undefined)
        return [];
    if (typeof source === "string")
        return [];

    var length = Number(source.length);
    if (!isFinite(length) || length <= 0)
        return [];

    var values = [];
    for (var i = 0; i < Math.floor(length); ++i)
        values.push(source[i]);

    return values;
}

// Reparte los niveles disponibles (ya normalizados a 0..1) entre el número
// de barras que se van a pintar, interpolando linealmente. Las 32 bandas de
// cava se ven como bloques enormes a pantalla completa; con 96 barras el
// dibujo conserva la forma del espectro y llena todo el ancho.
function resampleLevels(values, count) {
    var source = asLevels(values);
    var total = Number(count);
    if (!isFinite(total) || total <= 0)
        return [];
    total = Math.floor(total);

    if (source.length === 0) {
        var zeros = [];
        for (var z = 0; z < total; ++z)
            zeros.push(0);
        return zeros;
    }

    if (source.length === 1) {
        var single = clamp01(source[0]);
        var repeated = [];
        for (var r = 0; r < total; ++r)
            repeated.push(single);
        return repeated;
    }

    var out = [];
    for (var i = 0; i < total; ++i) {
        var position = total > 1
            ? (i * (source.length - 1)) / (total - 1)
            : 0;
        var low = Math.floor(position);
        var high = Math.min(low + 1, source.length - 1);
        var fraction = position - low;
        var left = Number(source[low]);
        var right = Number(source[high]);
        if (!isFinite(left))
            left = 0;
        if (!isFinite(right))
            right = 0;
        out.push(clamp01(left + (right - left) * fraction));
    }
    return out;
}

// Mezcla cada barra con sus vecinas. Sin esto cada bin va por libre y las
// barras parpadean solas; mezcladas se mueven a bandas, como en un
// analizador de espectro.
function groupTargets(targets) {
    var count = targets.length;
    var grouped = [];
    for (var i = 0; i < count; ++i) {
        var left = targets[i > 0 ? i - 1 : 0];
        var right = targets[i < count - 1 ? i + 1 : count - 1];
        grouped.push(left * 0.25 + targets[i] * 0.5 + right * 0.25);
    }
    return grouped;
}

// Cuando cava publica más bandas que barras se van a pintar (las 128 bandas
// del sampler frente a las 32 del modo compacto), promedia cada grupo
// contiguo en vez de interpolar: cada barra resume su tramo real del espectro
// y no dibuja una ola inventada entre bandas. Devuelve null si no hay que
// reducir, para que el llamador use las bandas tal cual.
function downmixLevels(source, count) {
    var values = asLevels(source);
    var total = Number(count);
    if (!isFinite(total) || total <= 0)
        return null;
    total = Math.floor(total);
    if (values.length <= total)
        return null;

    var out = [];
    for (var i = 0; i < total; ++i) {
        var start = (i * values.length) / total;
        var end = ((i + 1) * values.length) / total;
        var sum = 0;
        var weight = 0;
        for (var k = Math.floor(start); k < Math.ceil(end); ++k) {
            var overlap = Math.min(end, k + 1) - Math.max(start, k);
            if (overlap <= 0)
                continue;
            sum += levelFromByte(values[k]) * overlap;
            weight += overlap;
        }
        out.push(weight > 0 ? sum / weight : 0);
    }
    return out;
}

// Los niveles del siguiente frame. `spec` son los bytes que publica el
// sampler, `previous` los niveles del frame anterior. Sin reproducción el
// objetivo es cero, así que las barras decaen en vez de quedarse congeladas.
// `attack` es lo que sube hacia un pico y `release` lo que baja después.
function nextLevels(spec, previous, playing, barCount, attack, release) {
    var count = Number(barCount);
    if (!isFinite(count) || count <= 0)
        count = BARS;
    count = Math.floor(count);

    var rise = Number(attack);
    if (!isFinite(rise) || rise <= 0 || rise > 1)
        rise = ATTACK;

    var fall = Number(release);
    if (!isFinite(fall) || fall <= 0 || fall > 1)
        fall = RELEASE;

    var source = asLevels(spec);
    var before = asLevels(previous);

    var targets = [];
    if (playing && source.length > count) {
        targets = downmixLevels(source, count) || [];
    } else {
        for (var i = 0; i < count; ++i) {
            var target = 0;
            if (playing && i < source.length)
                target = levelFromByte(source[i]);
            targets.push(target);
        }
    }

    var grouped = groupTargets(targets);
    var levels = [];

    for (var j = 0; j < count; ++j) {
        var current = before[j];
        if (!isFinite(current))
            current = 0;

        levels.push(smooth(current, grouped[j], grouped[j] > current ? rise : fall));
    }

    return levels;
}

// Interpola dos colores para el degradado del espectro. `index` es la barra
// y `count` cuántas hay; con una sola barra sale el color de partida.
function mixColor(from, to, index, count) {
    var start = from || { r: 0, g: 0, b: 0, a: 1 };
    var end = to || { r: 0, g: 0, b: 0, a: 1 };

    var total = Number(count);
    var position = Number(index);
    if (!isFinite(total) || total <= 1)
        position = 0;
    else if (!isFinite(position) || position < 0)
        position = 0;
    else if (position > total - 1)
        position = total - 1;

    var ratio = total > 1 ? position / (total - 1) : 0;

    return {
        r: start.r + (end.r - start.r) * ratio,
        g: start.g + (end.g - start.g) * ratio,
        b: start.b + (end.b - start.b) * ratio,
        a: start.a + (end.a - start.a) * ratio,
    };
}

// Altura relativa de una barra lateral. Los niveles medios se realzan para
// que el visualizador llene el alto de la tarjeta como en el diseño, sin
// recortar los picos.
function sideHeight(level) {
    const v = clamp01(level);
    if (v <= 0)
        return 0;
    return clamp01(Math.pow(v, 0.70) * 1.12);
}

// Opacidad de una barra del espectro lateral del modo compacto. El valor
// crece desde el centro (detrás de la carátula, opacidad 0) hacia los dos
// bordes de la tarjeta (opacidad 1), con una curva suave para que el
// visualizador se desvanezca sin dejar un corte junto a la portada.
function sideOpacity(index, count) {
    const n = Number(count);
    const i = Number(index);
    if (!isFinite(n) || n <= 1 || !isFinite(i))
        return 1;
    const clamped = Math.max(0, Math.min(n - 1, i));
    const position = (clamped + 0.5) / n;
    const distance = Math.abs(position - 0.5) * 2;
    const t = clamp01((distance - 0.10) / 0.62);
    return Math.pow(t, 1.35);
}

// Curva suave para la onda del fondo. Interpola los niveles con una spline
// de Catmull-Rom: pasa por los puntos y sale redondeada, sin los ángulos
// que deja unir el renderer de geometría. Se recorta a 0..1 para que la
// onda no se salga de la tarjeta.
function smoothCurve(values, samples) {
    const out = [];
    const list = values || [];
    const n = list.length;
    if (n === 0)
        return out;

    const steps = Math.max(1, Math.floor(Number(samples) || 1));

    if (n === 1) {
        for (let i = 0; i <= steps; ++i)
            out.push(clamp01(list[0]));
        return out;
    }

    for (let i = 0; i < n - 1; ++i) {
        const p0 = list[Math.max(0, i - 1)];
        const p1 = list[i];
        const p2 = list[i + 1];
        const p3 = list[Math.min(n - 1, i + 2)];
        for (let s = 0; s < steps; ++s) {
            const t = s / steps;
            const t2 = t * t;
            const t3 = t2 * t;
            const value = 0.5 * ((2 * p1)
                + (-p0 + p2) * t
                + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
                + (-p0 + 3 * p1 - 3 * p2 + p3) * t3);
            out.push(clamp01(value));
        }
    }
    out.push(clamp01(list[n - 1]));
    return out;
}

// Un valor dentro del rango 0..1.
function clamp01(value) {
    const v = Number(value);
    if (!isFinite(v))
        return 0;
    if (v < 0)
        return 0;
    if (v > 1)
        return 1;
    return v;
}
