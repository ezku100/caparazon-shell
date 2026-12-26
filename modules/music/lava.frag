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
    float uBass;
    float uTreble;
    float uScale;
    vec4 uPrimary;
    vec4 uTertiary;
    vec4 uSecondary;
};

void main() {
    float aspect = uW / max(1.0, uH);
    float field = 0.0;

    // Seis burbujas repartidas a lo ancho; cada una se mueve y crece con
    // la energía de los graves.
    for (int i = 0; i < 6; ++i) {
        float fi = float(i);
        float lane = (fi + 0.5) / 6.0;
        float cx = lane + 0.032 * sin(uPhase * (0.52 + 0.15 * fi) + fi * 1.9);
        float cy = 0.50 + 0.20 * sin(uPhase * (0.46 + 0.13 * fi) + fi * 2.3);
        float r = (0.15 + 0.045 * sin(uPhase * (0.9 + 0.1 * fi) + fi)
            + 0.12 * uEnergy + 0.09 * uBass) * clamp(uScale, 0.4, 1.8);
        vec2 d = vec2((v_uv.x - cx) * aspect, v_uv.y - cy);
        float di = max(dot(d, d), 0.0012);
        field += r * r / di;
    }

    float mask = smoothstep(0.60, 1.04, field);
    float glow = smoothstep(0.22, 0.60, field) * (0.24 + 0.22 * uBass);
    if (mask + glow <= 0.003) {
        fragColor = vec4(0.0);
        return;
    }

    float hue = 0.5 + 0.5 * sin(v_uv.x * 9.0 + uPhase * 0.7);
    vec3 base = mix(uPrimary.rgb, uSecondary.rgb, hue * 0.55);
    vec3 hot = mix(uTertiary.rgb, vec3(1.0, 0.95, 0.80), 0.65);
    float heat = clamp((field - 0.68) * 0.52, 0.0, 1.0);
    vec3 col = mix(base, hot, heat);
    // Brillo interior: el núcleo más caliente.
    vec3 core = mix(hot, vec3(1.0), clamp((field - 1.25) * 0.45, 0.0, 0.7));
    col = mix(col, core, smoothstep(1.1, 2.0, field));

    vec4 body = vec4(col * mask, mask);
    vec4 halo = vec4(hot * glow * 0.30, glow * 0.30);
    vec4 acc = body + halo * (1.0 - body.a);
    fragColor = acc * qt_Opacity;
}
