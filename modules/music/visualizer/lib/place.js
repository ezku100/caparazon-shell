// Geometría de colocación de la caja del visualizador: giro y perspectiva.
//
// Adaptada de Ryoku (https://github.com/ryoku-dev/ryoku), GPL-3.0:
// ui/lib/place.js. Caparazón Shell es GPL-3.0; ver docs/visualizer-ryoku.md.
// Todo trabaja en píxeles: una fracción del ancho y una del alto son
// longitudes distintas, así que girar entre ellas no sería un giro real.

function finite(value, fallback) {
    var n = Number(value);
    return isFinite(n) ? n : fallback;
}

function tiltMatrix(ax, ay, w, h) {
    ax = finite(ax, 0);
    ay = finite(ay, 0);
    w = Number(w);
    h = Number(h);
    if (!(w > 0) || !(h > 0) || !isFinite(w) || !isFinite(h))
        return identity();
    var a = ax * Math.PI / 180, b = ay * Math.PI / 180;
    var sa = Math.sin(a), ca = Math.cos(a);
    var sb = Math.sin(b), cb = Math.cos(b);
    var d = 1.2 * Math.max(w, h);
    var lean = [
        [cb, sb * sa, 0, 0],
        [0, ca, 0, 0],
        [0, 0, 1, 0],
        [sb / d, -cb * sa / d, 0, 1]
    ];
    // El desplazamiento posterior al inclinado se multiplica por w con él,
    // lo que mantiene el centro en su sitio.
    var m = mul(shift(w / 2, h / 2), mul(lean, shift(-w / 2, -h / 2)));

    // La perspectiva cruda saca la caja de su rectángulo: el borde cercano
    // crece y el lejano se queda corto. Una afinidad compuesta después de
    // una matriz proyectiva actúa sobre el punto ya dividido, así que ajusta
    // la imagen recién calculada otra vez dentro de la caja.
    var q = [project(m, 0, 0), project(m, w, 0), project(m, 0, h), project(m, w, h)];
    var minX = Math.min(q[0].x, q[1].x, q[2].x, q[3].x);
    var maxX = Math.max(q[0].x, q[1].x, q[2].x, q[3].x);
    var minY = Math.min(q[0].y, q[1].y, q[2].y, q[3].y);
    var maxY = Math.max(q[0].y, q[1].y, q[2].y, q[3].y);
    var sx = w / Math.max(1e-6, maxX - minX);
    var sy = h / Math.max(1e-6, maxY - minY);
    var fit = mul(shift(w / 2, h / 2),
                  mul(scale(sx, sy), shift(-(minX + maxX) / 2, -(minY + maxY) / 2)));
    return mul(fit, m);
}

// Inclina sobre los ejes propios de la caja y después gira. Qt compone la
// lista `transform` fuera de `rotation`, así que dar los dos a la vez invierte
// el orden y deforma las barras.
function boxMatrix(deg, ax, ay, w, h) {
    deg = finite(deg, 0);
    ax = finite(ax, 0);
    ay = finite(ay, 0);
    w = finite(w, 0);
    h = finite(h, 0);
    return mul(spin(deg, w / 2, h / 2), tiltMatrix(ax, ay, w, h));
}

function spin(deg, cx, cy) {
    deg = finite(deg, 0);
    cx = finite(cx, 0);
    cy = finite(cy, 0);
    var a = deg * Math.PI / 180;
    var c = Math.cos(a), s = Math.sin(a);
    var r = [[c, -s, 0, 0], [s, c, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]];
    return mul(shift(cx, cy), mul(r, shift(-cx, -cy)));
}

function scale(sx, sy) {
    return [[sx, 0, 0, 0], [0, sy, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]];
}

function identity() {
    return [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0], [0, 0, 0, 1]];
}

function shift(dx, dy) {
    return [[1, 0, 0, dx], [0, 1, 0, dy], [0, 0, 1, 0], [0, 0, 0, 1]];
}

function mul(m, n) {
    var out = [];
    for (var r = 0; r < 4; r++) {
        out.push([]);
        for (var c = 0; c < 4; c++) {
            var s = 0;
            for (var k = 0; k < 4; k++)
                s += m[r][k] * n[k][c];
            out[r].push(s);
        }
    }
    return out;
}

// En orden de filas y plano, que es el orden que espera Qt.matrix4x4.
function flat(m) {
    return m[0].concat(m[1], m[2], m[3]);
}

function project(m, x, y) {
    x = finite(x, 0);
    y = finite(y, 0);
    var w = m[3][0] * x + m[3][1] * y + m[3][3];
    if (!isFinite(w) || Math.abs(w) < 1e-9)
        return { x: 0, y: 0 };
    var px = (m[0][0] * x + m[0][1] * y + m[0][3]) / w;
    var py = (m[1][0] * x + m[1][1] * y + m[1][3]) / w;
    return {
        x: isFinite(px) ? px : 0,
        y: isFinite(py) ? py : 0
    };
}

function turn(x, y, a) {
    x = finite(x, 0);
    y = finite(y, 0);
    a = finite(a, 0);
    var c = Math.cos(a), s = Math.sin(a);
    return { x: x * c - y * s, y: x * s + y * c };
}

function intoBox(dx, dy, deg) {
    return turn(dx, dy, -finite(deg, 0) * Math.PI / 180);
}

function screenSize(screen) {
    var sw = finite(screen && screen.w, 1);
    var sh = finite(screen && screen.h, 1);
    return { w: sw > 0 ? sw : 1, h: sh > 0 ? sh : 1 };
}

function centreOf(box, screen) {
    var size = screenSize(screen);
    var b = box || {};
    return {
        x: (finite(b.x, 0) + finite(b.w, 0) / 2) * size.w,
        y: (finite(b.y, 0) + finite(b.h, 0) / 2) * size.h
    };
}

function gripAt(box, deg, screen) {
    var size = screenSize(screen);
    var b = box || {};
    var c = centreOf(b, screen);
    var o = turn(finite(b.w, 0) * size.w / 2, finite(b.h, 0) * size.h / 2,
                 finite(deg, 0) * Math.PI / 180);
    return { x: c.x + o.x, y: c.y + o.y };
}

function anchorAt(box, deg, screen) {
    var size = screenSize(screen);
    var b = box || {};
    var c = centreOf(b, screen);
    var o = turn(-finite(b.w, 0) * size.w / 2, -finite(b.h, 0) * size.h / 2,
                 finite(deg, 0) * Math.PI / 180);
    return { x: c.x + o.x, y: c.y + o.y };
}

function resize(base, deg, dx, dy, screen, min) {
    var size = screenSize(screen);
    var b = base || {};
    var limits = min || {};
    deg = finite(deg, 0);
    var l = intoBox(dx, dy, deg);
    var bw = finite(b.w, 0.04), bh = finite(b.h, 0.03);
    var mw = Math.max(0, finite(limits.w, 0.04));
    var mh = Math.max(0, finite(limits.h, 0.03));
    var wpx = Math.max(mw * size.w, bw * size.w + l.x);
    var hpx = Math.max(mh * size.h, bh * size.h + l.y);
    var a = anchorAt(b, deg, screen);
    var half = turn(wpx / 2, hpx / 2, deg * Math.PI / 180);
    var cx = a.x + half.x;
    var cy = a.y + half.y;
    return {
        x: (cx - wpx / 2) / size.w,
        y: (cy - hpx / 2) / size.h,
        w: wpx / size.w,
        h: hpx / size.h
    };
}

function angleAt(cx, cy, px, py) {
    cx = finite(cx, 0);
    cy = finite(cy, 0);
    px = finite(px, cx);
    py = finite(py, cy);
    return Math.atan2(py - cy, px - cx) * 180 / Math.PI;
}

function magnet(deg, step, tol) {
    deg = finite(deg, 0);
    step = finite(step, 0);
    tol = finite(tol, 0);
    if (!(step > 0))
        return deg;
    var snap = Math.round(deg / step) * step;
    return Math.abs(deg - snap) < tol ? snap : deg;
}

function wrap(deg) {
    deg = finite(deg, 0);
    var d = deg % 360;
    return d < 0 ? d + 360 : d;
}

function shortestTurn(from, to) {
    return ((finite(to, 0) - finite(from, 0) + 540) % 360) - 180;
}

if (typeof module !== "undefined" && module.exports) {
    module.exports = { turn, intoBox, centreOf, gripAt, anchorAt, resize,
                       angleAt, magnet, wrap, shortestTurn,
                       boxMatrix, spin,
                       tiltMatrix, identity, flat, project };
}
