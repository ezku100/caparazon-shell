#version 440
// Segmentos Glass — el ecualizador troceado de Segmentos, ahora con cada
// bloque tallado en vidrio.
//
// Se conservan columnas, filas configurables (4, 8 o 12), grosor, redondeo,
// picos opcionales y modo espejo, y la lectura de la textura 128×2. Cada
// bloque es una pieza independiente con cuerpo translúcido teñido por la
// columna, bisel 3D iluminado desde arriba-izquierda, filo perla, cáustica
// interior, especular, dispersión sutil y grano, con el mismo lenguaje de
// luz que components/liquidglass.frag.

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
    int uRows;
    int uPeaks;
    int uMirror;
    vec4 uPrimary;
    vec4 uSecondary;
    vec4 uTertiary;
    vec4 uSurface;
};
// Fila 0: niveles suavizados por columna. Fila 1 (si uPeaks): picos.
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

vec4 glassBlock(vec2 p, vec2 hs, float rad, vec3 bodyCol, float bodyA,
                float gloss, vec3 pearl, vec3 coolCol) {
    float d = roundedBox(p, hs, rad);
    float cov = cover(d);
    if (cov <= 0.0)
        return vec4(0.0);

    float dIn = max(0.0, -d);
    float fe = min(hs.x, hs.y) * 2.0;
    float bevel = clamp(fe * 0.30, 1.5, 5.5);
    bevel = min(bevel, 0.45 * fe);
    float prof = clamp(1.0 - dIn / max(0.001, bevel), 0.0, 1.0);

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

    vec3 N = normalize(vec3(n2 * prof * 1.75 * (0.85 + 0.35 * hi), 1.0));
    vec3 L3 = normalize(vec3(L, 0.72));
    vec3 H3 = normalize(L3 + vec3(0.0, 0.0, 1.0));
    float ndl = max(dot(N, L3), 0.0);
    float spec = pow(max(dot(N, H3), 0.0), 26.0) * prof;

    vec4 col = vec4(bodyCol * bodyA, bodyA);

    float ao = 0.30 * exp(-(1.0 - prof) * 4.5)
        * (0.30 + 0.70 * lo) * smoothstep(0.0, 0.15, prof);
    col = over(vec4(0.0, 0.0, 0.0, ao), col);

    float ha = (0.16 + 0.30 * ndl + 0.10 * lo) * prof;
    col = over(vec4(pearl * ha, ha), col);

    float cBand = exp(-pow((prof - 0.45) / 0.22, 2.0))
        * smoothstep(0.0, 0.20, prof);
    float ca = (0.12 + 0.12 * hi) * cBand;
    col = over(vec4(coolCol * ca, ca), col);

    vec3 Lf = normalize(vec3(0.45, 0.55, 0.70));
    float fillD = max(dot(N, Lf), 0.0);
    float fa = 0.10 * fillD * prof;
    vec3 fillLight = mix(uTertiary.rgb, coolCol, 0.55);
    col = over(vec4(fillLight * fa, fa), col);

    float sa = 0.55 * spec * (0.55 + 0.45 * hi);
    col = over(vec4(pearl * sa, sa), col);

    float rim = exp(-pow(dIn / 1.30, 2.0));
    float la = (0.40 + 0.26 * hi) * rim;
    col = over(vec4(pearl * la, la), col);

    float disp = exp(-pow((prof - 0.18) / 0.12, 2.0));
    float da = 0.05 * disp * (0.35 + 0.65 * hi);
    vec3 dcol = mix(uSecondary.rgb, uTertiary.rgb, 0.5);
    col = over(vec4(dcol * da, da), col);

    float sheen = gloss * 0.16 * prof * max(-n2.y, 0.0);
    col = over(vec4(pearl * sheen, sheen), col);

    float grain = hash21(floor(p)) - 0.5;
    col.rgb += pearl * (grain * 0.035 * col.a);

    return col * cov;
}

void main() {
    vec2 pc = vec2(v_uv.x * uW, v_uv.y * uH);
    float columns = float(max(8, min(128, uColumns)));
    float colW = uW / columns;
    int ci = clamp(int(floor(pc.x / colW)), 0, int(columns) - 1);

    // Modo espejo: cada mitad recorre todo el espectro desde el centro.
    float band = float(ci);
    float colorT = columns > 1.0 ? float(ci) / (columns - 1.0) : 0.0;
    if (uMirror != 0) {
        float halfC = columns * 0.5;
        float dist = abs(float(ci) + 0.5 - halfC);
        float ratio = clamp((dist - 0.5) / max(1.0, halfC - 1.0),
            0.0, 1.0);
        band = min(floor(ratio * columns), columns - 1.0);
        colorT = ratio;
    }

    float segW = max(2.0, min(colW, colW * clamp(uThickness, 0.1, 1.0)));
    float xPad = (colW - segW) * 0.5;
    float colLeft = float(ci) * colW + xPad;
    float lx = pc.x - (colLeft + segW * 0.5);
    if (abs(lx) > segW * 0.5 + 1.0) {
        fragColor = vec4(0.0);
        return;
    }

    float lvRow = uPeaks != 0 ? 0.25 : 0.5;
    float level = clamp(texture(uData,
        vec2((band + 0.5) / 128.0, lvRow)).r, 0.0, 1.0);
    float peak = uPeaks != 0 ? clamp(texture(uData,
        vec2((band + 0.5) / 128.0, 0.75)).r, 0.0, 1.0) : 0.0;

    // Luz de paleta compartida por todos los bloques.
    vec3 accent = clamp(uPrimary.rgb, 0.0, 1.0);
    vec3 baseLight = mix(uSurface.rgb, vec3(0.84, 0.88, 0.94), 0.78);
    vec3 pearl = mix(baseLight, accent, 0.26);
    vec3 coolCol = mix(mix(baseLight, vec3(0.74, 0.82, 0.94), 0.35),
        accent, 0.16);

    float rows = float(clamp(uRows, 4, 12));
    float maxH = uH * 0.86;
    float gap = max(1.5, maxH / rows * 0.14);
    float segH = (maxH - gap * (rows - 1.0)) / rows;
    float stride = segH + gap;

    vec4 acc = vec4(0.0);

    // ── Bloques de cristal de la barra ──────────────────────────────
    if (level > 0.01) {
        float barH = max(segW * 0.5,
            clamp(pow(level, 0.70) * 1.12, 0.0, 1.0) * maxH);
        float barTop = uH - barH;
        float dUp = uH - pc.y;
        int s = int(floor(dUp / stride));
        if (s >= 0 && float(s) < rows) {
            float rem = dUp - float(s) * stride;
            float rowBottom = uH - float(s) * stride;
            float rowTop = rowBottom - segH;
            if (rem <= segH && rowBottom > barTop) {
                float yTop = max(rowTop, barTop);
                float hSeg = rowBottom - yTop;
                if (hSeg > 0.05) {
                    float cy = yTop + hSeg * 0.5;
                    float halfW = segW * 0.5;
                    float rad = clamp(uRounding, 0.0, 1.0)
                        * min(segW, segH) * 0.5;
                    rad = min(rad, min(halfW, hSeg * 0.5));
                    vec2 p = vec2(lx, pc.y - cy);
                    vec2 hs = vec2(halfW, hSeg * 0.5);

                    vec3 baseCol = mix(uPrimary.rgb, uTertiary.rgb, colorT);
                    baseCol = mix(baseCol, uSecondary.rgb, 0.08);
                    float rowT = rows > 1.0
                        ? 1.0 - float(s) / (rows - 1.0) : 0.0;
                    vec3 bodyCol = mix(baseCol, uTertiary.rgb,
                        0.12 * (1.0 - rowT));
                    float bodyA = 0.28 + 0.08 * rowT;
                    acc = glassBlock(p, hs, rad, bodyCol, bodyA, 1.0,
                        pearl, coolCol);
                }
            }
        }
    }

    // ── Pico opcional: astilla de vidrio perla sobre la barra ───────
    if (uPeaks != 0 && peak > 0.03) {
        float peakH = max(segW * 0.5,
            clamp(pow(peak, 0.70) * 1.12, 0.0, 1.0) * maxH);
        float yTopP = uH - peakH;
        float pH = max(1.5, segH * 0.20);
        float cyP = clamp(yTopP - pH * 0.5, pH * 0.5, uH - pH * 0.5);
        float pW = max(segW * 0.55, segW - 2.0);
        float prad = clamp(uRounding, 0.0, 1.0) * min(pW, pH) * 0.5;
        vec2 pp = vec2(lx, pc.y - cyP);
        vec2 phs = vec2(pW * 0.5, pH * 0.5);
        vec3 pcol = mix(mix(uTertiary.rgb, uPrimary.rgb, 0.35), pearl, 0.50);
        vec4 pk = glassBlock(pp, phs, prad, pcol, 0.48, 0.8,
            pearl, coolCol);
        if (pk.a > 0.0)
            acc = pk + acc * (1.0 - pk.a);
    }

    fragColor = acc * qt_Opacity;
}
