// Reparto del ancho de la barra horizontal.
//
// La barra tiene tres grupos: izquierda (menú, escritorios y ventana activa),
// centro (reloj y avisos) y derecha (anillos, bandeja e iconos de estado).
// Cada uno crece por su cuenta, así que en pantallas con pocos píxeles
// lógicos (por ejemplo FHD al 125 %) el centro y los anillos se pisaban.
//
// Aquí sólo vive el cálculo, sin QML, para poder comprobarlo con node. Todas
// las medidas son naturales: ninguna depende de lo que esta función decide.
//
//   width                      ancho útil de la barra
//   gap                        aire mínimo entre grupos
//   leftWide, leftCompact      del borde al final de la ventana activa
//   centerWide, centerCompact  grupo del reloj, con y sin fecha
//   right                      del borde al inicio de la bandeja
//   rings                      anillos más su separación de la bandeja

// Desplazamiento del centro para que no pise a nadie. Cero si ya cabe
// centrado; si no cabe de ninguna forma, reparte el solape entre los lados.
function centerOffset(width, gap, left, center, right) {
    var middle = width / 2;
    var min = left + gap + center / 2;
    var max = width - right - gap - center / 2;
    if (min > max) {
        return Math.round((min + max) / 2 - middle);
    }
    return Math.round(Math.min(Math.max(middle, min), max) - middle);
}

// Primero se corre el reloj hacia el hueco libre, sin quitar nada. Si no
// alcanza, se va la fecha y se acorta el nombre de la ventana; los anillos
// son lo último que se oculta.
function layoutFor(metrics) {
    var steps = [
        { compact: false, rings: true },
        { compact: true, rings: true },
        { compact: true, rings: false },
    ];
    for (var i = 0; i < steps.length; ++i) {
        var step = steps[i];
        var left = step.compact ? metrics.leftCompact : metrics.leftWide;
        var center = step.compact ? metrics.centerCompact : metrics.centerWide;
        var right = metrics.right + (step.rings ? metrics.rings : 0);
        // Un píxel de más: el desplazamiento se redondea.
        var fits = left + center + right + 2 * metrics.gap + 1 <= metrics.width;
        if (fits || i === steps.length - 1) {
            return {
                compact: step.compact,
                rings: step.rings,
                offset: centerOffset(metrics.width, metrics.gap, left, center, right),
            };
        }
    }
}
