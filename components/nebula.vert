#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 v_uv;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    vec4 uFill;     // fondo profundo del espacio
    vec4 uShade;    // polvo oscuro entre nubes
    vec4 uLight;    // luz de las nubes altas
    vec4 uInk;      // remate del borde
    vec4 uPrimary;  // acento de la paleta (gas principal)
    vec4 uGlow;     // segundo color del gas (terciario)
    float uOutline; // grosor del remate en px
    float uGas;     // fuerza del gas (0 a 1)
    float uStars;   // fuerza de las estrellas (0 a 1)
    float uTint;    // cuánto acento tiñe el fondo (0 a 1)
};

void main() {
    v_uv = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
