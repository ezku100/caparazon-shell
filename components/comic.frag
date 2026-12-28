#version 440
// Superficie estilo cómic adaptada a máscara, a partir del shader de
// Ezku (comic.zip): contorno de tinta grueso con temblor de mano, trama
// de puntos Ben-Day que crece hacia la esquina inferior derecha y dos
// rayas de brillo en diagonal. La silueta llega como máscara alfa (la
// forma de barra, dock, menú, submenú o tarjeta), así el estilo se
// acopla a Caparazón, Cápsula y Retro sin romper sus contornos; la
// sombra dura la pone la superficie exterior como en Liquid Glass.
//
// Hornear con:  qsb --qt6 -o comic.frag.qsb comic.frag

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    vec4 uFill;       // relleno del panel
    vec4 uShade;      // color de los puntos de la trama
    vec4 uInk;        // tinta del contorno
    vec4 uPrimary;    // acento de la paleta (tinte del relleno)
    float uOutline;   // grosor de la tinta en px
    float uDotSize;   // celda de la trama en px
    float uDotAmount; // fuerza de la trama (0 a 1)
    float uShine;     // rayas de brillo (0 a 1)
    float uWobble;    // temblor de la tinta (0 a 1)
    float uTint;      // cuánto acento tiñe el relleno (0 a 1)
};

layout(binding = 1) uniform sampler2D source;

vec4 over(vec4 s, vec4 d) {
    return s + d * (1.0 - s.a);
}

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Máscara con relleno de cero fuera de la textura (la capa está
// recortada al rectángulo de la pieza), igual que en Liquid Glass.
float maskAt(vec2 uv) {
    vec2 P = uv * vec2(uW, uH);
    if (P.x < -0.5 || P.x > uW + 0.5 || P.y < -0.5 || P.y > uH + 0.5)
        return 0.0;
    float a = texture(source, clamp(uv, vec2(0.0), vec2(1.0))).a;
    vec2 pad = clamp((min(P, vec2(uW, uH) - P) - 1.0) / 1.5, vec2(0.0), vec2(1.0));
    return a * min(pad.x, pad.y);
}

void main() {
    float mask = maskAt(v_uv);
    if (mask < 0.004) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 px = vec2(1.0 / max(1.0, uW), 1.0 / max(1.0, uH));
    vec2 frag = v_uv * vec2(uW, uH);

    // Distancia al contorno lanzando rayos sobre la máscara, hasta un
    // poco más allá del grosor de tinta.
    float reach = uOutline + 3.0;
    float dEdge = reach;
    const int NRAYS = 16;
    const int RSTEPS = 12;
    const float TAU = 6.28318530718;
    for (int k = 0; k < NRAYS; ++k) {
        float ang = (float(k) + 0.5) * (TAU / float(NRAYS));
        vec2 dir = vec2(cos(ang), sin(ang));
        float rPrev = 0.0;
        float aPrev = mask;
        for (int st = 1; st <= RSTEPS; ++st) {
            float r = reach * float(st) / float(RSTEPS);
            float a = maskAt(v_uv + dir * r * px);
            if (a < 0.5 && aPrev >= 0.5) {
                float t = clamp((aPrev - 0.5) / (aPrev - a), 0.0, 1.0);
                dEdge = min(dEdge, rPrev + t * (r - rPrev));
                break;
            }
            rPrev = r;
            aPrev = a;
        }
    }

    // Tinta temblorosa: grosor que varía como hecho a mano.
    float wob = (vnoise(frag * 0.045) - 0.5) * 2.0;
    float w = max(0.5, uOutline * (1.0 + 0.45 * uWobble * wob));
    float mIn = clamp(0.5 + (dEdge - w), 0.0, 1.0);

    // Relleno plano teñido con el acento de la paleta.
    vec3 fillCol = mix(uFill.rgb, uPrimary.rgb, clamp(uTint, 0.0, 1.0));
    vec4 col = vec4(uInk.rgb, 1.0);
    vec4 inner = vec4(fillCol, 1.0) * mIn;

    // Trama de puntos a 45°, que crece hacia la esquina de la sombra.
    float t = (v_uv.x + v_uv.y) * 0.5;
    // Base constante más crecimiento: sin base, en piezas finas como la
    // barra la trama se leía como una sola línea de puntos al centro.
    float s = clamp(uDotAmount * (0.38 + 0.62 * smoothstep(0.20, 1.0, t)),
                    0.0, 1.0);
    vec2 g = vec2(frag.x + frag.y, frag.x - frag.y) * 0.70710678
        / max(uDotSize, 1.0);
    float dist = length(fract(g) - 0.5);
    float rad = 0.5 * sqrt(s) * 1.25;
    float aw = 0.8 / max(uDotSize, 1.0);
    float dm = (1.0 - smoothstep(rad - aw, rad + aw, dist)) * step(0.001, s);
    inner = over(vec4(uShade.rgb, 1.0) * (dm * mIn), inner);

    // Dos rayas de brillo en diagonal, arriba a la izquierda.
    float su = frag.x + frag.y;
    float m = min(uW, uH);
    float u1 = 0.85 * m;
    float u2 = 1.25 * m;
    float w1 = 0.16 * m;
    float w2 = 0.07 * m;
    float b1 = 1.0 - smoothstep(w1 * 0.5 - 0.7, w1 * 0.5 + 0.7, abs(su - u1));
    float b2 = 1.0 - smoothstep(w2 * 0.5 - 0.7, w2 * 0.5 + 0.7, abs(su - u2));
    float deep = smoothstep(0.0, 3.0, dEdge - w);
    float sa = uShine * 0.55 * max(b1, b2) * deep;
    inner = over(vec4(vec3(sa), sa) * mIn, inner);

    col = over(inner, col);
    fragColor = col * mask * qt_Opacity;
}
