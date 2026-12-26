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
    float uDensity;
    vec4 uPrimary;
    vec4 uTertiary;
    vec4 uSecondary;
};
layout(binding = 1) uniform sampler2D uData;

float hash(float n) {
    return fract(sin(n) * 43758.5453);
}

void main() {
    // Rejilla de celdas: columnas configurables y filas de ~13 px.
    float columns = floor(mix(14.0, 56.0, clamp(uDensity, 0.0, 1.0)));
    float rows = max(4.0, floor(uH / 13.0));
    float colf = floor(v_uv.x * columns);
    float rowf = floor(v_uv.y * rows);
    float lx = fract(v_uv.x * columns) - 0.5;
    float ly = fract(v_uv.y * rows) - 0.5;

    float h = hash(colf * 1.31 + 7.0);
    float sp = 0.55 + 0.9 * hash(colf * 3.17 + 1.7);
    // Cabeza de la columna que cae; la cola queda por encima.
    float head = fract(uPhase * sp * 0.22 + h) * (rows + rows * 0.60);
    float tail = rows * (0.45 + 0.30 * h);
    float d = head - rowf;
    float trail = (d >= 0.0 && d < tail)
        ? pow(1.0 - d / tail, 2.1) : 0.0;
    float headGlow = (d >= -0.15 && d < 2.2)
        ? exp(-max(d, 0.0) * 1.4) : 0.0;

    // Nivel de la banda correspondiente a la columna.
    float band = floor((colf + 0.5) / columns * 64.0);
    float level = clamp(texture(uData,
        vec2((band + 0.5) / 128.0, 0.5)).r * 1.15, 0.0, 1.0);
    float act = 0.30 + 0.70 * max(level, uEnergy * 0.65);

    // Glifo digital: trazo vertical y dos muescas laterales que cambian
    // con la fila y el tiempo.
    float bits = hash(colf * 13.7 + rowf * 5.3 + floor(uPhase * 2.0 + h * 4.0));
    float glyph = 0.0;
    glyph = max(glyph, step(abs(lx), 0.095) * step(abs(ly), 0.31));
    float side = (bits - 0.5) * 0.30;
    glyph = max(glyph, step(abs(lx - side), 0.10) * step(abs(ly + 0.12), 0.11));
    glyph = max(glyph, step(abs(lx + side), 0.10) * step(abs(ly - 0.12), 0.10));

    float a = clamp((trail * 0.86 + headGlow) * glyph * act
        * (0.28 + 0.85 * level + 0.25 * uEnergy), 0.0, 1.0);
    if (a <= 0.004) {
        fragColor = vec4(0.0);
        return;
    }

    vec3 base = mix(uPrimary.rgb, uSecondary.rgb, h);
    vec3 hot = mix(uTertiary.rgb, vec3(1.0), 0.70);
    vec3 col = mix(base, hot, clamp(headGlow * 0.85 + trail * 0.25, 0.0, 1.0));
    vec4 acc = vec4(col * a, a);
    fragColor = acc * qt_Opacity;
}
