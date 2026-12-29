#version 440
// Superficie Nebulosa adaptada a máscara, a partir del shader de
// Ezku (masestilos.zip). El original era un panel suelto animado con
// su propio margen y esquinas: tal cual rompía Caparazón, Cápsula y
// Retro, y animarlo en toda la shell costaría repintado continuo.
// Aquí la silueta llega como máscara alfa (igual que Cómic, Pixel,
// Acuarela y Tela) y la nebulosa vive dentro, estática: gas de
// colores con el acento de la paleta, polvo oscuro y estrellas.
//
// Hornear con:  qsb --qt6 -o nebula.frag.qsb nebula.frag

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    vec4 uFill;     // fondo profundo del espacio
    vec4 uShade;    // polvo oscuro entre nubes
    vec4 uLight;    // luz de las nubes altas
    vec4 uInk;      // remate del borde
    vec4 uPrimary;  // acento de la paleta (gas principal)
    vec4 uGlow;     // segundo color del gas (terciario)
    float uOutline; // grosor del remate en px
    float uGas;     // fuerza del gas (0 a 1)
    float uStars;   // fuerza de las estrellas (0 a 1)
    float uTint;    // cuánto acento tiñe el fondo (0 a 1)
};

layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x),
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
               u.y);
}

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.55;
    for (int i = 0; i < 5; ++i) {
        v += a * noise(p);
        p = p * 2.03 + vec2(17.3, 9.1);
        a *= 0.55;
    }
    return v;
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

// Estrellas en rejilla con jitter: punto suave, brillo variado y
// unas pocas grandes con halo. Estáticas, sin titileo animado.
float stars(vec2 frag, float cell, float density) {
    vec2 g = frag / cell;
    vec2 id = floor(g);
    float h = hash(id);
    if (h < 1.0 - density)
        return 0.0;
    vec2 pos = vec2(hash(id + 7.0), hash(id + 13.0)) * 0.7 + 0.15;
    float d = length(fract(g) - pos) * cell;
    float bright = 0.35 + 0.65 * hash(id + 29.0);
    float core = smoothstep(1.4, 0.2, d);
    float halo = smoothstep(4.5, 0.0, d) * 0.25;
    return (core + halo) * bright;
}

void main() {
    float mask = maskAt(v_uv);
    if (mask < 0.004) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 px = vec2(1.0 / max(1.0, uW), 1.0 / max(1.0, uH));
    vec2 frag = v_uv * vec2(uW, uH);

    // Distancia al contorno lanzando rayos sobre la máscara (mismo
    // método que Cómic, Acuarela y Tela), para el remate y el halo
    // interior de gas junto al borde.
    float reach = uOutline + 13.0;
    float dEdge = reach;
    const int NRAYS = 16;
    const int RSTEPS = 14;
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

    // Fondo profundo teñido apenas con el acento.
    vec3 base = mix(uFill.rgb, uPrimary.rgb, clamp(uTint, 0.0, 1.0));
    vec3 col = base;

    // Gas: dos capas de FBM deformadas entre sí; el acento manda en
    // las nubes densas y el terciario en las veladuras.
    vec2 p = frag / 150.0;
    float warp = fbm(p * 1.4 + 3.7);
    float cloud = fbm(p + warp * 1.6);
    float cloud2 = fbm(p * 2.2 - warp * 1.2 + 8.4);
    float gasK = clamp(uGas, 0.0, 1.0);
    vec3 gasCol = mix(uShade.rgb, uPrimary.rgb,
                      smoothstep(0.25, 0.85, cloud));
    gasCol = mix(gasCol, uGlow.rgb,
                 smoothstep(0.55, 0.95, cloud2) * 0.65);
    gasCol = mix(gasCol, uLight.rgb,
                 smoothstep(0.75, 1.05, cloud * cloud2 * 1.8) * 0.5);
    col = mix(col, gasCol, gasK * (0.35 + 0.65 * smoothstep(0.2, 0.8, cloud)));

    // Polvo oscuro que recorta las nubes.
    float dust = smoothstep(0.62, 0.95, fbm(p * 3.1 + 21.0));
    col = mix(col, uShade.rgb * 0.55, dust * 0.45 * gasK);

    // Estrellas: dos capas, lejanas tenues y cercanas brillantes.
    // En elementos chicos se atenúan para no hacer ruido.
    float starK = clamp(uStars, 0.0, 1.0)
        * smoothstep(26.0, 44.0, min(uW, uH));
    float s = stars(frag, 26.0, 0.5) * 0.5
            + stars(frag + 91.0, 44.0, 0.32);
    col += vec3(1.0, 0.98, 0.94) * s * starK;

    // Borde pintado estilo Neón, difuminado: no una línea lisa,
    // sino el tubo encendido con su halo fundiéndose en el gas.
    // Degradado del acento al secundario recorriendo el contorno.
    float grad = 0.5 + 0.5 * sin((frag.x + frag.y) / 240.0);
    vec3 neon = mix(uPrimary.rgb, uGlow.rgb, grad);
    float ow = max(0.5, uOutline);
    // Halo ancho y tenue que tiñe el gas junto al borde.
    float haloWide = smoothstep(16.0, ow, dEdge);
    col = mix(col, neon, haloWide * haloWide * 0.35 * gasK);
    // Halo medio, el difuminado principal del tubo.
    float halo = smoothstep(7.0, ow * 0.5, dEdge);
    col = mix(col, neon, halo * halo * 0.55);
    // Núcleo encendido, suave en los filos, casi blanco en el centro.
    float core = 1.0 - smoothstep(ow * 0.4, ow * 1.5, dEdge);
    vec3 tube = mix(neon, vec3(1.0), 0.45 * core);
    col = mix(col, tube, core * 0.9);

    fragColor = vec4(col, 1.0) * mask * qt_Opacity;
}
