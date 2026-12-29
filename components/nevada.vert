#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 v_uv;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    vec4 uFill;     // velo de invierno
    vec4 uShade;    // sombra del velo
    vec4 uLight;    // luz del velo
    vec4 uInk;      // remate helado del borde
    vec4 uPrimary;  // acento de la paleta (tinte del velo)
    vec4 uSnow;     // color de la nieve
    float uOutline; // grosor del filo helado en px
    float uSnowAmt; // fuerza de la nevada (0 a 1)
    float uTime;    // segundos, para la caída de copos
    float uTint;    // cuánto acento tiñe el velo (0 a 1)
};

void main() {
    v_uv = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
