#version 440
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uExtent;
    float uR;
    float uAlpha;
    vec4 uBody;
    vec4 uCore;
};

void main() {
    // Coordenadas en píxeles respecto al centro de la brasa.
    vec2 p = (v_uv - 0.5) * 2.0 * uExtent;
    float a = clamp(uAlpha, 0.0, 1.0);
    float dist = length(p);
    vec3 body = uBody.rgb;
    vec3 core = uCore.rgb;
    vec4 acc = vec4(0.0);

    // Halo ancho muy tenue.
    float aHalo = clamp(0.5 - (dist - uR * 3.4), 0.0, 1.0) * a * 0.16;
    acc = vec4(body * aHalo, aHalo);

    // Cuerpo.
    float aBody = clamp(0.5 - (dist - uR), 0.0, 1.0) * a * 0.85;
    acc = vec4(body * aBody, aBody) + acc * (1.0 - aBody);

    // Corazón caliente.
    float aCore = clamp(0.5 - (dist - uR * 0.5), 0.0, 1.0) * a * 0.9;
    acc = vec4(core * aCore, aCore) + acc * (1.0 - aCore);

    fragColor = acc * qt_Opacity;
}
