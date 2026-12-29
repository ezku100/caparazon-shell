#version 440
// Superficie Pixel 8 Bits adaptada a máscara, a partir del shader de
// Ezku (multiplesestilos.zip). El original era un panel suelto con su
// propio margen y esquinas escalonadas: tal cual rompía Caparazón,
// Cápsula y Retro. Aqui la silueta llega como máscara alfa (igual que
// Comic) y el pixel vive dentro: contorno de tinta escalonado por
// celdas, bisel de un píxel (luz arriba/izquierda, sombra abajo/
// derecha), relleno posterizado en bandas y tramado de tablero que
// crece hacia la esquina inferior derecha, con zona limpia arriba a
// la izquierda. Estático: no anima ni gasta GPU en reposo.
//
// Hornear con:  qsb --qt6 -o pixel.frag.qsb pixel.frag

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    vec4 uFill;     // relleno del panel
    vec4 uShade;    // sombra del bisel y del tramado
    vec4 uLight;    // luz del bisel
    vec4 uInk;      // tinta del contorno
    vec4 uPrimary;  // acento de la paleta (tinte del relleno)
    float uOutline; // grosor de la tinta en px
    float uPixel;   // tamaño de la celda píxel en px
    float uDither;  // fuerza del tramado (0 a 1)
    float uBevel;   // grosor del bisel en px
    float uTint;    // cuanto acento tiñe el relleno (0 a 1)
};

layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Mascara con relleno de cero fuera de la textura, igual que Comic.
float maskAt(vec2 uv) {
    vec2 P = uv * vec2(uW, uH);
    if (P.x < -0.5 || P.x > uW + 0.5 || P.y < -0.5 || P.y > uH + 0.5)
        return 0.0;
    float a = texture(source, clamp(uv, vec2(0.0), vec2(1.0))).a;
    vec2 pad = clamp(0.5 + min(P, vec2(uW, uH) - P), vec2(0.0), vec2(1.0));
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
    float cell = max(uPixel, 1.0);
    vec2 cellId = floor(frag / cell);
    vec2 cellCenter = (cellId + 0.5) * cell;

    // Distancia al contorno lanzando rayos sobre la máscara, hasta un
    // poco más allá de tinta + bisel (mismo metodo que Comic).
    float reach = uOutline + uBevel + 3.0;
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

    // Relleno posterizado: bandas duras por filas de celdas, mas claro
    // arriba, sin degradado suave (eso seria cristal, no 8 bits).
    vec3 fillCol = mix(uFill.rgb, uPrimary.rgb, clamp(uTint, 0.0, 1.0));
    float band = floor(clamp(cellCenter.y / max(uH, 1.0), 0.0, 0.999) * 4.0) / 3.0;
    fillCol *= mix(1.12, 0.86, band);

    // Tramado de tablero que crece hacia la esquina inferior derecha;
    // arriba a la izquierda queda la zona limpia para leer.
    float t = (v_uv.x + v_uv.y) * 0.5;
    float s = clamp(uDither, 0.0, 1.0) * smoothstep(0.30, 1.0, t) * 0.72;
    float checker = mod(cellId.x + cellId.y, 2.0);
    float dithered = step(0.25 + 0.5 * checker, s);
    vec3 col = mix(fillCol, uShade.rgb, dithered);

    // Bisel de un píxel: el gradiente de la máscara dice hacia dónde
    // queda el interior; luz si el interior cae abajo/derecha del
    // borde (borde superior/izquierdo), sombra en el contrario.
    float gx = maskAt(v_uv + vec2(2.0 * px.x, 0.0))
             - maskAt(v_uv - vec2(2.0 * px.x, 0.0));
    float gy = maskAt(v_uv + vec2(0.0, 2.0 * px.y))
             - maskAt(v_uv - vec2(0.0, 2.0 * px.y));
    float lit = step(0.0, gx + gy);
    vec3 bevelCol = mix(uShade.rgb, uLight.rgb, lit);

    // Contorno escalonado: el grosor salta por celdas, como dibujado
    // en una rejilla de píxeles, pero siempre dentro de la silueta.
    float stepJump = (step(0.5, hash(cellId)) - 0.5) * 1.2;
    float inkW = max(0.5, uOutline + stepJump);
    if (dEdge < inkW + uBevel)
        col = bevelCol;
    if (dEdge < inkW)
        col = uInk.rgb;

    fragColor = vec4(col, 1.0) * mask * qt_Opacity;
}
