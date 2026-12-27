#version 440
// Superficie de vidrio líquido sin fondo, adaptada a máscara.
// Basada en LiquidGlassSurface (variante sin backdrop): pinta un velo
// translúcido, bisel iluminado con luz arriba a la izquierda, sombra
// interior en el lado opuesto, filo fino, dispersión de color en dos
// bandas, sheen superior y un reflejo lento que cruza la pieza. No lee
// nada de lo que hay detrás: es toda luz sobre transparencia.
//
// La silueta llega como máscara alfa (el Shape/Rectangle de la pieza),
// así que respeta labios cóncavos y radios distintos por esquina, que un
// SDF de rectángulo redondeado no puede representar. La distancia al
// borde y la normal salen de la cobertura de la máscara muestreada a
// cinco radios en cuatro direcciones.

layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    float uTime;      // avanza el reflejo que cruza la pieza
    float uBorder;    // legado: borde de énfasis del primario
    float uAlpha;     // opacidad base del velo (glassAlpha)
    vec4 uSurface;
    vec4 uPrimary;
    vec4 uSecondary;
    vec4 uTertiary;
    float uBevel;     // ancho del chaflán en px
    float uRim;       // intensidad de los brillos del borde (0..1)
    float uGloss;     // brillo suave de la parte superior (0..1)
    float uShimmer;   // intensidad del reflejo que cruza (0 lo apaga)
    float uVeil;      // opacidad del velo del cuerpo (0 = cuerpo transparente)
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

float alphaAt(vec2 uv) {
    return texture(source, clamp(uv, vec2(0.0), vec2(1.0))).a;
}

// Distancia al borde en una dirección (px): primer cruce de la cobertura
// por debajo de 0.5, interpolado entre radios de muestra consecutivos.
// Radios: 1, 4.5, 8, 11.5, 15 px.
float edgeDistance(float c0, float c1, float c2, float c3, float c4) {
    if (c0 < 0.5) return 1.5 - c0;
    if (c1 < 0.5) return 1.0 + 3.5 * (c0 - 0.5) / max(c0 - c1, 0.001);
    if (c2 < 0.5) return 4.5 + 3.5 * (c1 - 0.5) / max(c1 - c2, 0.001);
    if (c3 < 0.5) return 8.0 + 3.5 * (c2 - 0.5) / max(c2 - c3, 0.001);
    if (c4 < 0.5) return 11.5 + 3.5 * (c3 - 0.5) / max(c3 - c4, 0.001);
    return 15.0;
}

void main() {
    // La silueta de la forma (Shape de barra/dock o Rectangle de tarjeta)
    // llega como máscara alfa: así el cristal respeta radios y contornos.
    float mask = texture(source, v_uv).a;
    if (mask < 0.004) {
        fragColor = vec4(0.0);
        return;
    }

    vec2 px = vec2(1.0 / max(1.0, uW), 1.0 / max(1.0, uH));
    vec2 pixel = vec2(v_uv.x * uW, v_uv.y * uH);
    float bevelPx = clamp(uBevel, 2.0, 0.5 * min(uW, uH));

    // Cobertura alfa a cinco radios (1..15 px) en las cuatro direcciones.
    // Todo con muestras de la máscara, sin leer el escritorio.
    float cL0 = alphaAt(v_uv - vec2(1.0 * px.x, 0.0));
    float cL1 = alphaAt(v_uv - vec2(4.5 * px.x, 0.0));
    float cL2 = alphaAt(v_uv - vec2(8.0 * px.x, 0.0));
    float cL3 = alphaAt(v_uv - vec2(11.5 * px.x, 0.0));
    float cL4 = alphaAt(v_uv - vec2(15.0 * px.x, 0.0));
    float cR0 = alphaAt(v_uv + vec2(1.0 * px.x, 0.0));
    float cR1 = alphaAt(v_uv + vec2(4.5 * px.x, 0.0));
    float cR2 = alphaAt(v_uv + vec2(8.0 * px.x, 0.0));
    float cR3 = alphaAt(v_uv + vec2(11.5 * px.x, 0.0));
    float cR4 = alphaAt(v_uv + vec2(15.0 * px.x, 0.0));
    float cU0 = alphaAt(v_uv - vec2(0.0, 1.0 * px.y));
    float cU1 = alphaAt(v_uv - vec2(0.0, 4.5 * px.y));
    float cU2 = alphaAt(v_uv - vec2(0.0, 8.0 * px.y));
    float cU3 = alphaAt(v_uv - vec2(0.0, 11.5 * px.y));
    float cU4 = alphaAt(v_uv - vec2(0.0, 15.0 * px.y));
    float cD0 = alphaAt(v_uv + vec2(0.0, 1.0 * px.y));
    float cD1 = alphaAt(v_uv + vec2(0.0, 4.5 * px.y));
    float cD2 = alphaAt(v_uv + vec2(0.0, 8.0 * px.y));
    float cD3 = alphaAt(v_uv + vec2(0.0, 11.5 * px.y));
    float cD4 = alphaAt(v_uv + vec2(0.0, 15.0 * px.y));
    float covL = cL0 + cL1 + cL2 + cL3 + cL4;
    float covR = cR0 + cR1 + cR2 + cR3 + cR4;
    float covU = cU0 + cU1 + cU2 + cU3 + cU4;
    float covD = cD0 + cD1 + cD2 + cD3 + cD4;

    // Distancia al borde más cercano (px) y normal hacia afuera: el
    // gradiente de cobertura apunta hacia dentro, así que la normal es
    // su negativo. Donde el gradiente muere (interior profundo) da igual:
    // el perfil del bisel ya vale cero.
    float dEdge = min(
        edgeDistance(cL0, cL1, cL2, cL3, cL4),
        edgeDistance(cR0, cR1, cR2, cR3, cR4));
    dEdge = min(dEdge, edgeDistance(cU0, cU1, cU2, cU3, cU4));
    dEdge = min(dEdge, edgeDistance(cD0, cD1, cD2, cD3, cD4));
    vec2 grad = vec2(covR - covL, covD - covU);
    vec2 n = length(grad) > 0.001 ? -normalize(grad) : vec2(0.0, -1.0);

    // Luz desde arriba a la izquierda (y crece hacia abajo en Qt).
    vec2 L = normalize(vec2(-0.55, -0.83));
    float nl = dot(n, L);
    float hi = max(nl, 0.0);   // lado que mira a la luz
    float lo = max(-nl, 0.0);  // lado opuesto

    // Perfil del bisel: 1 en el borde, 0 al terminar la zona curva. El
    // exponente bajo reparte la luz más adentro para que el chaflán se
    // marque también en los tramos lisos.
    float t = clamp(dEdge / bevelPx, 0.0, 1.0);
    float prof = pow(1.0 - t, 1.6);

    // Velo translúcido adaptado a la paleta (premultiplicado). Con uVeil
    // en 0 el cuerpo queda transparente: el cristal es sólo luz de borde.
    vec3 veilCol = mix(uSurface.rgb, vec3(0.93, 0.96, 1.0), 0.30);
    float veilA = clamp(uVeil, 0.0, 1.0);
    vec4 col = vec4(veilCol * veilA, veilA);

    // Sombra interior en el lado opuesto a la luz: grosor del cristal.
    float sa = 0.22 * lo * prof;
    col = over(vec4(0.0, 0.0, 0.0, sa), col);

    // Luz en el bisel, en TODO el contorno: el lado que mira a la luz
    // recibe el reflejo directo y el opuesto la luz que atraviesa el
    // vidrio, así que el chaflán se marca completo en barra, dock y menús.
    float ha = uRim * (0.65 * hi + 0.40 * lo) * prof;
    col = over(vec4(vec3(ha), ha), col);

    // Destello del lado opuesto (la luz que atraviesa el vidrio).
    float ga = uRim * 0.32 * lo * pow(prof, 1.5);
    col = over(vec4(vec3(ga), ga), col);

    // Filo fino y nítido del contorno, con base luminosa en todo el
    // perímetro (0.55) y extra en el lado iluminado.
    float la = uRim * (0.55 + 0.45 * hi) * exp(-dEdge / 1.1);
    col = over(vec4(vec3(la), la), col);

    // Dispersión de color: dos bandas finas, una rojiza y otra azulada.
    float w = bevelPx * 0.12 + 0.5;
    float r1 = exp(-pow((dEdge - bevelPx * 0.30) / w, 2.0));
    float b1 = exp(-pow((dEdge - bevelPx * 0.42) / w, 2.0));
    float da = 0.11 * uRim * (0.3 + 0.7 * max(hi, lo));
    vec3 disp = vec3(1.0, 0.35, 0.55) * r1 + vec3(0.35, 0.60, 1.0) * b1;
    col = over(vec4(disp * da, da * max(r1, b1)), col);

    // Brillo suave en la parte de arriba.
    float sheen = uGloss * 0.10 * (1.0 - smoothstep(0.0, 0.55, v_uv.y));
    col = over(vec4(vec3(sheen), sheen), col);

    // Reflejo diagonal que cruza la pieza, lento y continuo.
    float s = (pixel.x + pixel.y * 0.6) / (uW + uH * 0.6);
    float phase = fract(uTime * 0.038) * 1.6 - 0.3;
    float band = uShimmer * 0.14 * exp(-pow((s - phase) * 9.0, 2.0));
    col = over(vec4(vec3(band), band), col);

    // Grano fino, doblado hacia dentro por el bisel: la única textura que
    // hay se curva como si el canto grueso doblara la luz.
    vec2 inward = length(grad) > 0.001 ? normalize(grad) : vec2(0.0);
    vec2 warped = pixel + inward * (prof * bevelPx * 0.4);
    float grain = hash21(floor(warped)) - 0.5;
    // Escalado por la alfa: con el cuerpo transparente el grano no flota
    // sobre el escritorio, sólo texturiza donde hay vidrio.
    col.rgb += vec3(0.93, 0.96, 1.0) * (grain * 0.045 * col.a);

    // Borde de énfasis (legado): el filo toma el primario de la paleta.
    if (uBorder > 0.5) {
        vec3 rimCol = mix(uPrimary.rgb, vec3(1.0, 0.99, 0.97),
            0.10 + 0.25 * hi);
        float edgeA = exp(-dEdge / 1.4);
        col.rgb = mix(col.rgb, rimCol * edgeA, edgeA);
        col.a = max(col.a, edgeA);
    }

    // Qt espera el color premultiplicado.
    fragColor = col * mask * qt_Opacity;
}
