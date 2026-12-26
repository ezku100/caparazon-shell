#version 440
layout(location = 0) in vec4 qt_Vertex;
layout(location = 1) in vec2 qt_MultiTexCoord0;
layout(location = 0) out vec2 v_uv;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    int uMode;
    int uEffect;
    int uHasActivity;
    float uW;
    float uH;
    float uInset;
    float uSpacing;
    float uRadius;
    float uWidthRatio;
    float uRounding;
    float uSolidWidth;
    float uSolidRounding;
    float uWaveAmp;
    float uBarHeightRatio;
    float uCount;
    float uDataCount;
    float uMinH;
    float uMaxH;
    float uEdgeW;
    float uGlowW;
    float uGlowOp;
    float uPhase;
    float uPulse;
    float uBass;
    float uTreble;
    float uBeat;
    vec4 uPrimary;
    vec4 uTertiary;
    vec4 uMareaColor;
    vec4 uMareaEdge;
    vec4 uMareaTertiary;
};
void main() {
    v_uv = qt_MultiTexCoord0;
    gl_Position = qt_Matrix * qt_Vertex;
}
