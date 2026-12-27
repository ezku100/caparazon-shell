#version 440
// Núcleo Glass — las barras sólidas de siempre, pero de vidrio.
//
// Cada barra es una pieza de cristal translúcida: cuerpo teñido con el
// degradado primario -> terciario de la paleta, bisel inclinado que recibe
// luz desde arriba-izquierda (difusa + especular), filo perla, banda
// cáustica interior, sombra de oclusión en el lado en sombra, eco de
// refracción y grano fino. El alfabeto de luz es el mismo de
// components/liquidglass.frag, aplicado aquí sobre la SDF de cada barra.

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    int uColumns;
    float uThickness;
    float uRounding;
    float uW;
    float uH;
    vec4 uPrimary;
    vec4 uSecondary;
    vec4 uTertiary;
    vec4 uSurface;
};
// Fila 0: niveles suavizados por columna.
layout(binding = 1) uniform sampler2D uData;

float cover(float d) {
    return clamp(0.5 - d, 0.0, 1.0);
}

float roundedBox(vec2 p, vec2 halfExt, float r) {
    vec2 q = abs(p) - halfExt + vec2(r);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

vec4 over(vec4 s, vec4 d) {
    return s + d * (1.0 - s.a);
}

// Pieza de vidrio con SDF de caja redondeada: devuelve color premultiplicado
// ya recortado por su cobertura.
vec4 glassBlock(vec2 p, vec2 hs, float rad, vec3 bodyCol, float bodyA,
                float gloss, vec3 pearl, vec3 coolCol) {
    float d = roundedBox(p, hs, rad);
    float cov = cover(d);
    if (cov <= 0.0)
        return vec4(0.0);

    float dIn = max(0.0, -d);
    float fe = min(hs.x, hs.y) * 2.0;
    float bevel = clamp(fe * 0.30, 1.5, 6.0);
    bevel = min(bevel, 0.45 * fe);
    float prof = clamp(1.0 - dIn / max(0.001, bevel), 0.0, 1.0);

    // Normal 2D hacia fuera de la caja redondeada.
    vec2 rq = abs(p) - (hs - vec2(rad));
    vec2 n2 = vec2(0.0, 1.0);
    if (rq.x > 0.0 && rq.y > 0.0)
        n2 = normalize(rq);
    else if (rq.x > rq.y)
        n2 = vec2(1.0, 0.0);
    vec2 sp = vec2(p.x < 0.0 ? -1.0 : 1.0, p.y < 0.0 ? -1.0 : 1.0);
    n2 *= sp;

    vec2 L = normalize(vec2(-0.55, -0.83));
    float nl = dot(n2, L);
    float hi = max(nl, 0.0);
    float lo = max(-nl, 0.0);

    // Bisel 3D: se inclina hacia fuera en el filo y se aplana hacia dentro.
    vec3 N = normalize(vec3(n2 * prof * 1.75 * (0.85 + 0.35 * hi), 1.0));
    vec3 L3 = normalize(vec3(L, 0.72));
    vec3 H3 = normalize(L3 + vec3(0.0, 0.0, 1.0));
    float ndl = max(dot(N, L3), 0.0);
    float spec = pow(max(dot(N, H3), 0.0), 26.0) * prof;

    // Cuerpo translúcido (el fondo se ve a través).
    vec4 col = vec4(bodyCol * bodyA, bodyA);

    // Oclusión interior pegada al filo en el lado en sombra.
    float ao = 0.30 * exp(-(1.0 - prof) * 4.5)
        * (0.30 + 0.70 * lo) * smoothstep(0.0, 0.15, prof);
    col = over(vec4(0.0, 0.0, 0.0, ao), col);

    // Luz difusa del bisel según la normal 3D.
    float ha = (0.16 + 0.30 * ndl + 0.10 * lo) * prof;
    col = over(vec4(pearl * ha, ha), col);

    // Banda cáustica interior (luz concentrada dentro del cristal).
    float cBand = exp(-pow((prof - 0.45) / 0.22, 2.0))
        * smoothstep(0.0, 0.20, prof);
    float ca = (0.12 + 0.12 * hi) * cBand;
    col = over(vec4(coolCol * ca, ca), col);

    // Luz de relleno desde abajo-derecha, teñida del terciario.
    vec3 Lf = normalize(vec3(0.45, 0.55, 0.70));
    float fillD = max(dot(N, Lf), 0.0);
    float fa = 0.10 * fillD * prof;
    vec3 fillLight = mix(uTertiary.rgb, coolCol, 0.55);
    col = over(vec4(fillLight * fa, fa), col);

    // Especular del bisel.
    float sa = 0.55 * spec * (0.55 + 0.45 * hi);
    col = over(vec4(pearl * sa, sa), col);

    // Filo perla pegado al contorno.
    float rim = exp(-pow(dIn / 1.35, 2.0));
    float la = (0.40 + 0.26 * hi) * rim;
    col = over(vec4(pearl * la, la), col);

    // Dispersión sutil de dos tonos en el bisel.
    float disp = exp(-pow((prof - 0.18) / 0.12, 2.0));
    float da = 0.05 * disp * (0.35 + 0.65 * hi);
    vec3 dcol = mix(uSecondary.rgb, uTertiary.rgb, 0.5);
    col = over(vec4(dcol * da, da), col);

    // Brillo suave en el remate superior.
    float sheen = gloss * 0.18 * prof * max(-n2.y, 0.0);
    col = over(vec4(pearl * sheen, sheen), col);

    // Grano fino del vidrio, escalado por la alfa.
    float grain = hash21(floor(p)) - 0.5;
    col.rgb += pearl * (grain * 0.035 * col.a);

    return col * cov;
}

void main() {
    vec2 pc = vec2(v_uv.x * uW, v_uv.y * uH);
    float columns = float(max(8, min(128, uColumns)));
    float pitch = uW / columns;
    int ci = clamp(int(floor(pc.x / pitch)), 0, int(columns) - 1);
    float segW = max(2.0, min(pitch, pitch * clamp(uThickness, 0.1, 1.0)));
    float lx = pc.x - (float(ci) + 0.5) * pitch;
    if (abs(lx) > segW * 0.5 + 1.0) {
        fragColor = vec4(0.0);
        return;
    }

    float level = clamp(texture(uData,
        vec2((float(ci) + 0.5) / 128.0, 0.5)).r, 0.0, 1.0);
    if (level <= 0.01) {
        fragColor = vec4(0.0);
        return;
    }

    float sh = clamp(pow(level, 0.70) * 1.12, 0.0, 1.0);
    float visibleH = max(segW * 0.5, sh * uH * 0.86);
    float radius = segW * 0.5 * clamp(uRounding, 0.0, 1.0);
    float top = uH - visibleH;
    float bottom = uH + segW * 0.5;
    float cy = (top + bottom) * 0.5;
    float halfH = (bottom - top) * 0.5;

    vec2 p = vec2(lx, pc.y - cy);
    vec2 hs = vec2(segW * 0.5, halfH);

    // Degradado de paleta a lo ancho y leve oscurecimiento hacia abajo.
    float colorT = columns > 1.0 ? float(ci) / (columns - 1.0) : 0.0;
    vec3 topCol = mix(uPrimary.rgb, uTertiary.rgb, colorT);
    topCol = mix(topCol, uSecondary.rgb, 0.10);
    float vy = clamp((pc.y - top) / max(1.0, visibleH), 0.0, 1.0);
    vec3 bodyCol = mix(topCol, uTertiary.rgb, 0.28 * vy);

    vec3 accent = clamp(uPrimary.rgb, 0.0, 1.0);
    vec3 baseLight = mix(uSurface.rgb, vec3(0.84, 0.88, 0.94), 0.78);
    vec3 pearl = mix(baseLight, accent, 0.26);
    vec3 coolCol = mix(mix(baseLight, vec3(0.74, 0.82, 0.94), 0.35),
        accent, 0.16);

    float bodyA = 0.26 + 0.10 * (1.0 - vy);
    vec4 col = glassBlock(p, hs, radius, bodyCol, bodyA, 1.0, pearl, coolCol);
    fragColor = col * qt_Opacity;
}
