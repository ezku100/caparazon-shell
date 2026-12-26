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
// Fila 0: niveles suavizados por columna. Fila 1: picos (peak hold).
layout(binding = 1) uniform sampler2D uData;

// SDF de rectángulo redondeado en píxeles (centro en 0).
float roundedBox(vec2 p, vec2 halfExt, float r) {
    vec2 q = abs(p) - halfExt + vec2(r);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float cover(float d) {
    return clamp(0.5 - d, 0.0, 1.0);
}

void main() {
    // Salida siempre definida: algunos drivers dejan basura en los huecos
    // si un return temprano evita escribir fragColor.
    vec4 acc = vec4(0.0);
    vec2 pc = vec2(v_uv.x * uW, v_uv.y * uH);
    float columns = float(max(8, min(128, uColumns)));
    float colW = uW / columns;
    int ci = clamp(int(floor(pc.x / colW)), 0, int(columns) - 1);

    // Modo espejo: cada mitad recorre todo el espectro desde el centro
    // (banda 0) hacia los bordes (última banda), simétrico izquierda/derecha.
    float band = float(ci);
    if (uMirror != 0) {
        float halfC = columns * 0.5;
        float dist = abs(float(ci) + 0.5 - halfC);
        float ratio = clamp((dist - 0.5) / max(1.0, halfC - 1.0),
            0.0, 1.0);
        band = min(floor(ratio * columns), columns - 1.0);
    }

    float segW = max(2.0, min(colW, colW * clamp(uThickness, 0.1, 1.0)));
    float xPad = (colW - segW) * 0.5;
    float colLeft = float(ci) * colW + xPad;
    float lx = pc.x - (colLeft + segW * 0.5);

    // Filas configurables (4, 8 o 12), con el mismo margen y huecos.
    float rows = float(clamp(uRows, 4, 12));
    float usableH = uH * 0.88;
    float segH = usableH / rows;
    float gap = max(2.0, segH * 0.24);
    float b = uH - pc.y;              // distancia desde el borde inferior
    int s = int(floor(b / segH));
    if (s < 0 || float(s) >= rows) {
        fragColor = acc * qt_Opacity;
        return;
    }

    float segBot = float(s) * segH + gap * 0.5;
    float segTop = (float(s) + 1.0) * segH - gap * 0.5;
    if (b < segBot || b > segTop) {
        fragColor = acc * qt_Opacity;
        return;
    }

    float level = clamp(texture(uData,
        vec2((band + 0.5) / 128.0, 0.25)).r, 0.0, 1.0);
    float peak = clamp(texture(uData,
        vec2((band + 0.5) / 128.0, 0.75)).r, 0.0, 1.0);

    // ── Segmento encendido / parcial ────────────────────────────────
    float lit = level * rows;
    float on = lit - float(s);
    float segA = 0.0;
    if (on >= 1.0)
        segA = 1.0;
    else if (on > 0.25)
        segA = 0.3 + 0.7 * on;

    if (segA > 0.0) {
        float cy = uH - (segBot + segTop) * 0.5;
        float halfH = (segTop - segBot) * 0.5;
        float halfW = segW * 0.5;
        float rad = clamp(uRounding, 0.0, 1.0) * min(halfW, halfH);
        float d = roundedBox(vec2(lx, pc.y - cy),
            vec2(halfW, halfH), rad);
        segA *= cover(d);
        vec3 col = mix(uPrimary.rgb, uTertiary.rgb, float(s) / max(1.0, rows - 1.0));
        acc = vec4(col * segA, segA);
    }

    // ── Pico (peak hold), un escalón por encima ─────────────────────
    if (uPeaks != 0 && peak > 0.06) {
        int peakRow = int(floor(peak * rows - 0.001));
        if (peakRow >= 0 && float(peakRow) < rows) {
            float yTop = uH - (float(peakRow) + 1.0) * segH + gap * 0.5;
            float pH = max(1.5, segH * 0.18);
            float pcy = yTop + pH * 0.5;
            float prad = clamp(uRounding, 0.0, 1.0)
                * min(segW, pH) * 0.5;
            float pd = roundedBox(vec2(lx, pc.y - pcy),
                vec2(segW * 0.5, pH * 0.5), prad);
            float pa = cover(pd) * 0.95;
            if (pa > 0.0) {
                vec3 pcol = mix(uTertiary.rgb, vec3(1.0), 0.45);
                acc = vec4(pcol * pa, pa) + acc * (1.0 - pa);
            }
        }
    }

    fragColor = acc * qt_Opacity;
}
