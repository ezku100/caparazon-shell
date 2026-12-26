#version 440
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uPhase;
    float uSpan;
    float uPixelH;
    float uHaloW;
    float uEdgeW;
    vec4 uPrimary;
    vec4 uTertiary;
};

// tanh a mano: GLSL 100es/120 no lo traen.
float tanh_(float x) {
    return 1.0 - 2.0 / (exp(2.0 * x) + 1.0);
}

void main() {
    float t = v_uv.x;
    // Los mismos armónicos del oleaje: amplitud de los graves (uSpan) y
    // velocidad de los agudos integrada en la fase (CPU, 60 Hz).
    float wave = 0.36 * sin(6.0 * 3.14159265 * t + uPhase)
               + 0.26 * sin(10.0 * 3.14159265 * t - 1.31 * uPhase + 0.9)
               + 0.14 * sin(16.0 * 3.14159265 * t + 0.73 * uPhase + 1.7)
               + 0.07 * sin(26.0 * 3.14159265 * t - 1.9 * uPhase + 3.4);
    // La cresta (0..1): el punto más bajo toca el borde inferior.
    float crest = 1.0 - uSpan * (0.5 + 0.5 * tanh_(wave * 1.15));
    float d = v_uv.y - crest;

    // Relleno horizontal primario -> terciario con el codo en 0.55.
    vec3 mid = mix(uPrimary.rgb, uTertiary.rgb, 0.5);
    vec3 fill = t < 0.55 ? mix(uPrimary.rgb, mid, t / 0.55)
                         : mix(mid, uTertiary.rgb, (t - 0.55) / 0.45);
    // Filete blanco lavado (mezcla 0.45 con blanco en los extremos).
    vec3 edge = mix(mix(uPrimary.rgb, vec3(1.0), 0.45),
                    mix(uTertiary.rgb, vec3(1.0), 0.45), t);

    // Dentro de la ola (por debajo de la cresta): opaco.
    float fillMask = smoothstep(0.0, 1.0 / uPixelH, d);
    // Halo ancho y tenue centrado en la cresta.
    float haloMask = 1.0 - smoothstep(0.0, uHaloW, abs(d));
    // Filete nítido.
    float edgeMask = 1.0 - smoothstep(0.0, uEdgeW, abs(d));

    // Composición "over" en premultiplicado: relleno, encima el halo,
    // encima el filete.
    vec4 acc = vec4(fill * fillMask, fillMask);
    float srcHalo = 0.28 * haloMask;
    acc = vec4(uPrimary.rgb * srcHalo, srcHalo) + acc * (1.0 - srcHalo);
    acc = vec4(edge * edgeMask, edgeMask) + acc * (1.0 - edgeMask);

    fragColor = acc * qt_Opacity;
}
