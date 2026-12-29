#version 440
// Superficie Nevada adaptada a máscara, a partir del shader de
// Ezku (snow.zip, "Nevada navideña"). El original era un panel
// suelto con margen propio para carámbanos: tal cual rompía
// Caparazón, Cápsula y Retro. Aquí la silueta llega como máscara
// alfa (igual que los otros estilos) y la nevada vive dentro,
// animada: copos en tres capas cayendo, nieve acumulada arriba,
// escarcha con destellos en el borde y carámbanos por dentro del
// borde inferior. El reloj lo pone NevadaSurface y se pausa en
// Modo Gaming.
//
// Hornear con:  qsb --qt6 -o nevada.frag.qsb nevada.frag

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    vec4 uFill;     // velo de invierno
    vec4 uShade;    // sombra del velo
    vec4 uLight;    // luz del velo
    vec4 uInk;      // remate helado del borde
    vec4 uPrimary;  // acento de la paleta (tinte del velo)
    vec4 uSnow;     // color de la nieve
    float uOutline; // grosor del filo helado en px
    float uSnowAmt; // fuerza de la nevada (0 a 1)
    float uTime;    // segundos, para la caída de copos
    float uTint;    // cuánto acento tiñe el velo (0 a 1)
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
               mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
               f.y);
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
    float time = uTime;
    float amt = clamp(uSnowAmt, 0.0, 1.0);

    // Distancia al contorno lanzando rayos sobre la máscara (mismo
    // método que los otros estilos), para la escarcha del borde.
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

    // Velo de invierno teñido con el acento, más claro arriba.
    vec3 base = mix(uFill.rgb, uPrimary.rgb, clamp(uTint, 0.0, 1.0));
    float gy = clamp(frag.y / max(1.0, uH), 0.0, 1.0);
    vec3 col = mix(mix(base, uLight.rgb, 0.16), mix(base, uShade.rgb, 0.35), gy);

    // Copos: tres capas que caen a distinta velocidad; la cercana
    // son cristales de seis puntas que giran despacio.
    float snow = 0.0;
    for (int i = 0; i < 3; i++) {
        float S = (i == 0) ? 12.0 : ((i == 1) ? 20.0 : 34.0);
        float spd = (i == 0) ? 16.0 : ((i == 1) ? 28.0 : 46.0);
        float la = (i == 0) ? 0.55 : ((i == 1) ? 0.75 : 0.95);
        vec2 pp = vec2(frag.x + float(i) * 37.0, frag.y - time * spd) / S;
        vec2 cell = floor(pp);
        vec2 local = fract(pp) - 0.5;
        float h1 = hash(cell + float(i) * 17.0);
        float h2 = hash(cell + 31.0 + float(i));
        float h3 = hash(cell + 77.0);
        vec2 o = vec2((h2 - 0.5) * 0.24
                      + 0.16 * sin(time * (0.6 + h1) + h3 * 6.2831),
                      (h3 - 0.5) * 0.24);
        float rad = mix(0.07, 0.15, h2);
        float present = step(1.0 - 0.42 * amt, h1);
        vec2 l = local - o;
        float d = length(l);
        float a;
        if (i == 2) {
            float ang = atan(l.y, l.x) + time * 0.6 * (h3 - 0.5);
            float arm = pow(abs(cos(3.0 * ang)), 6.0);
            a = 1.0 - smoothstep(-0.01, 0.04, d - rad * (0.45 + 0.95 * arm));
        } else if (i == 1) {
            a = 1.0 - smoothstep(rad * 0.3, rad, d);
        } else {
            a = 1.0 - smoothstep(rad * 0.5, rad, d);
        }
        snow += a * present * la;
    }
    col = mix(col, uSnow.rgb, clamp(snow, 0.0, 1.0) * amt);

    // Nieve acumulada en el borde de arriba (no en piezas bajas,
    // donde taparía el contenido).
    float capK = smoothstep(52.0, 84.0, uH) * amt;
    float hgt = 3.5 + 3.0 * vnoise(vec2(frag.x * 0.09, 1.0))
              + 2.0 * vnoise(vec2(frag.x * 0.23, 5.0));
    float cap = 1.0 - smoothstep(hgt - 1.0, hgt + 0.5, frag.y);
    vec3 capc = mix(uSnow.rgb, uSnow.rgb * vec3(0.78, 0.86, 0.98),
                    smoothstep(0.0, hgt, frag.y));
    col = mix(col, capc, cap * capK);

    // Carámbanos por dentro del borde inferior, en piezas altas.
    float iceK = smoothstep(70.0, 120.0, uH) * amt;
    float ix = floor(frag.x / 13.0);
    float iu = fract(frag.x / 13.0) - 0.5;
    float ilen = 3.0 + 6.0 * hash(vec2(ix, 2.0));
    float iy = uH - frag.y;
    float iw = 3.2 * (1.0 - iy / ilen);
    float ic = (1.0 - smoothstep(iw - 0.5, iw + 0.5, abs(iu * 13.0)))
             * step(iy, ilen);
    vec3 icec = mix(vec3(0.75, 0.9, 1.0), vec3(1.0), 0.5 - abs(iu));
    col = mix(col, icec, ic * 0.85 * iceK);

    // Escarcha: filo helado difuminado y destellos junto al borde.
    vec3 ice = mix(uSnow.rgb, vec3(0.6, 0.85, 1.0), 0.5);
    float frost = smoothstep(7.0, max(0.5, uOutline) * 0.5, dEdge);
    col = mix(col, ice, frost * frost * 0.4 * amt);
    float line = 1.0 - smoothstep(max(0.5, uOutline) * 0.4,
                                  max(0.5, uOutline) * 1.6, dEdge);
    col = mix(col, mix(ice, vec3(1.0), 0.4), line * 0.75);
    float rnd = hash(floor(frag / 6.0) + 11.0);
    float tw = pow(max(0.0, sin(time * 2.0 + rnd * 50.0)), 10.0);
    float sp = step(0.9, rnd) * tw
             * (1.0 - smoothstep(0.0, 0.3, length(fract(frag / 6.0) - 0.5)))
             * smoothstep(9.0, 2.0, dEdge);
    col = mix(col, vec3(1.0), clamp(sp, 0.0, 1.0) * amt);

    fragColor = vec4(col, 1.0) * mask * qt_Opacity;
}
