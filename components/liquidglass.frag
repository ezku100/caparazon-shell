#version 440
// Superficie de vidrio líquido sin fondo, adaptada a máscara.
// Velo translúcido (apagable), bisel iluminado alrededor de TODO el
// contorno, filo fino pegado a la silueta, dispersión de color en dos
// bandas, sheen superior y un reflejo que cruza (opcional). No lee nada
// de lo que hay detrás: es toda luz sobre transparencia.
//
// La silueta llega como máscara alfa (Shape/Rectangle de la pieza), así
// que respeta labios cóncavos y radios distintos por esquina.
//
// Ojo: la textura de la capa está recortada justo al rectángulo de la
// pieza, y la silueta toca ese rectángulo en todos los tramos rectos.
// Por eso lo que cae fuera de la textura es SIEMPRE exterior: se
// reconstruye un relleno de cero (rampa de 1 px centrada en el borde de
// la textura) en vez de repetir el alfa del borde con el clamp. Si no,
// el campo sólo veía borde en las esquinas curvas y el bisel salía
// únicamente ahí. La distancia al contorno se mide lanzando rayos sobre
// la máscara (cruce interpolado subpíxel), así cubre bevelPx completo
// también en los lados rectos. La normal sale de un anillo de muestras
// alrededor del píxel y la curvatura de la cobertura de un anillo en el
// punto del contorno.

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    float uTime;      // fase del reflejo que cruza (si shimmer > 0)
    float uBorder;    // legado: borde de énfasis del primario
    float uAlpha;     // legado: opacidad base (glassAlpha de quien llama)
    vec4 uSurface;
    vec4 uPrimary;
    vec4 uSecondary;
    vec4 uTertiary;
    float uBevel;     // ancho del chaflán en px
    float uRim;       // intensidad de los brillos del borde (0..1)
    float uGloss;     // brillo suave de la parte superior (0..1)
    float uShimmer;   // intensidad del reflejo que cruza (0 = estático)
    float uVeil;      // opacidad del velo del cuerpo (0 = cuerpo transparente)
    float uThickness; // grosor direccional del chaflán (0..1)
    float uSlope;     // inclinación del chaflán (normal 3D)
    float uAo;        // oclusión ambiental interior del contorno (0..1)
    float uCaustic;   // luz acumulada interior / cáustica falsa (0..1)
    float uFill;      // luz de relleno desde abajo-derecha (0..1)
    float uCorner;    // brillo de curvatura en esquinas (0..1)
    float uTint;      // tinte de énfasis en el vidrio (0 = neutro, 1 = acento pleno)
    float uGrain;     // amplitud del grano fino del vidrio
    float uAccentFill; // pieza activa: velo de acento claro (texto oscuro)
    float uAnime;      // cristal anime: luces blancas puras y cel shading
    float uNeon;       // neón: borde luminoso con el acento
};

layout(binding = 1) uniform sampler2D source;

// Composición "over" con colores premultiplicados.
vec4 over(vec4 s, vec4 d) {
    return s + d * (1.0 - s.a);
}

// Ruido por píxel para el grano fino del vidrio.
float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

// Máscara reconstruida con relleno de cero fuera de la textura: la capa
// está recortada al rectángulo de la pieza, así que el contorno recto
// coincide con el borde de la textura. La rampa de 1 px (en px lógicos)
// centrada en ese borde hace que el cruce de los rayos sea continuo.
float maskAt(vec2 uv) {
    vec2 P = uv * vec2(uW, uH);
    if (P.x < -0.5 || P.x > uW + 0.5 || P.y < -0.5 || P.y > uH + 0.5)
        return 0.0;
    float a = texture(source, clamp(uv, vec2(0.0), vec2(1.0))).a;
    vec2 pad = clamp(0.5 + min(P, vec2(uW, uH) - P), vec2(0.0), vec2(1.0));
    // Mínimo, no producto: en las esquinas redondeadas los dos ejes caen
    // a la vez y el producto desvanecía la máscara el doble, dejando la
    // esquina como mordida según el redondeo de la textura.
    return a * min(pad.x, pad.y);
}

void main() {
    // La silueta de la forma llega como máscara alfa.
    float mask = maskAt(v_uv);
    if (mask < 0.004) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 px = vec2(1.0 / max(1.0, uW), 1.0 / max(1.0, uH));
    vec2 pixel = vec2(v_uv.x * uW, v_uv.y * uH);
    float bevelPx = clamp(uBevel, 2.0, 0.5 * min(uW, uH));

    const int NRAYS = 16;
    const int RSTEPS = 16;
    const int NRING = 24;
    const float TAU = 6.28318530718;
    float stepR = bevelPx / float(RSTEPS);

    // Sondas rápidas: si 8 puntos a bevelPx/cos(22.5°) caen dentro, el
    // píxel está a bevelPx o más del contorno y no necesita bisel.
    float probeR = bevelPx * 1.0824;
    float minProbe = 1.0;
    for (int k = 0; k < 8; ++k) {
        float ang = float(k) * (TAU / 8.0);
        vec2 dir = vec2(cos(ang), sin(ang));
        minProbe = min(minProbe, maskAt(v_uv + dir * probeR * px));
    }

    float dEdge = bevelPx;
    float prof = 0.0;
    vec2 n = vec2(0.0, 1.0);   // normal hacia fuera (respaldo)
    float cornerness = 0.0;

    if (minProbe < 0.5) {
        // Rayos de 0 a bevelPx: el primero que cruza el 50% de alfa da la
        // distancia al contorno, interpolada subpíxel en el cruce.
        float bestR = bevelPx;
        vec2 bestDir = vec2(0.0, 1.0);
        for (int k = 0; k < NRAYS; ++k) {
            float ang = (float(k) + 0.5) * (TAU / float(NRAYS));
            vec2 dir = vec2(cos(ang), sin(ang));
            float rPrev = 0.0;
            float aPrev = mask;
            for (int st = 1; st <= RSTEPS; ++st) {
                float r = stepR * float(st);
                float a = maskAt(v_uv + dir * r * px);
                bool crossed = (a < 0.5 && aPrev >= 0.5)
                    || (a >= 0.5 && aPrev < 0.5);
                if (crossed) {
                    float t = clamp((aPrev - 0.5) / (aPrev - a), 0.0, 1.0);
                    float rh = rPrev + t * (r - rPrev);
                    if (rh < bestR) {
                        bestR = rh;
                        bestDir = dir;
                    }
                    break;
                }
                rPrev = r;
                aPrev = a;
            }
        }
        dEdge = clamp(bestR, 0.0, bevelPx);
        prof = clamp(1.0 - dEdge / bevelPx, 0.0, 1.0);

        if (bestR < bevelPx) {
            // Normal: un anillo alrededor del píxel con radio dEdge + 4
            // cruza siempre el contorno; la suma ponderada por alfa de las
            // muestras apunta hacia el interior (normal exacta en rectas y
            // en arcos, sin saltos).
            vec2 ringSum = vec2(0.0);
            float ringR = dEdge + 4.0;
            for (int k = 0; k < NRING; ++k) {
                float ang = (float(k) + 0.5) * (TAU / float(NRING));
                vec2 dir = vec2(cos(ang), sin(ang));
                float a = maskAt(v_uv + dir * ringR * px);
                ringSum += dir * a;
            }
            if (length(ringSum) > 0.001) {
                n = -normalize(ringSum);
            } else {
                n = -bestDir;
            }

            // Curvatura: cobertura de un anillo alrededor del punto del
            // contorno. 0.5 = recta, <0.5 convexa, >0.5 cóncava.
            vec2 hitUV = v_uv + bestDir * bestR * px;
            float ringCov = 0.0;
            for (int k = 0; k < NRING; ++k) {
                float ang = (float(k) + 0.5) * (TAU / float(NRING));
                vec2 dir = vec2(cos(ang), sin(ang));
                ringCov += maskAt(hitUV + dir * 8.0 * px);
            }
            ringCov /= float(NRING);
            cornerness = smoothstep(0.03, 0.09, abs(ringCov - 0.5) * 2.0);
        }
    }

    // Luz desde arriba a la izquierda (y crece hacia abajo en Qt).
    vec2 L = normalize(vec2(-0.55, -0.83));
    float nl = dot(n, L);
    float hi = max(nl, 0.0);
    float lo = max(-nl, 0.0);

    // Tinte de énfasis: el acento de la paleta tiñe el cuerpo del vidrio de
    // forma contenida (el texto claro debe seguir legible incluso sobre
    // fondos claros) y el bisel/los brillos sólo muy poquito. Las piezas
    // activas (uAccentFill) pasan al acento claro con letra oscura.
    float tintK = clamp(uTint, 0.0, 1.0);
    float fillK = clamp(uAccentFill, 0.0, 1.0);
    vec3 accent = clamp(uPrimary.rgb, 0.0, 1.0);
    // Luz de paleta (gris perla cálido, nunca blanco puro) con un toque de
    // acento: el bisel y los brillos acompañan sin encandilar.
    vec3 baseLight = mix(uSurface.rgb, vec3(0.80, 0.84, 0.90), 0.72);
    vec3 lightCol = mix(baseLight, accent, min(tintK * 0.30, 0.30));
    // Anime: la luz es blanco puro, sin el gris perla del cristal normal.
    float animeK = clamp(uAnime, 0.0, 1.0);
    lightCol = mix(lightCol, vec3(1.0), animeK * 0.88);
    vec3 coolCol = mix(mix(baseLight, vec3(0.74, 0.82, 0.94), 0.35),
                       accent, min(tintK * 0.20, 0.20));

    // Volumen 3D: el chaflán se inclina hacia fuera en el filo y se aplana
    // hacia dentro; la normal resultante (con z) recibe luz y especular.
    float thick = clamp(uThickness, 0.0, 1.0);
    float slope = clamp(uSlope, 0.0, 3.0);
    // Grosor direccional: el chaflán se ensancha del lado iluminado y se
    // estrecha del opuesto.
    float dirScale = clamp(1.0 - thick * 0.45 * nl, 0.45, 1.9);
    float profDir = clamp(1.0 - dEdge * dirScale / bevelPx, 0.0, 1.0);
    float tilt = profDir * slope * (1.0 + thick * 0.35 * nl);
    vec3 N = normalize(vec3(n * tilt, 1.0));
    vec3 L3 = normalize(vec3(L, 0.72));
    vec3 H3 = normalize(L3 + vec3(0.0, 0.0, 1.0));
    float ndl = max(dot(N, L3), 0.0);
    vec3 Lf = normalize(vec3(0.45, 0.55, 0.70));
    float fillD = max(dot(N, Lf), 0.0);
    float spec = pow(max(dot(N, H3), 0.0), 30.0) * prof;

    // Velo oscuro adaptado a la paleta (premultiplicado): base de superficie
    // casi negra con una pizca de acento para conservar la identidad de la
    // paleta sin perder contraste. Con uAccentFill la pieza activa usa el
    // acento claro (su texto/icono ya cambia a onPrimary). Con uVeil en 0 el
    // cuerpo queda transparente: el cristal es sólo luz de borde.
    vec3 baseVeil = mix(uSurface.rgb, vec3(0.95, 0.97, 1.0), 0.04);
    vec3 darkVeil = mix(baseVeil, accent, tintK * 0.45);
    vec3 lightVeil = mix(accent, vec3(0.90, 0.93, 0.97), 0.22);
    vec3 veilCol = mix(darkVeil, lightVeil, fillK);
    float veilA = clamp(uVeil, 0.0, 1.0);
    vec4 col = vec4(veilCol * veilA, veilA);

    // Oclusión ambiental interior: sombra suave pegada a TODO el contorno,
    // más profunda en el lado opuesto a la luz. Se apaga al llegar a
    // bevelPx para no velar el centro.
    float aoMask = exp(-dEdge / max(1.0, bevelPx * 0.55))
        * smoothstep(0.0, 0.25, prof);
    float aoA = clamp(uAo, 0.0, 1.5) * 0.42 * aoMask * (0.55 + 0.45 * lo);
    vec3 aoCol = mix(uSurface.rgb, accent * 0.60, tintK * 0.45) * 0.30;
    col = over(vec4(aoCol * aoA, aoA), col);

    // Sombra interior direccional en el lado opuesto a la luz.
    float sa = 0.16 * lo * profDir;
    col = over(vec4(0.0, 0.0, 0.0, sa), col);

    // Luz difusa del bisel en TODO el contorno, según la normal 3D.
    float ha = uRim * (0.22 + 0.26 * ndl + 0.12 * lo) * profDir;
    col = over(vec4(lightCol * ha, ha), col);

    // Luz de relleno desde abajo-derecha (fría, tomada de la paleta).
    float fa = clamp(uFill, 0.0, 1.0) * 0.20 * fillD * prof;
    vec3 fillCol = mix(mix(uTertiary.rgb, accent, tintK * 0.50), coolCol, 0.45);
    col = over(vec4(fillCol * fa, fa), col);

    // Luz transmitida del lado opuesto (la que atraviesa el vidrio).
    float ga = uRim * 0.14 * lo * pow(profDir, 1.5);
    col = over(vec4(lightCol * ga, ga), col);

    // Luz acumulada interior (cáustica falsa): banda suave justo dentro del
    // lado en sombra, donde se concentra la luz refractada.
    float cBand = exp(-pow((dEdge - bevelPx * 0.58) / max(1.0, bevelPx * 0.34), 2.0));
    float ca = clamp(uCaustic, 0.0, 1.5) * 0.22 * cBand * (0.20 + 0.80 * lo)
        * smoothstep(0.0, 0.15, prof);
    vec3 cCol = mix(mix(mix(uSecondary.rgb, uTertiary.rgb, 0.40),
                        accent, tintK * 0.60), coolCol, 0.35);
    col = over(vec4(cCol * ca, ca), col);

    // Brillo especular 3D del chaflán: lado que mira a la luz y esquinas.
    float specA = uRim * (0.28 + 0.34 * animeK) * spec * (0.55 + 0.45 * hi);
    vec3 specCol = mix(baseLight, accent, min(tintK * 0.24, 0.24));
    specCol = mix(specCol, uSecondary.rgb, 0.10);
    col = over(vec4(specCol * specA, specA), col);

    // Brillo de curvatura en las esquinas.
    float cornerA = uRim * clamp(uCorner, 0.0, 1.0) * (0.24 + 0.22 * animeK)
        * cornerness * smoothstep(0.0, 0.25, prof) * (0.40 + 0.60 * hi);
    vec3 cornerCol = mix(mix(baseLight, accent,
                             0.10 + 0.16 * tintK),
                         uTertiary.rgb, 0.14);
    col = over(vec4(cornerCol * cornerA, cornerA), col);

    // Filo fino que abraza TODA la silueta: el déficit de cobertura a 2 px
    // da una banda de ~2 px pegada al contorno, sin escalones, esquinas
    // incluidas.
    float nearL = maskAt(v_uv - vec2(2.0 * px.x, 0.0));
    float nearR = maskAt(v_uv + vec2(2.0 * px.x, 0.0));
    float nearU = maskAt(v_uv - vec2(0.0, 2.0 * px.y));
    float nearD = maskAt(v_uv + vec2(0.0, 2.0 * px.y));
    float rimBand = clamp(1.0 - min(min(nearL, nearR), min(nearU, nearD)), 0.0, 1.0) * mask;
    float la = uRim * (0.38 + 0.18 * hi) * (1.0 + 1.6 * animeK) * rimBand;
    col = over(vec4(lightCol * la, la), col);

    // Neón: borde luminoso con el acento de la paleta y halo suave.
    if (uNeon > 0.001) {
        float edgeLine = (1.0 - smoothstep(1.2, 2.4, dEdge)) * mask;
        float halo = (1.0 - smoothstep(2.0, 9.0, dEdge)) * mask;
        float sweep = 0.5 + 0.5 * sin((v_uv.x + v_uv.y) * 6.2831);
        vec3 oledCol = clamp(uPrimary.rgb * 1.6, 0.0, 1.0);
        vec3 mambaCol = clamp(uPrimary.rgb * 0.55, 0.0, 1.0);
        vec3 neonCol = mix(mambaCol, oledCol, sweep);
        float ea = uNeon * 0.95 * edgeLine;
        col = over(vec4(neonCol * ea, ea), col);
        float ha = uNeon * 0.35 * halo;
        col = over(vec4(neonCol * ha, ha), col);
    }

    // Anime: línea blanca pura y pronunciada pegada al borde, como el
    // contorno dibujado de un cristal en anime, con una segunda línea
    // interior más fina.
    if (animeK > 0.001) {
        float edgeLine = (1.0 - smoothstep(1.6, 2.6, dEdge)) * mask;
        float ea = animeK * 0.85 * edgeLine;
        col = over(vec4(vec3(ea), ea), col);
        float innerLine = exp(-pow((dEdge - 5.0) / 1.1, 2.0)) * mask;
        float ia = animeK * 0.35 * innerLine * (0.4 + 0.6 * hi);
        col = over(vec4(vec3(ia), ia), col);
    }

    // Dispersión de color: dos bandas finas, una rojiza y otra azulada.
    float w = bevelPx * 0.12 + 0.5;
    float r1 = exp(-pow((dEdge - bevelPx * 0.30) / w, 2.0));
    float b1 = exp(-pow((dEdge - bevelPx * 0.42) / w, 2.0));
    float da = 0.08 * uRim * (0.3 + 0.7 * max(hi, lo)) * smoothstep(0.0, 0.15, prof);
    vec3 disp = vec3(1.0, 0.35, 0.55) * r1 + vec3(0.35, 0.60, 1.0) * b1;
    disp = mix(disp, accent, tintK * 0.35);
    col = over(vec4(disp * da, da * max(r1, b1)), col);

    // Brillo suave en la parte de arriba. Se recorta cuando el velo ya es
    // opaco para no levantar el fondo y comer contraste al texto.
    float sheen = uGloss * (0.05 + 0.05 * animeK) * (1.0 - 0.35 * veilA)
        * (1.0 - smoothstep(0.0, 0.55, v_uv.y));
    col = over(vec4(lightCol * sheen, sheen), col);

    // Anime: dos franjas de brillo duras en diagonal, como el reflejo
    // dibujado en una ventana de anime, y un destello de cuatro puntas
    // cerca de la esquina superior izquierda en piezas grandes.
    if (animeK > 0.001) {
        float su = pixel.x + pixel.y;
        float m = min(uW, uH);
        float b1 = 1.0 - smoothstep(0.075 * m, 0.085 * m,
                                    abs(su - 0.85 * m));
        float b2 = 1.0 - smoothstep(0.03 * m, 0.04 * m,
                                    abs(su - 1.22 * m));
        float deep = smoothstep(0.0, 3.0, dEdge - 2.0);
        float ba = animeK * 0.42 * max(b1, b2 * 0.85) * deep;
        col = over(vec4(vec3(ba), ba), col);
        if (uW > 120.0 && uH > 60.0) {
            vec2 sp = vec2(uW * 0.10, uH * 0.16);
            vec2 d = abs(pixel - sp);
            float star = pow(max(0.0, 1.0 - d.x / 22.0), 3.0)
                * pow(max(0.0, 1.0 - d.y / 3.0), 2.0)
                + pow(max(0.0, 1.0 - d.y / 22.0), 3.0)
                * pow(max(0.0, 1.0 - d.x / 3.0), 2.0);
            float sta = animeK * 0.9 * clamp(star, 0.0, 1.0) * deep;
            col = over(vec4(vec3(sta), sta), col);
        }
    }

    // Reflejo diagonal que cruza la pieza. Con shimmer en 0 no hay nada
    // animado: el shader queda estático.
    float sweepS = (pixel.x + pixel.y * 0.6) / (uW + uH * 0.6);
    float phase = fract(uTime * 0.038) * 1.6 - 0.3;
    float band = uShimmer * 0.14 * exp(-pow((sweepS - phase) * 9.0, 2.0));
    col = over(vec4(lightCol * band, band), col);

    // Grano fino, doblado hacia dentro por el bisel, escalado por la
    // alfa: con el cuerpo transparente no flota sobre el escritorio.
    vec2 warped = pixel - n * (prof * bevelPx * 0.4);
    float grain = hash21(floor(warped)) - 0.5;
    vec3 grainCol = mix(baseLight, accent, min(tintK * 0.15, 0.15));
    col.rgb += grainCol * (grain * clamp(uGrain, 0.0, 0.5) * col.a);

    // Borde de énfasis (legado): el filo toma el primario de la paleta.
    if (uBorder > 0.5) {
        vec3 rimCol = mix(uPrimary.rgb, vec3(1.0, 0.99, 0.97),
            0.10 + 0.25 * hi);
        float edgeA = rimBand;
        col.rgb = mix(col.rgb, rimCol * edgeA, edgeA);
        col.a = max(col.a, edgeA);
    }

    // Qt espera el color premultiplicado.
    fragColor = col * mask * qt_Opacity;
}
