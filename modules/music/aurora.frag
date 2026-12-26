#version 440
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uPhase;
    float uEnergy;
    float uPixelH;
    float uTreble;
    float uThickness;
    int uRibbons;
    vec4 uPrimary;
    vec4 uTertiary;
    vec4 uSecondary;
};

const float PI = 3.14159265358979;

// Una cinta: onda de tres senos alrededor de baseY, con relleno de
// gradiente vertical que se apaga en los dos bordes. `extraAmp` la agranda
// con los agudos (una cinta se mueve con ellos además de acelerar la fase).
vec4 ribbon(vec3 color, float baseY, float ampF, float thick,
        float offset, float extraAmp) {
    float e = clamp(uEnergy, 0.0, 1.0);
    float glow = 0.22 + 0.78 * min(1.0, e * 1.5);
    float mid = clamp(0.42 + 0.34 * e, 0.28, 0.78);

    float th = clamp(uThickness, 0.45, 1.6);
    float rawAmp = (0.22 + 0.44 * e) * ampF * th * (1.0 + extraAmp);
    float rawHalf = thick * (0.45 + 0.75 * e) * th
        * (1.0 + extraAmp * 0.55);
    float centerY = baseY + extraAmp * 0.10 * sin(uPhase * 1.7 + offset);
    float pad = 0.05;
    float reach = rawAmp + rawHalf;
    float fit = reach > 0.0
        ? min(1.0, min((centerY - pad) / reach,
                       (1.0 - pad - centerY) / reach))
        : 1.0;
    float sc = max(0.12, fit);
    float amp = rawAmp * sc;
    float half_ = rawHalf * sc;
    float top = centerY - amp - half_;
    float bottom = centerY + amp + half_;

    float t = v_uv.x;
    float p = uPhase + offset;
    float wave = sin(t * PI * 2.6 + p) * 0.62
               + sin(t * PI * 5.4 - p * 0.72 + 1.3) * 0.27
               + sin(t * PI * 9.1 + p * 1.4 + 2.1) * 0.11;
    float yc = centerY + wave * amp;
    float d = v_uv.y - yc;
    float halfDist = half_ - abs(d);
    if (halfDist <= 0.0)
        return vec4(0.0);

    float v = clamp((v_uv.y - top) / (bottom - top), 0.0, 1.0);
    float alpha;
    if (v < 0.32)
        alpha = mix(0.0, mid * 0.55 * glow, v / 0.32);
    else if (v < 0.5)
        alpha = mix(mid * 0.55 * glow, mid * glow, (v - 0.32) / 0.18);
    else if (v < 0.68)
        alpha = mix(mid * glow, mid * 0.55 * glow, (v - 0.5) / 0.18);
    else
        alpha = mix(mid * 0.55 * glow, 0.0, (v - 0.68) / 0.32);

    // Antialias en los bordes superior e inferior de la cinta.
    float px = 1.5 / max(1.0, uPixelH);
    alpha *= clamp(halfDist / px, 0.0, 1.0);
    return vec4(color * alpha, alpha);
}

void main() {
    vec3 primary = uPrimary.rgb;
    vec3 tertiary = uTertiary.rgb;
    vec3 secondary = uSecondary.rgb;
    float treble = clamp(uTreble, 0.0, 1.0);
    int count = clamp(uRibbons, 1, 6);

    vec4 acc = vec4(0.0);
    for (int i = 0; i < 6; ++i) {
        if (i >= count)
            break;
        float f = count > 1 ? float(i) / float(count - 1) : 0.0;
        vec3 col = (i % 3 == 0) ? primary
                 : (i % 3 == 1) ? tertiary : secondary;
        float baseY = mix(0.30, 0.78, f);
        int kind = i % 3;
        float ampF = kind == 0 ? 1.00 : kind == 1 ? 0.78 : 1.18;
        float thick = kind == 0 ? 0.30 : kind == 1 ? 0.24 : 0.36;
        float offset = float(i) * 2.1;
        // La cinta terciaria (o la primera si sólo hay una) es la que se
        // mueve con los agudos, además de acelerar la fase global.
        float extra = (kind == 1 || count == 1) ? treble * 0.85
            : treble * 0.16;
        acc += ribbon(col, baseY, ampF, thick, offset, extra);
    }

    fragColor = acc * qt_Opacity;
}
