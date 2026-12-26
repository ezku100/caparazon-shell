#version 440
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    int uMode;
    int uEffect;
    int uHasActivity;
    float uW;
    float uH;
    float uInset;
    float uSpacing;
    float uRadius;
    float uWidthRatio;
    float uRounding;
    float uSolidWidth;
    float uSolidRounding;
    float uWaveAmp;
    float uBarHeightRatio;
    float uCount;
    float uDataCount;
    float uMinH;
    float uMaxH;
    float uEdgeW;
    float uGlowW;
    float uGlowOp;
    float uPhase;
    float uPulse;
    float uBass;
    float uTreble;
    float uBeat;
    vec4 uPrimary;
    vec4 uTertiary;
    vec4 uMareaColor;
    vec4 uMareaEdge;
    vec4 uMareaTertiary;
};
layout(binding = 1) uniform sampler2D uData;

const float PI = 3.14159265358979;

float cover(float d) {
    return clamp(0.5 - d, 0.0, 1.0);
}

float roundedBox(vec2 p, vec2 halfExt, float r) {
    vec2 q = abs(p) - halfExt + vec2(r);
    return length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - r;
}

float sampleData(float idx) {
    float n = max(1.0, uDataCount);
    float i = clamp(floor(idx + 0.5), 0.0, n - 1.0);
    return clamp(texture(uData, vec2((i + 0.5) / 128.0, 0.5)).r, 0.0, 1.0);
}

float smoothData(float t) {
    float n = max(1.0, uDataCount);
    if (n <= 1.0)
        return sampleData(0.0);
    float pos = clamp(t, 0.0, 1.0) * (n - 1.0);
    float i1 = floor(pos);
    float f = pos - i1;
    float p0 = sampleData(max(i1 - 1.0, 0.0));
    float p1 = sampleData(i1);
    float p2 = sampleData(min(i1 + 1.0, n - 1.0));
    float p3 = sampleData(min(i1 + 2.0, n - 1.0));
    float f2 = f * f;
    float f3 = f2 * f;
    float v = 0.5 * ((2.0 * p1)
        + (-p0 + p2) * f
        + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f2
        + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f3);
    return clamp(v, 0.0, 1.0);
}

// ── Escamas (barras) ────────────────────────────────────────────────
vec4 drawBars(vec2 pc) {
    if (uHasActivity == 0)
        return vec4(0.0);
    float n = max(1.0, uCount);
    float x0 = pc.x - uInset;
    float contentW = max(1.0, uW - 2.0 * uInset);
    if (x0 < 0.0 || x0 > contentW)
        return vec4(0.0);
    float pitch = contentW / n;
    float gap = uWidthRatio > 0.0
        ? pitch * (1.0 - clamp(uWidthRatio, 0.0, 1.0)) : uSpacing;
    float barW = uWidthRatio > 0.0
        ? pitch * clamp(uWidthRatio, 0.0, 1.0)
        : max(1.0, pitch - gap);
    int ci = int(floor(x0 / pitch));
    if (ci < 0 || float(ci) >= n)
        return vec4(0.0);
    float lx = x0 - (float(ci) + 0.5) * pitch;
    if (abs(lx) > barW * 0.5)
        return vec4(0.0);
    float level = sampleData(float(ci));
    float barH = max(2.0, level * uH * uBarHeightRatio);
    float radius = uRounding >= 0.0
        ? barW * 0.5 * clamp(uRounding, 0.0, 1.0)
        : min(uRadius, barW * 0.5);
    float cy = uH - barH * 0.5;
    float d = roundedBox(vec2(lx, pc.y - cy),
        vec2(barW * 0.5, barH * 0.5), radius);
    float cov = cover(d);
    vec3 col = mix(uPrimary.rgb, uTertiary.rgb,
        n > 1.0 ? float(ci) / (n - 1.0) : 0.0);
    return vec4(col * cov, cov);
}

// ── Mareas (onda suave translúcida) ─────────────────────────────────
vec4 drawWaves(vec2 pc) {
    if (uHasActivity == 0)
        return vec4(0.0);
    float t = pc.x / max(1.0, uW);
    float level = smoothData(t);
    float yc = uH - level * uH * uWaveAmp;
    // Relleno translúcido por debajo de la curva.
    float fillMask = clamp(pc.y - yc + 0.5, 0.0, 1.0);
    vec4 fill = vec4(uPrimary.rgb * 0.34, 0.34);
    vec4 acc = vec4(fill.rgb * fillMask, fill.a * fillMask);
    // Trazo de 1.5 px (medio ancho 0.75).
    float dist = abs(pc.y - yc);
    float cov = clamp(0.75 + 0.5 - dist, 0.0, 1.0);
    acc = vec4(uPrimary.rgb * cov, cov) + acc * (1.0 - cov);
    return acc;
}

// ── Núcleo (barras sólidas) ─────────────────────────────────────────
vec4 drawSolid(vec2 pc) {
    if (uHasActivity == 0)
        return vec4(0.0);
    float n = max(1.0, uCount);
    float pitch = uW / n;
    float barW = max(2.0, pitch * clamp(uSolidWidth, 0.1, 1.0));
    int ci = int(floor(pc.x / pitch));
    if (ci < 0 || float(ci) >= n)
        return vec4(0.0);
    float lx = pc.x - (float(ci) + 0.5) * pitch;
    if (abs(lx) > barW * 0.5)
        return vec4(0.0);
    float level = sampleData(float(ci));
    if (level <= 0.01)
        return vec4(0.0);
    float sh = clamp(pow(level, 0.70) * 1.12, 0.0, 1.0);
    float visibleH = max(barW * 0.5, sh * uH * 0.86);
    float radius = barW * 0.5 * clamp(uSolidRounding, 0.0, 1.0);
    float top = uH - visibleH;
    float bottom = uH + barW * 0.5;
    float cy = (top + bottom) * 0.5;
    float halfH = (bottom - top) * 0.5;
    float d = roundedBox(vec2(lx, pc.y - cy),
        vec2(barW * 0.5, halfH), radius);
    float cov = cover(d);
    vec3 col = mix(uPrimary.rgb, uTertiary.rgb,
        n > 1.0 ? float(ci) / (n - 1.0) : 0.0);
    return vec4(col * cov, cov);
}

// ── Modo Marea (siete efectos) ──────────────────────────────────────
float mareaCurve(float t, float phase) {
    float minH = clamp(uMinH, 0.0, uH);
    float maxH = max(minH, clamp(uMaxH, 0.0, uH));
    float topY = minH;
    float bottomY = max(topY, maxH - uEdgeW * 0.5);
    float midY = (topY + bottomY) * 0.5;
    float beatAmp = uEffect == 5 ? 1.0 + 0.28 * uBeat : 1.0;
    float amp = (bottomY - topY) * 0.5
        * (0.42 + 0.58 * uPulse) * beatAmp;
    float wave = 0.36 * sin(2.0 * PI * 4.0 * t + phase)
        + 0.28 * sin(2.0 * PI * 7.0 * t - phase * 1.31 + 0.9)
        + 0.21 * sin(2.0 * PI * 13.0 * t + phase * 0.73 + 1.7)
        + 0.15 * sin(2.0 * PI * 19.0 * t - phase * 1.9 + 3.4);
    float norm = clamp(wave * 1.3, -1.0, 1.0);
    return clamp(midY + norm * amp, topY, bottomY);
}

vec4 strokeOver(vec4 acc, float dist, float width, vec3 col, float alpha) {
    float halfW = width * 0.5;
    float cov = clamp(halfW + 0.5 - abs(dist), 0.0, 1.0) * alpha;
    return vec4(col * cov, cov) + acc * (1.0 - cov);
}

vec4 drawMarea(vec2 pc) {
    float t = clamp(pc.x / max(1.0, uW), 0.0, 1.0);
    float yc = mareaCurve(t, uPhase);
    float underlap = max(uEdgeW, uGlowW) * 0.5 + 1.0;
    vec4 acc = vec4(0.0);
    vec3 edgeCol = uMareaEdge.rgb;
    vec3 tertiaryCol = uMareaTertiary.rgb;

    if (uEffect == 6) {
        // Rompeolas: barra recta sólida y el Oleaje colgando debajo.
        float barH = clamp(uMinH, 0.0, uH);
        float barMask = clamp(barH - pc.y + 0.5, 0.0, 1.0);
        acc = vec4(uMareaColor.rgb * barMask, barMask);
        float waveMask = clamp(yc - pc.y + 0.5, 0.0, 1.0)
            * clamp(pc.y - barH + 0.5, 0.0, 1.0);
        vec3 grad = mix(edgeCol, tertiaryCol, t);
        acc = vec4(grad * waveMask, waveMask) + acc * (1.0 - waveMask);
        // Sombra corta bajo la barra recta.
        if (pc.y >= barH && pc.y <= barH + 6.0) {
            float sa = 0.24 * (1.0 - (pc.y - barH) / 6.0);
            acc = vec4(0.0, 0.0, 0.0, sa) + acc * (1.0 - sa);
        }
        // Filo tenue de la barra recta.
        float edgeLine = clamp(1.0 - abs(pc.y - (barH - 0.5)), 0.0, 1.0);
        edgeLine *= 0.38;
        acc = vec4(edgeCol * edgeLine, edgeLine) + acc * (1.0 - edgeLine);
        // Cresta del Oleaje, un poco más clara.
        vec3 lightEdge = min(edgeCol * 1.30, vec3(1.0));
        acc = strokeOver(acc, pc.y - yc, uEdgeW, lightEdge, 1.0);
        return acc;
    }

    float fillMask = clamp(yc + underlap - pc.y + 0.5, 0.0, 1.0);
    float stopT = clamp((uEffect == 1 ? uMinH : uMinH * 0.5)
        / max(1.0, uH), 0.0, 1.0);
    float tY = clamp(pc.y / max(1.0, uH), 0.0, 1.0);

    vec3 fillCol;
    if (uEffect == 4) {
        // Marea bicolor: fondo -> acento -> terciario.
        fillCol = tY < stopT
            ? mix(uMareaColor.rgb, edgeCol,
                stopT > 0.0 ? tY / stopT : 1.0)
            : mix(edgeCol, tertiaryCol,
                stopT < 1.0 ? (tY - stopT) / (1.0 - stopT) : 0.0);
    } else if (uEffect == 2 || uEffect == 3) {
        // Orilla / Cresta con halo: relleno plano.
        fillCol = uMareaColor.rgb;
    } else {
        // Ola, Bajamar y Pulso: fondo hasta el codo y acento al final.
        fillCol = tY < stopT
            ? uMareaColor.rgb
            : mix(uMareaColor.rgb, edgeCol,
                stopT < 1.0 ? (tY - stopT) / (1.0 - stopT) : 1.0);
    }

    acc = vec4(fillCol * fillMask, fillMask);

    if (uEffect == 5) {
        float haloA = 0.16 + 0.60 * uBeat;
        acc = strokeOver(acc, pc.y - yc,
            uGlowW + 5.0 * uBeat, edgeCol, haloA);
        acc = strokeOver(acc, pc.y - yc,
            uEdgeW + 1.8 * uBeat, edgeCol, 1.0);
    } else if (uEffect == 3) {
        acc = strokeOver(acc, pc.y - yc,
            uGlowW * 2.0, edgeCol, min(0.55, uGlowOp * 2.5));
        acc = strokeOver(acc, pc.y - yc, uEdgeW, edgeCol, 1.0);
    } else if (uEffect == 2) {
        acc = strokeOver(acc, pc.y - yc, uEdgeW, edgeCol, 1.0);
    }
    return acc;
}

// ── Barras laterales simétricas del modo compacto ───────────────────
vec4 drawSide(vec2 pc) {
    float n = max(1.0, uCount);
    float barsPerSide = max(1.0, ceil(n * 0.5));
    float total = barsPerSide * 2.0;
    float pitch = uW / total;
    int i = int(floor(pc.x / pitch));
    if (i < 0 || float(i) >= total)
        return vec4(0.0);
    float barW = max(6.0, pitch * 0.80);
    float lx = pc.x - (float(i) + 0.5) * pitch;
    if (abs(lx) > barW * 0.5)
        return vec4(0.0);
    bool leftSide = float(i) < barsPerSide;
    float band = (leftSide ? float(i) : float(i) - barsPerSide) * 2.0;
    float level = (sampleData(band) + sampleData(band + 1.0)) * 0.5;
    float sh = clamp(pow(clamp(level, 0.0, 1.0), 0.70) * 1.12, 0.0, 1.0);
    float barH = max(4.0, sh * uH * 0.86);
    float d = roundedBox(vec2(lx, pc.y - uH * 0.5),
        vec2(barW * 0.5, barH * 0.5), barW * 0.5);
    float cov = cover(d);
    float pos = (float(i) + 0.5) / total;
    float distanceFromCenter = abs(pos - 0.5) * 2.0;
    float tt = clamp((distanceFromCenter - 0.10) / 0.62, 0.0, 1.0);
    float op = pow(tt, 1.35);
    vec3 col = mix(uPrimary.rgb, uTertiary.rgb,
        total > 1.0 ? float(i) / (total - 1.0) : 0.0);
    float a = cov * op;
    return vec4(col * a, a);
}

void main() {
    vec2 pc = vec2(v_uv.x * uW, v_uv.y * uH);
    vec4 acc = vec4(0.0);
    if (uMode == 3)
        acc = drawMarea(pc);
    else if (uMode == 4)
        acc = drawSide(pc);
    else if (uMode == 1)
        acc = drawWaves(pc);
    else if (uMode == 2)
        acc = drawSolid(pc);
    else
        acc = drawBars(pc);
    fragColor = acc * qt_Opacity;
}
