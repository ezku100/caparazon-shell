#version 440
// Oleaje Glass — la misma ola de Oleaje, tallada en vidrio.
//
// La cresta conserva los cuatro armónicos y la fase de Oleaje; el cuerpo
// deja de ser opaco y pasa a ser una lámina de cristal translúcida: más
// teñida junto a la cresta y más clara hacia el fondo, con un bisel ancho
// inclinado hacia la luz, filo perla en la cresta, cáustica interior, eco
// de refracción, dispersión sutil y grano. Sigue sin fondo opaco: debajo
// de la ola sólo hay transparencia.

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uPhase;
    float uSpan;
    float uPixelH;
    float uW;
    float uH;
    vec4 uPrimary;
    vec4 uSecondary;
    vec4 uTertiary;
    vec4 uSurface;
};

float tanh_(float x) {
    return 1.0 - 2.0 / (exp(2.0 * x) + 1.0);
}

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

vec4 over(vec4 s, vec4 d) {
    return s + d * (1.0 - s.a);
}

void main() {
    const float PI = 3.14159265;
    float t = clamp(v_uv.x, 0.0, 1.0);
    vec2 pc = vec2(v_uv.x * uW, v_uv.y * uH);

    float a1 = 6.0 * PI * t + uPhase;
    float a2 = 10.0 * PI * t - 1.31 * uPhase + 0.9;
    float a3 = 16.0 * PI * t + 0.73 * uPhase + 1.7;
    float a4 = 26.0 * PI * t - 1.9 * uPhase + 3.4;
    float wave = 0.36 * sin(a1) + 0.26 * sin(a2)
        + 0.14 * sin(a3) + 0.07 * sin(a4);
    float dwave = 0.36 * 6.0 * PI * cos(a1) + 0.26 * 10.0 * PI * cos(a2)
        + 0.14 * 16.0 * PI * cos(a3) + 0.07 * 26.0 * PI * cos(a4);

    float th = tanh_(wave * 1.15);
    float crest = 1.0 - uSpan * (0.5 + 0.5 * th);
    float dcrest = -uSpan * 0.5 * (1.0 - th * th) * 1.15 * dwave;

    float crestPx = crest * uH;
    // d > 0 dentro de la ola (debajo de la cresta).
    float d = pc.y - crestPx;
    float cov = clamp(d + 0.5, 0.0, 1.0);
    if (cov <= 0.0) {
        fragColor = vec4(0.0);
        return;
    }

    float dIn = max(d, 0.0);
    float bevel = clamp(uH * 0.10, 10.0, 26.0);
    float prof = clamp(1.0 - dIn / bevel, 0.0, 1.0);

    // Normal exterior de la curva (hacia arriba) desde su pendiente.
    float slopePx = dcrest * (uH / max(1.0, uW));
    vec2 n2 = normalize(vec2(slopePx, -1.0));
    vec2 L = normalize(vec2(-0.55, -0.83));
    float nl = dot(n2, L);
    float hi = max(nl, 0.0);
    float lo = max(-nl, 0.0);

    vec3 N = normalize(vec3(n2 * prof * 2.1 * (0.80 + 0.40 * hi), 1.0));
    vec3 L3 = normalize(vec3(L, 0.72));
    vec3 H3 = normalize(L3 + vec3(0.0, 0.0, 1.0));
    float ndl = max(dot(N, L3), 0.0);
    float spec = pow(max(dot(N, H3), 0.0), 28.0) * prof;

    // Luz de paleta (perla cálida, nunca blanco puro).
    vec3 accent = clamp(uPrimary.rgb, 0.0, 1.0);
    vec3 baseLight = mix(uSurface.rgb, vec3(0.84, 0.88, 0.94), 0.78);
    vec3 pearl = mix(baseLight, accent, 0.26);
    vec3 coolCol = mix(mix(baseLight, vec3(0.74, 0.82, 0.94), 0.35),
        accent, 0.16);

    // Degradado primario -> terciario con codo en 0.55, como Oleaje.
    vec3 mid = mix(uPrimary.rgb, uTertiary.rgb, 0.5);
    vec3 fillCol = t < 0.55
        ? mix(uPrimary.rgb, mid, t / 0.55)
        : mix(mid, uTertiary.rgb, (t - 0.55) / 0.45);

    // Cuerpo de cristal: tinte concentrado junto a la cresta y más
    // transparente hacia el fondo, para que se vea el escritorio detrás.
    float depthFade = smoothstep(0.0, max(1.0, bevel * 2.4), dIn);
    float bodyA = mix(0.36, 0.12, depthFade);
    vec4 col = vec4(fillCol * bodyA, bodyA);

    // Sombra interior en el lado que no mira a la luz.
    float ao = 0.28 * exp(-(1.0 - prof) * 4.2)
        * (0.25 + 0.75 * lo) * smoothstep(0.0, 0.15, prof);
    col = over(vec4(0.0, 0.0, 0.0, ao), col);

    // Difusa del bisel según la normal 3D.
    float ha = (0.16 + 0.32 * ndl + 0.10 * lo) * prof;
    col = over(vec4(pearl * ha, ha), col);

    // Cáustica interior: banda de luz justo dentro del filo.
    float cBand = exp(-pow((prof - 0.46) / 0.22, 2.0))
        * smoothstep(0.0, 0.20, prof);
    float ca = (0.12 + 0.14 * ndl) * cBand;
    col = over(vec4(coolCol * ca, ca), col);

    // Luz de relleno desde abajo-derecha (terciario).
    vec3 Lf = normalize(vec3(0.45, 0.55, 0.70));
    float fillD = max(dot(N, Lf), 0.0);
    float fa = 0.12 * fillD * prof;
    vec3 fillLight = mix(uTertiary.rgb, coolCol, 0.55);
    col = over(vec4(fillLight * fa, fa), col);

    // Especular del bisel.
    float sa = 0.58 * spec * (0.55 + 0.45 * hi);
    col = over(vec4(pearl * sa, sa), col);

    // Filo perla de la cresta.
    float rim = exp(-pow(dIn / 1.5, 2.0));
    float la = (0.40 + 0.26 * hi) * rim;
    col = over(vec4(pearl * la, la), col);

    // Eco de refracción una línea más abajo.
    float echo = exp(-pow((dIn - bevel * 0.55) / 1.8, 2.0));
    float ea = 0.10 * echo * (0.40 + 0.60 * hi);
    col = over(vec4(coolCol * ea, ea), col);

    // Dispersión sutil de dos tonos.
    float disp = exp(-pow((prof - 0.20) / 0.13, 2.0));
    float da = 0.05 * disp * (0.35 + 0.65 * max(hi, lo));
    vec3 dcol = mix(uSecondary.rgb, uTertiary.rgb, 0.5);
    col = over(vec4(dcol * da, da), col);

    // Sheen muy suave en la parte alta de la franja.
    float sheen = 0.06 * (1.0 - smoothstep(0.0, 0.45, v_uv.y))
        * (0.35 + 0.65 * ndl);
    col = over(vec4(pearl * sheen, sheen), col);

    // Grano fino del vidrio.
    float grain = hash21(floor(pc)) - 0.5;
    col.rgb += pearl * (grain * 0.045 * col.a);

    fragColor = col * cov * qt_Opacity;
}
