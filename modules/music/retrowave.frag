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
    vec4 uPrimary;
    vec4 uTertiary;
    vec4 uSecondary;
};

// Composición sobre transparente en alfa premultiplicado: el shader sólo
// dibuja sol, montañas y rejilla; el wallpaper se ve por los huecos.
vec4 over(vec4 dst, vec3 col, float a) {
    a = clamp(a, 0.0, 1.0);
    return vec4(col * a, a) + dst * (1.0 - a);
}

void main() {
    float aspect = uW / max(1.0, uH);
    float x = v_uv.x;
    float y = v_uv.y;
    float horizon = 0.56;
    vec4 acc = vec4(0.0);

    // Halo tenue del horizonte: da ambiente sin tapar el fondo.
    float haze = exp(-abs(y - horizon) * 16.0) * (0.16 + 0.08 * uEnergy);
    acc = over(acc, mix(uSecondary.rgb, uTertiary.rgb, 0.55), haze);

    if (y < horizon) {
        // Sol al horizonte con bandas horizontales que se deslizan.
        vec2 sp = vec2((x - 0.5) * aspect, y - (horizon - 0.12));
        float r = length(sp);
        float sunR = 0.24 + 0.02 * uBass;
        float sun = 1.0 - smoothstep(sunR - 0.004, sunR + 0.004, r);
        float bands = 1.0;
        if (sp.y < 0.03) {
            float cut = fract((sp.y - 0.03) * 30.0 - uPhase * 0.22);
            bands = 1.0 - smoothstep(0.16, 0.24, cut) * (1.0 - smoothstep(0.84, 0.94, cut));
        }
        sun *= bands;

        vec3 sunCol = mix(uPrimary.rgb, uTertiary.rgb,
            clamp(0.55 - sp.y / max(sunR, 0.01) * 0.5, 0.0, 1.0));
        sunCol = mix(sunCol, vec3(1.0, 0.92, 0.66),
            (1.0 - smoothstep(0.0, sunR, r)) * 0.35);

        float glowA = 0.36 * exp(-max(r - sunR, 0.0) * 7.5)
            * (0.55 + 0.8 * uEnergy);
        acc = over(acc, sunCol, glowA);
        acc = over(acc, sunCol, sun * 0.96);

        // Montañas translúcidas junto al horizonte.
        float ridge = horizon - 0.11 * (0.45
            + 0.35 * sin(x * 9.0 + 1.2)
            + 0.20 * sin(x * 23.0 + 0.4));
        float mtMask = smoothstep(ridge - 0.003, ridge + 0.003, y)
            * (1.0 - smoothstep(horizon - 0.003, horizon + 0.003, y));
        vec3 mt = mix(vec3(0.035, 0.018, 0.09), uSecondary.rgb * 0.22, 0.35);
        acc = over(acc, mt, mtMask * 0.62);

        // Filo luminoso de la cresta.
        float ridgeLine = clamp(1.0 - abs(y - ridge) * uH / 2.0, 0.0, 1.0);
        acc = over(acc, mix(uTertiary.rgb, uPrimary.rgb, 0.30),
            ridgeLine * 0.55);
    }

    // Filo luminoso del horizonte, siempre por encima de montañas/rejilla.
    float hline = clamp(1.0 - abs(y - horizon) * uH / 1.6, 0.0, 1.0);
    acc = over(acc, mix(uTertiary.rgb, vec3(1.0), 0.35), hline * 0.9);

    if (y > horizon) {
        // Rejilla en perspectiva sobre el suelo transparente.
        float dy = y - horizon;
        float px = (x - 0.5) * aspect;
        float sx = px / max(dy, 0.008);
        float lxPos = abs(fract(sx * 1.15 + 0.25) - 0.5);
        float dxPx = lxPos / 1.15 * dy * max(1.0, dy) * uH;
        float maskX = clamp(1.0 - dxPx / 1.7, 0.0, 1.0);

        float z = 1.0 / max(dy, 0.035);
        float lzPos = abs(fract(z * 0.42 - uPhase * 0.85 + 0.5) - 0.5);
        float cellPx = max(1.0, (dy * dy / 0.42) * uH);
        float wZ = clamp(1.3 / cellPx, 0.015, 0.5);
        float maskZ = 1.0 - smoothstep(0.0, wZ, lzPos);

        float fade = smoothstep(0.0, 0.06, dy);
        float grid = max(maskX, maskZ) * fade
            * (0.65 + 0.35 * smoothstep(1.0, 0.25, dy));
        vec3 gridCol = mix(uTertiary.rgb, uPrimary.rgb, clamp(x, 0.0, 1.0));
        gridCol = mix(gridCol, vec3(1.0), 0.15 * maskZ);
        float pulse = 0.72 + 0.45 * uBass;
        acc = over(acc, gridCol, clamp(grid * 0.92 * pulse, 0.0, 1.0));

        // Resplandor de la rejilla cerca del horizonte.
        float gridGlow = exp(-dy * 16.0) * (0.20 + 0.10 * uEnergy);
        acc = over(acc, mix(uPrimary.rgb, uTertiary.rgb, 0.40), gridGlow);
    }

    fragColor = acc * qt_Opacity;
}
