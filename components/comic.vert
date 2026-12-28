#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 v_uv;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    vec4 uFill;       // relleno del panel
    vec4 uShade;      // color de los puntos de la trama
    vec4 uInk;        // tinta del contorno
    vec4 uPrimary;    // acento de la paleta (tinte del relleno)
    float uOutline;   // grosor de la tinta en px
    float uDotSize;   // celda de la trama en px
    float uDotAmount; // fuerza de la trama (0 a 1)
    float uShine;     // rayas de brillo (0 a 1)
    float uWobble;    // temblor de la tinta (0 a 1)
    float uTint;      // cuánto acento tiñe el relleno (0 a 1)
};

void main() {
    v_uv = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
