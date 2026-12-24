#version 440

// Tinte de iconos del dock por proyección a la paleta activa.
//
// Adaptado de palette.frag y Tinted.qml de AmBXST (https://github.com/Axenide/Ambxst,
// AGPL-3.0, compatible con la GPL-3.0 de Caparazón Shell):
// modules/widgets/dashboard/wallpapers/palette.frag y
// modules/components/Tinted.qml. Cada píxel del icono se proyecta a una paleta
// optimizada de ~25 colores con pesos gaussianos (distancia euclídea al
// cuadrado), se normaliza la mezcla y se conserva el alfa del icono. Después
// se mezcla con el color original según `intensity` para que el slider de
// intensidad del dock module el tinte sin convertirlo en una silueta plana.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D paletteTexture;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float paletteSize;
    float intensity;
    float sharpness;
} ubuf;

void main() {
    vec4 tex = texture(source, qt_TexCoord0);
    // Las texturas de Qt Quick llegan premultiplicadas: se trabaja con el
    // color recto para no oscurecer los bordes semitransparentes y se vuelve
    // a premultiplicar al salir. El alfa del icono se conserva intacto.
    vec3 straight = tex.a > 0.0001 ? tex.rgb / tex.a : vec3(0.0);
    vec3 accumulatedColor = vec3(0.0);
    float totalWeight = 0.0;

    int size = int(ubuf.paletteSize);
    float distributionSharpness = max(ubuf.sharpness, 0.001);

    for (int i = 0; i < 64; i++) {
        if (i >= size)
            break;

        float u = (float(i) + 0.5) / max(ubuf.paletteSize, 1.0);
        vec3 paletteColor = texture(paletteTexture, vec2(u, 0.5)).rgb;
        vec3 diff = straight - paletteColor;
        // Distancia euclídea al cuadrado y peso gaussiano e^(-k * d^2).
        float distSq = dot(diff, diff);
        float weight = exp(-distributionSharpness * distSq);

        accumulatedColor += paletteColor * weight;
        totalWeight += weight;
    }

    vec3 projected = accumulatedColor / max(totalWeight, 0.00001);
    float amount = clamp(ubuf.intensity, 0.0, 1.0);
    vec3 finalColor = mix(straight, projected, amount);

    float alpha = tex.a;
    float outAlpha = alpha * ubuf.qt_Opacity;
    fragColor = vec4(finalColor * outAlpha, outAlpha);
}
