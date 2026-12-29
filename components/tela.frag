#version 440
// Superficie Tela adaptada a máscara, a partir del shader de Ezku
// (masestilos.zip). El original era un panel suelto con su propio
// margen y esquinas: tal cual rompía Caparazón, Cápsula y Retro.
// Aquí la silueta llega como máscara alfa (igual que Cómic, Pixel y
// Acuarela) y la tela vive dentro: relleno teñido con el acento,
// tejido fino de urdimbre y trama, acolchado suave con luz y costura
// punteada de hilo crema siguiendo el contorno interior. Estático,
// sin animar.
//
// Hornear con:  qsb --qt6 -o tela.frag.qsb tela.frag

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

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

layout(binding = 1) uniform sampler2D source;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

// Máscara con relleno de cero fuera de la textura, igual que Cómic.
float maskAt(vec2 uv) {
    vec2 P = uv * vec2(uW, uH);
    if (P.x < -0.5 || P.x > uW + 0.5 || P.y < -0.5 || P.y > uH + 0.5)
        return 0.0;
    float a = texture(source, clamp(uv, vec2(0.0), vec2(1.0))).a;
    vec2 pad = clamp(0.5 + min(P, vec2(uW, uH) - P), vec2(0.0), vec2(1.0));
    return a * min(pad.x, pad.y);
}

void main() {
    float mask = maskAt(v_uv);
    if (mask < 0.004) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 px = vec2(1.0 / max(1.0, uW), 1.0 / max(1.0, uH));
    vec2 frag = v_uv * vec2(uW, uH);

    // Distancia al contorno lanzando rayos sobre la máscara, hasta un
    // poco más allá de la costura (mismo método que Cómic y Acuarela).
    float reach = uOutline + 13.0;
    float dEdge = reach;
    const int NRAYS = 16;
    const int RSTEPS = 14;
    const float TAU = 6.28318530718;
    for (int k = 0; k < NRAYS; ++k) {
        float ang = (float(k) + 0.5) * (TAU / float(NRAYS));
        vec2 dir = vec2(cos(ang), sin(ang));
        float rPrev = 0.0;
        float aPrev = mask;
        for (int st = 1; st <= RSTEPS; ++st) {
            float r = reach * float(st) / float(RSTEPS);
            float a = maskAt(v_uv + dir * r * px);
            if (a < 0.5 && aPrev >= 0.5) {
                float t = clamp((aPrev - 0.5) / (aPrev - a), 0.0, 1.0);
                dEdge = min(dEdge, rPrev + t * (r - rPrev));
                break;
            }
            rPrev = r;
            aPrev = a;
        }
    }

    vec3 base = mix(uFill.rgb, uPrimary.rgb, clamp(uTint, 0.0, 1.0));
    vec3 col = base;

    // Acolchado: celdas suaves que se inflan hacia el centro, con la
    // luz entrando de arriba a la izquierda. Escala en px de pantalla
    // para que barra y menú compartan el mismo tamaño de celda.
    vec2 cell = frag / 46.0;
    vec2 cf = fract(cell);
    float puff = sin(cf.x * 3.14159265) * sin(cf.y * 3.14159265);
    float quiltLight = pow(clamp(puff, 0.0, 1.0), 1.4);
    vec3 quiltCol = mix(uShade.rgb, uLight.rgb,
                        clamp(0.22 + 0.78 * quiltLight, 0.0, 1.0));
    col = mix(col, mix(base, quiltCol, 0.55),
              clamp(uQuilt, 0.0, 1.0) * 0.8);
    // La costura del acolchado hunde la tela en las juntas.
    float seam = smoothstep(0.0, 0.10, min(min(cf.x, 1.0 - cf.x),
                                            min(cf.y, 1.0 - cf.y)));
    col = mix(uShade.rgb, col,
              mix(1.0, 0.35 + 0.65 * seam, clamp(uQuilt, 0.0, 1.0)));

    // Tejido: urdimbre y trama se cruzan cada 3 px; en cada cruce
    // manda un hilo y el otro queda en sombra, con fibra irregular.
    vec2 threadCell = floor(frag / 3.0);
    float over = mod(threadCell.x + threadCell.y, 2.0);
    vec2 tf = fract(frag / 3.0);
    float warpShade = sin(tf.x * 3.14159265);
    float weftShade = sin(tf.y * 3.14159265);
    float weaveShade = mix(warpShade, weftShade, over);
    float fiber = hash(threadCell) - 0.5;
    col *= 1.0 + (weaveShade - 0.62) * 0.16 * clamp(uWeave, 0.0, 1.0)
               + fiber * 0.05 * clamp(uWeave, 0.0, 1.0);

    // Costura punteada de hilo crema siguiendo el contorno interior.
    // El guion avanza con x+y: sobre los bordes rectos corre a lo
    // largo del borde, y en las curvas sigue el contorno.
    // En elementos chicos (botones, cápsula de bandeja) la costura
    // estorba: se apaga según el lado menor de la pieza.
    float stitchK = clamp(uStitch, 0.0, 1.0)
        * smoothstep(30.0, 46.0, min(uW, uH));
    float stitchBand = (1.0 - smoothstep(0.9, 1.7, abs(dEdge - 7.0)))
        * stitchK;
    float dash = step(fract((frag.x + frag.y) / 11.0), 0.55);
    float stitchShadow = (1.0 - smoothstep(0.9, 1.9, abs(dEdge - 8.6)))
        * stitchK;
    col = mix(col, uShade.rgb, stitchShadow * dash * 0.55);
    col = mix(col, uThread.rgb, stitchBand * dash);

    // Remate del borde, como el contorno de los otros estilos.
    float mIn = clamp(0.5 + (dEdge - max(0.5, uOutline)), 0.0, 1.0);
    col = mix(uInk.rgb, col, mIn);

    fragColor = vec4(col, 1.0) * mask * qt_Opacity;
}
