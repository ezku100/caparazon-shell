#version 440
// Superficie Terminal CRT adaptada a máscara, a partir del shader de
// Ezku (multiplesestilos.zip). El original era un panel suelto con su
// propio margen y esquinas: tal cual rompía Caparazón, Cápsula y
// Retro. Aquí la silueta llega como máscara alfa (igual que Cómic,
// Pixel y Acuarela) y el tubo vive dentro: fondo oscuro de fósforo
// teñido con el énfasis, scanlines, rejilla RGB de apertura, viñeta
// de tubo, grano fino y borde de fósforo encendido. Sin parpadeo ni
// barrido animado: estático, para no repintar cada superficie.
//
// Hornear con:  qsb --qt6 -o crt.frag.qsb crt.frag

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    vec4 uFill;     // fondo oscuro del tubo
    vec4 uShade;    // viñeta / esquinas del tubo
    vec4 uLight;    // fósforo claro del centro
    vec4 uInk;      // borde de fósforo encendido
    vec4 uPrimary;  // énfasis: color del fósforo
    vec4 uTertiary; // segundo fósforo para el halo
    float uOutline; // grosor del borde en px
    float uScan;    // fuerza de las scanlines (0 a 1)
    float uGrille;  // fuerza de la rejilla RGB (0 a 1)
    float uGlow;    // brillo del borde hacia dentro (0 a 1)
    float uTint;    // cuánto énfasis tiñe el fondo (0 a 1)
};

layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Máscara con relleno de cero fuera de la textura, igual que Cómic.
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

    // Distancia al contorno lanzando rayos sobre la máscara, hasta un
    // poco más allá del borde y su brillo (mismo método que Cómic).
    float reach = uOutline + 10.0;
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

    // Fondo del tubo: oscuro, teñido con el énfasis, más claro hacia
    // el centro como el fósforo de un CRT encendido.
    vec3 base = mix(uFill.rgb, uPrimary.rgb * 0.10, clamp(uTint, 0.0, 1.0));
    vec2 centered = v_uv - 0.5;
    float vignette = clamp(dot(centered, centered) * 2.4, 0.0, 1.0);
    vec3 col = mix(uLight.rgb, base, 0.55 + 0.45 * vignette);
    col = mix(col, uShade.rgb, vignette * 0.65);
    // Las esquinas del tubo se apagan junto al borde.
    float pooling = 1.0 - smoothstep(0.0, 12.0, dEdge);
    col = mix(col, uShade.rgb, pooling * 0.35);

    // Scanlines: bandas horizontales de 3 px, como el barrido del tubo.
    float scan = 0.5 + 0.5 * sin(frag.y * 2.0943951);
    col *= 1.0 - clamp(uScan, 0.0, 1.0) * 0.38 * (1.0 - scan);

    // Rejilla de apertura: tiras verticales RGB de 1 px.
    float stripe = mod(frag.x, 3.0);
    vec3 grille = vec3(0.82, 0.82, 0.82);
    if (stripe < 1.0)
        grille = vec3(1.18, 0.78, 0.78);
    else if (stripe < 2.0)
        grille = vec3(0.78, 1.18, 0.78);
    else
        grille = vec3(0.78, 0.78, 1.18);
    col *= mix(vec3(1.0), grille, clamp(uGrille, 0.0, 1.0) * 0.55);

    // Grano fino de fósforo.
    col *= 1.0 + (hash(floor(frag)) - 0.5) * 0.05;

    // Brillo del borde hacia dentro, con el segundo fósforo de halo.
    float glow = exp(-max(dEdge - uOutline, 0.0) / 4.0);
    col += mix(uTertiary.rgb, uPrimary.rgb, 0.65) * glow
        * clamp(uGlow, 0.0, 1.0) * 0.18;

    // Borde de fósforo encendido, pegado a la silueta.
    float mIn = clamp(0.5 + (dEdge - uOutline), 0.0, 1.0);
    col = mix(uInk.rgb, col, mIn);

    fragColor = vec4(col, 1.0) * mask * qt_Opacity;
}
