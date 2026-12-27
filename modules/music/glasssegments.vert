#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 v_uv;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    int uColumns;
    float uThickness;
    float uRounding;
    float uW;
    float uH;
    int uRows;
    int uPeaks;
    int uMirror;
    vec4 uPrimary;
    vec4 uSecondary;
    vec4 uTertiary;
    vec4 uSurface;
};
void main() {
    v_uv = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
