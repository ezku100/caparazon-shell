#version 440
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uExtent;
    float uR;
    float uLen;
    float uAlpha;
    vec4 uColor;
};

void main() {
    // Coordenadas en píxeles respecto al centro de la estrella.
    vec2 p = (v_uv - 0.5) * 2.0 * uExtent;
    vec3 col = uColor.rgb;
    float a = clamp(uAlpha, 0.0, 1.0);
    vec4 acc = vec4(0.0);

    // Halo: círculo ancho y tenue.
    float dHalo = length(p) - uR * 3.1;
    float aHalo = clamp(0.5 - dHalo, 0.0, 1.0) * a * 0.32;
    acc = vec4(col * aHalo, aHalo);

    // Destello en cruz de 4 puntas (dos barras con extremos rectos).
    float w = max(0.7, uR * 0.4);
    float ax = abs(p.x);
    float ay = abs(p.y);
    float dh = max(ax - uLen, ay - w * 0.5);
    float dv = max(ay - uLen, ax - w * 0.5);
    float crossCov = clamp(0.5 - min(dh, dv), 0.0, 1.0);
    float aCross = min(1.0, crossCov * a * 0.85);
    acc = vec4(col * aCross, aCross) + acc * (1.0 - aCross);

    // Núcleo blanco.
    float dCore = length(p) - uR * 0.75;
    float aCore = clamp(0.5 - dCore, 0.0, 1.0) * a;
    acc = vec4(vec3(1.0) * aCore, aCore) + acc * (1.0 - aCore);

    fragColor = acc * qt_Opacity;
}
