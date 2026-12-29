#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 v_uv;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    vec4 uFill;
    vec4 uShade;
    vec4 uLight;
    vec4 uInk;
    vec4 uPrimary;
    vec4 uTertiary;
    float uOutline;
    float uScan;
    float uGrille;
    float uGlow;
    float uTint;
};

void main() {
    v_uv = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
