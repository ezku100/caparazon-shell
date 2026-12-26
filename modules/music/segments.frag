#version 440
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
    vec4 uTertiary;
};
// Fila 0: niveles suavizados por columna. Fila 1 (si uPeaks): picos.
layout(binding = 1) uniform sampler2D uData;

float roundedBox(vec2 p, vec2 halfExt, float r) {
    vec2 q = abs(p) - halfExt + vec2(r);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float cover(float d) {
    return clamp(0.5 - d, 0.0, 1.0);
}

void main() {
    vec2 pc = vec2(v_uv.x * uW, v_uv.y * uH);
    float columns = float(max(8, min(128, uColumns)));
    float colW = uW / columns;
    int ci = clamp(int(floor(pc.x / colW)), 0, int(columns) - 1);

    // Modo espejo: cada mitad recorre todo el espectro desde el centro
    // (banda 0) hacia los bordes (última banda), simétrico izquierda/derecha.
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

    float lvRow = uPeaks != 0 ? 0.25 : 0.5;
    float level = clamp(texture(uData,
        vec2((band + 0.5) / 128.0, lvRow)).r, 0.0, 1.0);
    float peak = uPeaks != 0 ? clamp(texture(uData,
        vec2((band + 0.5) / 128.0, 0.75)).r, 0.0, 1.0) : 0.0;

    // Filas configurables (4, 8 o 12) y mismo margen superior que Núcleo.
    float rows = float(clamp(uRows, 4, 12));
    float maxH = uH * 0.86;
    float gap = max(1.5, maxH / rows * 0.14);
    float segH = (maxH - gap * (rows - 1.0)) / rows;
    float stride = segH + gap;

    float barH = max(segW * 0.5,
        clamp(pow(level, 0.70) * 1.12, 0.0, 1.0) * maxH);
    float barTop = uH - barH;
    // En espejo el color también se refleja desde el centro.
    vec3 col = mix(uPrimary.rgb, uTertiary.rgb, colorT);

    vec4 acc = vec4(0.0);

    // ── Segmentos de la barra ────────────────────────────────────────
    if (level > 0.01) {
        float d = uH - pc.y;
        int s = int(floor(d / stride));
        if (s >= 0 && float(s) < rows) {
            float rem = d - float(s) * stride;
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
                    float sdf = roundedBox(vec2(lx, pc.y - cy),
                        vec2(halfW, hSeg * 0.5), rad);
                    float cov = cover(sdf);
                    acc = vec4(col * cov, cov);
                }
            }
        }
    }

    // ── Pico opcional: barra fina por encima de la barra ─────────────
    if (uPeaks != 0 && peak > 0.03) {
        float peakH = max(segW * 0.5,
            clamp(pow(peak, 0.70) * 1.12, 0.0, 1.0) * maxH);
        float yTopP = uH - peakH;
        float pH = max(1.5, segH * 0.20);
        float cyP = clamp(yTopP - pH * 0.5, pH * 0.5, uH - pH * 0.5);
        float pW = max(segW * 0.55, segW - 2.0);
        float prad = clamp(uRounding, 0.0, 1.0) * min(pW, pH) * 0.5;
        float pd = roundedBox(vec2(lx, pc.y - cyP),
            vec2(pW * 0.5, pH * 0.5), prad);
        float pa = cover(pd) * 0.95;
        if (pa > 0.0) {
            vec3 pcol = mix(uTertiary.rgb, vec3(1.0), 0.45);
            acc = vec4(pcol * pa, pa) + acc * (1.0 - pa);
        }
    }

    fragColor = acc * qt_Opacity;
}
