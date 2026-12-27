#version 440
// Superficie de vidrio líquido sin fondo, adaptada a máscara.
// Velo translúcido (apagable), bisel iluminado alrededor de TODO el
// contorno, filo fino pegado a la silueta, dispersión de color en dos
// bandas, sheen superior y un reflejo que cruza (opcional). No lee nada
// de lo que hay detrás: es toda luz sobre transparencia.
//
// La silueta llega como máscara alfa (Shape/Rectangle de la pieza), así
// que respeta labios cóncavos y radios distintos por esquina. La distancia
// al borde sale de una máscara difuminada (gaussiana 5×5): un campo
// binario sólo guarda distancia en el ramp de 1 px del contorno, y con
// muestras sueltas el campo aterrizaba a saltos o con mesetas planas en
// los tramos rectos (por eso el bisel sólo se leía en las esquinas). El
// difuminado da un campo continuo en todo el perímetro.

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    float uTime;      // fase del reflejo que cruza (si shimmer > 0)
    float uBorder;    // legado: borde de énfasis del primario
    float uAlpha;     // legado: opacidad base (glassAlpha de quien llama)
    vec4 uSurface;
    vec4 uPrimary;
    vec4 uSecondary;
    vec4 uTertiary;
    float uBevel;     // ancho del chaflán en px
    float uRim;       // intensidad de los brillos del borde (0..1)
    float uGloss;     // brillo suave de la parte superior (0..1)
    float uShimmer;   // intensidad del reflejo que cruza (0 = estático)
    float uVeil;      // opacidad del velo del cuerpo (0 = cuerpo transparente)
};

layout(binding = 1) uniform sampler2D source;

// Composición "over" con colores premultiplicados.
vec4 over(vec4 s, vec4 d) {
    return s + d * (1.0 - s.a);
}

// Ruido por píxel para el grano fino del vidrio.
float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float alphaAt(vec2 uv) {
    return texture(source, clamp(uv, vec2(0.0), vec2(1.0))).a;
}

void main() {
    // La silueta de la forma llega como máscara alfa.
    float mask = texture(source, v_uv).a;
    if (mask < 0.004) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 px = vec2(1.0 / max(1.0, uW), 1.0 / max(1.0, uH));
    vec2 pixel = vec2(v_uv.x * uW, v_uv.y * uH);
    float bevelPx = clamp(uBevel, 2.0, 0.5 * min(uW, uH));

    // Mascara difuminada: gaussiana 5×5 con paso bevel/4 y sigma bevel/2.5.
    // Un campo binario no guarda distancia (solo el ramp de 1 px del
    // borde); el difuminado lo convierte en un campo continuo que sí la
    // guarda: monótono y suave también en los tramos rectos, sin mesetas
    // ni escalones. De aquí salen la distancia y la normal en TODO el
    // contorno.
    float s = bevelPx * 0.25;
    float sigma2 = 2.0 * (bevelPx / 2.5) * (bevelPx / 2.5);
    float b = 0.0;
    float wsum = 0.0;
    float gx = 0.0;
    float gy = 0.0;
    for (int j = -2; j <= 2; ++j) {
        for (int i = -2; i <= 2; ++i) {
            float w = exp(-(float(i * i + j * j) * s * s) / sigma2);
            float m = alphaAt(v_uv + vec2(float(i) * s * px.x, float(j) * s * px.y));
            b += w * m;
            gx += w * m * float(i);
            gy += w * m * float(j);
            wsum += w;
        }
    }
    b /= wsum;

    // Distancia aproximada al borde y perfil del chaflán: b vale 0.5 en el
    // filo y ~1 a bevelPx hacia dentro, así que prof cae suave de 1 a 0.
    float dEdge = clamp((b - 0.5) * bevelPx * 2.05, 0.0, bevelPx);
    float prof = clamp(1.0 - (b - 0.5) * 2.05, 0.0, 1.0);
    vec2 grad = vec2(gx, gy);
    vec2 inward = length(grad) > 0.001 ? normalize(grad) : vec2(0.0, 1.0);
    vec2 n = -inward;

    // Luz desde arriba a la izquierda (y crece hacia abajo en Qt).
    vec2 L = normalize(vec2(-0.55, -0.83));
    float nl = dot(n, L);
    float hi = max(nl, 0.0);
    float lo = max(-nl, 0.0);

    // Velo translúcido adaptado a la paleta (premultiplicado). Con uVeil
    // en 0 el cuerpo queda transparente: el cristal es sólo luz de borde.
    vec3 veilCol = mix(uSurface.rgb, vec3(0.93, 0.96, 1.0), 0.30);
    float veilA = clamp(uVeil, 0.0, 1.0);
    vec4 col = vec4(veilCol * veilA, veilA);

    // Sombra interior en el lado opuesto a la luz: grosor del cristal.
    float sa = 0.16 * lo * prof;
    col = over(vec4(0.0, 0.0, 0.0, sa), col);

    // Luz del bisel en TODO el contorno: reflejo directo del lado que
    // mira a la luz y luz transmitida en el opuesto, con base común para
    // que el chaflán se marque completo en barra, dock y menús.
    float ha = uRim * (0.60 + 0.20 * hi + 0.20 * lo) * prof;
    col = over(vec4(vec3(ha), ha), col);

    // Destello del lado opuesto (la luz que atraviesa el vidrio).
    float ga = uRim * 0.30 * lo * pow(prof, 1.5);
    col = over(vec4(vec3(ga), ga), col);

    // Filo fino que abraza TODA la silueta: el déficit de cobertura a 2 px
    // da una banda de ~2 px pegada al contorno, sin escalones, esquinas
    // incluidas.
    float nearL = alphaAt(v_uv - vec2(2.0 * px.x, 0.0));
    float nearR = alphaAt(v_uv + vec2(2.0 * px.x, 0.0));
    float nearU = alphaAt(v_uv - vec2(0.0, 2.0 * px.y));
    float nearD = alphaAt(v_uv + vec2(0.0, 2.0 * px.y));
    float rimBand = clamp(1.0 - min(min(nearL, nearR), min(nearU, nearD)), 0.0, 1.0) * mask;
    float la = uRim * (0.70 + 0.30 * hi) * rimBand;
    col = over(vec4(vec3(la), la), col);

    // Dispersión de color: dos bandas finas, una rojiza y otra azulada.
    float w = bevelPx * 0.12 + 0.5;
    float r1 = exp(-pow((dEdge - bevelPx * 0.30) / w, 2.0));
    float b1 = exp(-pow((dEdge - bevelPx * 0.42) / w, 2.0));
    float da = 0.11 * uRim * (0.3 + 0.7 * max(hi, lo));
    vec3 disp = vec3(1.0, 0.35, 0.55) * r1 + vec3(0.35, 0.60, 1.0) * b1;
    col = over(vec4(disp * da, da * max(r1, b1)), col);

    // Brillo suave en la parte de arriba.
    float sheen = uGloss * 0.10 * (1.0 - smoothstep(0.0, 0.55, v_uv.y));
    col = over(vec4(vec3(sheen), sheen), col);

    // Reflejo diagonal que cruza la pieza. Con shimmer en 0 no hay nada
    // animado: el shader queda estático.
    float sweepS = (pixel.x + pixel.y * 0.6) / (uW + uH * 0.6);
    float phase = fract(uTime * 0.038) * 1.6 - 0.3;
    float band = uShimmer * 0.14 * exp(-pow((sweepS - phase) * 9.0, 2.0));
    col = over(vec4(vec3(band), band), col);

    // Grano fino, doblado hacia dentro por el bisel, escalado por la
    // alfa: con el cuerpo transparente no flota sobre el escritorio.
    vec2 warped = pixel + inward * (prof * bevelPx * 0.4);
    float grain = hash21(floor(warped)) - 0.5;
    col.rgb += vec3(0.93, 0.96, 1.0) * (grain * 0.045 * col.a);

    // Borde de énfasis (legado): el filo toma el primario de la paleta.
    if (uBorder > 0.5) {
        vec3 rimCol = mix(uPrimary.rgb, vec3(1.0, 0.99, 0.97),
            0.10 + 0.25 * hi);
        float edgeA = rimBand;
        col.rgb = mix(col.rgb, rimCol * edgeA, edgeA);
        col.a = max(col.a, edgeA);
    }

    // Qt espera el color premultiplicado.
    fragColor = col * mask * qt_Opacity;
}
