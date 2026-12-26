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

void main() {
    float aspect = uW / max(1.0, uH);
    float x = v_uv.x;
    float y = v_uv.y;
    float horizon = 0.56;
    vec3 col;

    if (y < horizon) {
        // Cielo degradado de synthwave.
        vec3 skyTop = vec3(0.03, 0.02, 0.09);
        skyTop = mix(skyTop, uSecondary.rgb * 0.26, 0.55);
        vec3 skyMid = mix(uSecondary.rgb * 0.55, uTertiary.rgb * 0.70, 0.35);
        vec3 skyLow = mix(uPrimary.rgb, uTertiary.rgb, 0.45);
        float t = y / horizon;
        col = mix(skyTop, skyMid, smoothstep(0.0, 0.55, t));
        col = mix(col, skyLow, smoothstep(0.42, 1.0, t));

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
        vec3 sunCol = mix(uPrimary.rgb, uTertiary.rgb,
            clamp(0.55 - sp.y / max(sunR, 0.01) * 0.5, 0.0, 1.0));
        sunCol = mix(sunCol, vec3(1.0, 0.92, 0.66),
            (1.0 - smoothstep(0.0, sunR, r)) * 0.35);
        col = mix(col, sunCol, sun * bands);
        col += sunCol * 0.16 * exp(-max(r - sunR, 0.0) * 8.0)
            * (0.55 + 0.8 * uEnergy);

        // Montañas oscuras junto al horizonte.
        float ridge = horizon - 0.11 * (0.45
            + 0.35 * sin(x * 9.0 + 1.2)
            + 0.20 * sin(x * 23.0 + 0.4));
        if (y > ridge) {
            vec3 mt = mix(vec3(0.04, 0.02, 0.10), uSecondary.rgb * 0.18, 0.35);
            col = mix(col, mt, 0.92);
        }
        // Filo luminoso del horizonte.
        float hline = clamp(1.0 - abs(y - horizon) * uH / 1.6, 0.0, 1.0);
        col = mix(col, mix(uTertiary.rgb, vec3(1.0), 0.35), hline * 0.85);
    } else {
        // Suelo con rejilla en perspectiva que avanza hacia el espectador.
        float dy = y - horizon;
        vec3 ground = mix(vec3(0.05, 0.02, 0.12),
            vec3(0.015, 0.008, 0.04), clamp(dy / (1.0 - horizon), 0.0, 1.0));
        col = ground;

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
        float grid = max(maskX, maskZ) * fade * (0.65 + 0.35 * smoothstep(1.0, 0.25, dy));
        vec3 gridCol = mix(uTertiary.rgb, uPrimary.rgb, clamp(x, 0.0, 1.0));
        gridCol = mix(gridCol, vec3(1.0), 0.15 * maskZ);
        float pulse = 0.72 + 0.45 * uBass;
        col = mix(col, gridCol, clamp(grid * 0.92 * pulse, 0.0, 1.0));
        // Resplandor de la rejilla cerca del horizonte.
        col += gridCol * 0.18 * exp(-dy * 14.0) * pulse;
    }

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
