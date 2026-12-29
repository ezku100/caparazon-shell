#version 440
// Superficie Tinta Acuarela adaptada a máscara, a partir del shader
// de Ezku (multiplesestilos.zip). El original era un panel suelto con
// su propio margen y esquinas: tal cual rompía Caparazón, Cápsula y
// Retro. Aquí la silueta llega como máscara alfa (igual que Cómic y
// Pixel) y la acuarela vive dentro: lavado de pigmento con manchas
// suaves, acumulación de tinta junto al borde, sangrado del terciario,
// grano de papel y contorno de tinta irregular. Estático, sin animar.
//
// Hornear con:  qsb --qt6 -o acuarela.frag.qsb acuarela.frag

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    vec4 uFill;     // relleno del panel
    vec4 uShade;    // pigmento acumulado
    vec4 uLight;    // lavado claro / flores de agua
    vec4 uInk;      // tinta del contorno
    vec4 uPrimary;  // acento de la paleta (tinte del lavado)
    vec4 uTertiary; // segundo pigmento que sangra en manchas
    float uOutline; // grosor de la tinta en px
    float uWash;    // fuerza de las manchas (0 a 1)
    float uGrain;   // grano de papel (0 a 1)
    float uTint;    // cuánto acento tiñe el relleno (0 a 1)
};

layout(binding = 1) uniform sampler2D source;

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

float fbm(vec2 p) {
    float v = 0.0;
    float a = 0.55;
    for (int i = 0; i < 4; ++i) {
        v += a * vnoise(p);
        p = p * 2.03 + vec2(17.3, 9.1);
        a *= 0.5;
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

void main() {
    float mask = maskAt(v_uv);
    if (mask < 0.004) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 px = vec2(1.0 / max(1.0, uW), 1.0 / max(1.0, uH));
    vec2 frag = v_uv * vec2(uW, uH);

    // Distancia al contorno lanzando rayos sobre la máscara, hasta un
    // poco más allá de la tinta (mismo método que Cómic y Pixel).
    float reach = uOutline + 9.0;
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

    // Lavado: manchas grandes deformadas, como pigmento en agua. La
    // escala es en px de pantalla para que barra y menú compartan
    // el mismo tamaño de mancha.
    vec2 warp = vec2(fbm(frag * 0.010 + 3.7), fbm(frag * 0.010 + 9.2));
    float wash = fbm(frag * 0.014 + warp * 1.6);
    vec3 base = mix(uFill.rgb, uPrimary.rgb, clamp(uTint, 0.0, 1.0));
    vec3 col = mix(uShade.rgb, uLight.rgb,
                   clamp(0.18 + 0.85 * wash, 0.0, 1.0));
    col = mix(base, col, clamp(uWash, 0.0, 1.0) * 0.75);

    // Flores de agua: zonas donde el lavado se aclara de golpe.
    float bloom = smoothstep(0.66, 0.86, fbm(frag * 0.020 + warp * 2.2 + 5.0));
    col = mix(col, uLight.rgb, bloom * 0.28 * clamp(uWash, 0.0, 1.0));

    // Sangrado del segundo pigmento en algunas manchas.
    float bleed = smoothstep(0.58, 0.92, fbm(frag * 0.009 + 21.0));
    col = mix(col, uTertiary.rgb * 0.55, bleed * 0.22 * clamp(uWash, 0.0, 1.0));

    // El pigmento se acumula junto al borde al secarse.
    float pooling = 1.0 - smoothstep(0.0, 10.0, dEdge);
    col = mix(col, uShade.rgb, pooling * 0.45);

    // Grano de papel.
    float grain = hash(floor(frag / 1.5)) - 0.5;
    col *= 1.0 + grain * 0.10 * clamp(uGrain, 0.0, 1.0);

    // Contorno de tinta irregular, como trazado a pincel.
    float wob = vnoise(frag * 0.055) - 0.5;
    float w = max(0.5, uOutline * (1.0 + 0.7 * wob));
    float mIn = clamp(0.5 + (dEdge - w), 0.0, 1.0);
    col = mix(uInk.rgb, col, mIn);

    fragColor = vec4(col, 1.0) * mask * qt_Opacity;
}
