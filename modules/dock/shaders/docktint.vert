#version 440

// Vértice del tinte de iconos del dock de Caparazón Shell (GPL-3.0).
//
// Adaptado de palette.vert de AmBXST (https://github.com/Axenide/Ambxst,
// AGPL-3.0, compatible con la GPL-3.0 de Caparazón Shell):
// modules/widgets/dashboard/wallpapers/palette.vert. Transporta la coordenada
// de textura del icono hasta el fragment shader que proyecta la paleta.
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 qt_TexCoord0;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float paletteSize;
    float intensity;
    float sharpness;
} ubuf;

void main() {
    qt_TexCoord0 = qt_MultiTexCoord0;
    gl_Position = ubuf.qt_Matrix * qt_Vertex;
}
