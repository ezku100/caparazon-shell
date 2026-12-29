#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 v_uv;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    vec4 uFill;     // relleno de la tela
    vec4 uShade;    // sombra del acolchado y del tejido
    vec4 uLight;    // luz del acolchado
    vec4 uInk;      // remate del borde
    vec4 uPrimary;  // acento de la paleta (tinte de la tela)
    vec4 uThread;   // hilo crema de la costura
    float uOutline; // grosor del remate en px
    float uWeave;   // fuerza del tejido (0 a 1)
    float uQuilt;   // fuerza del acolchado (0 a 1)
    float uTint;    // cuánto acento tiñe el relleno (0 a 1)
    float uStitch;  // fuerza de la costura (0 a 1)
};


void main() {
    v_uv = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
