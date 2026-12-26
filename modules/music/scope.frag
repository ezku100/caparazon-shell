#version 440
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    float uPhase;
    float uEnergy;
    float uThickness;
    vec4 uPrimary;
    vec4 uTertiary;
    vec4 uSecondary;
};
layout(binding = 1) uniform sampler2D uData;

float sampleData(float idx) {
    float i = clamp(floor(idx + 0.5), 0.0, 63.0);
    return clamp(texture(uData, vec2((i + 0.5) / 128.0, 0.5)).r, 0.0, 1.0);
}

// Interpolación Catmull-Rom entre las 64 bandas para un trazo continuo.
float smoothData(float t) {
    float pos = clamp(t, 0.0, 1.0) * 63.0;
    float i1 = floor(pos);
    float f = pos - i1;
    float p0 = sampleData(max(i1 - 1.0, 0.0));
    float p1 = sampleData(i1);
    float p2 = sampleData(min(i1 + 1.0, 63.0));
    float p3 = sampleData(min(i1 + 2.0, 63.0));
    float f2 = f * f;
    float f3 = f2 * f;
    float v = 0.5 * ((2.0 * p1)
        + (-p0 + p2) * f
        + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f2
        + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f3);
    return clamp(v, 0.0, 1.0);
}

void main() {
    // Retícula tenue de osciloscopio: 10 divisiones en X y 4 en Y.
    float gx = abs(fract(v_uv.x * 10.0 + 0.5) - 0.5) * (uW / 10.0);
    float gy = abs(fract(v_uv.y * 4.0 + 0.5) - 0.5) * (uH / 4.0);
    float gridA = clamp(1.0 - min(gx, gy), 0.0, 1.0) * 0.13;
    vec3 gridCol = mix(uPrimary.rgb, uSecondary.rgb, 0.35);
    vec4 acc = vec4(gridCol * gridA, gridA);

    // Trazo principal: la onda suavizada, centrada y con la energía de
    // los graves controlando la amplitud. El muestreo recorre todo el
    // ancho sin fract(): así el trazo llega de borde a borde sin cortes
    // interiores; la fase sólo anima un leve brillo de barrido.
    float t = clamp(v_uv.x, 0.0, 1.0);
    float v = smoothData(t);
    float amp = 0.32 + 0.40 * clamp(uEnergy, 0.0, 1.0);
    float yc = 0.5 + (v - 0.5) * amp;
    float dpx = abs(v_uv.y - yc) * uH;
    float halfW = 0.8 + clamp(uThickness, 0.0, 1.0) * 3.4;
    float core = clamp(halfW + 0.5 - dpx, 0.0, 1.0);
    float glow = clamp(1.0 - (dpx - halfW) / (halfW * 4.0 + 2.0), 0.0, 1.0);
    glow = glow * glow * 0.38;

    vec3 traceCol = mix(uPrimary.rgb, uSecondary.rgb,
        smoothstep(0.0, 1.0, t));
    traceCol *= 0.92 + 0.08 * sin(uPhase * 6.28318 + t * 6.28318);
    vec3 coreCol = mix(traceCol, uTertiary.rgb, 0.40);
    coreCol = mix(coreCol, vec3(1.0), 0.35);

    vec4 glowLayer = vec4(traceCol * glow, glow);
    acc = glowLayer + acc * (1.0 - glow);
    vec4 coreLayer = vec4(coreCol * core, core);
    acc = coreLayer + acc * (1.0 - core);

    fragColor = acc * qt_Opacity;
}
