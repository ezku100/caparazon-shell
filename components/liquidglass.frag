#version 440
layout(location = 0) in vec2 v_uv;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float uW;
    float uH;
    float uTime;
    float uBorder;
    float uAlpha;
    vec4 uSurface;
    vec4 uPrimary;
    vec4 uSecondary;
    vec4 uTertiary;
};
layout(binding = 1) uniform sampler2D source;

// Ruido de valor con tres octavas: el "líquido" se insinúa con luz y color
// sobre el tinte translúcido, sin necesitar el blur real del escritorio.
float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * (3.0 - 2.0 * f);
    float a = hash21(i);
    float b = hash21(i + vec2(1.0, 0.0));
    float c = hash21(i + vec2(0.0, 1.0));
    float d = hash21(i + vec2(1.0, 1.0));
    return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
    float value = 0.0;
    float amp = 0.55;
    for (int i = 0; i < 3; ++i) {
        value += amp * vnoise(p);
        p = p * 2.07 + vec2(13.1, 7.7);
        amp *= 0.5;
    }
    return value;
}

float alphaAt(vec2 uv) {
    return texture(source, clamp(uv, vec2(0.0), vec2(1.0))).a;
}

// Cáustica líquida en coordenadas de patrón (píxel lógico / ref). Es una
// función para poder reevaluarla con pequeños desplazamientos por canal en
// la dispersión cromática del filo.
float causticAt(vec2 q) {
    vec2 flow = q * vec2(3.1, 4.3);
    float n = fbm3(flow + vec2(uTime * 0.20, -uTime * 0.14));
    float n2 = fbm3(flow * 1.85 + vec2(-uTime * 0.15, uTime * 0.18) + vec2(4.7, 1.9));
    float c = smoothstep(0.48, 0.82, n * 0.62 + n2 * 0.46);
    c *= 0.65 + 0.35 * sin((q.x + q.y) * 5.0 + uTime * 0.5);
    return c;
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
    vec2 p = v_uv - 0.5;
    vec2 pixel = vec2(v_uv.x * uW, v_uv.y * uH);
    // Escala de referencia fija en píxeles lógicos: el patrón de cáusticas
    // y grano mide lo mismo en barra, dock, menú y submenú. Antes se
    // normalizaba por la altura y cada superficie parecía un shader distinto.
    float ref = 620.0;
    float t = uTime;

    // Refracción de lente en el filo: cobertura alfa en las cuatro direcciones
    // a cinco radios (1..15 px). Cerca del borde la cobertura baja, lo que da
    // cuán cerca estamos y hacia dónde queda el interior. Dentro de esa banda
    // de 12-16 px el patrón (cáusticas y grano) se desplaza hacia dentro hasta
    // ~12 px, como si el canto grueso del vidrio doblara la luz del fondo.
    // Todo con muestras de la máscara, sin leer el escritorio.
    float covL = 0.0;
    float covR = 0.0;
    float covU = 0.0;
    float covD = 0.0;
    for (int i = 0; i < 5; ++i) {
        float r = 1.0 + float(i) * 3.5;
        covL += alphaAt(v_uv - vec2(r * px.x, 0.0));
        covR += alphaAt(v_uv + vec2(r * px.x, 0.0));
        covU += alphaAt(v_uv - vec2(0.0, r * px.y));
        covD += alphaAt(v_uv + vec2(0.0, r * px.y));
    }
    float invN = 0.2;
    float proxL = 1.0 - covL * invN;
    float proxR = 1.0 - covR * invN;
    float proxU = 1.0 - covU * invN;
    float proxD = 1.0 - covD * invN;
    float edgeProx = clamp(max(max(proxL, proxR), max(proxU, proxD)), 0.0, 1.0);
    float bend = edgeProx * edgeProx * (3.0 - 2.0 * edgeProx);
    vec2 inward = vec2(covR - covL, covD - covU);
    float inwardLen = length(inward);
    inward = inwardLen > 0.001 ? inward / inwardLen : vec2(0.0);
    vec2 warped = pixel + inward * (bend * 12.0);
    vec2 q = (warped - vec2(0.5 * uW, 0.5 * uH)) / ref;

    // Cuerpo neutro y luminoso: el protagonista es el cristal, no un tinte
    // de color. La paleta del wallpaper sólo asoma en dosis muy suaves.
    vec3 base = mix(uSurface.rgb, vec3(0.72, 0.78, 0.86), 0.08);
    vec2 centerA = vec2(-0.24 * uW, -0.24 * uH) / ref;
    vec2 centerB = vec2( 0.26 * uW,  0.26 * uH) / ref;
    vec2 centerC = vec2( 0.06 * uW,  0.04 * uH) / ref;
    float bloomA = exp(-length((q - centerA) * vec2(0.75, 1.2)) * 2.4);
    float bloomB = exp(-length((q - centerB) * vec2(0.8, 1.3)) * 2.6);
    float bloomC = exp(-length((q - centerC) * vec2(0.9, 1.4)) * 3.2);
    vec3 tint = base;
    tint = mix(tint, uPrimary.rgb, 0.06 * bloomA);
    tint = mix(tint, uSecondary.rgb, 0.06 * bloomB);
    tint = mix(tint, uTertiary.rgb, 0.04 * bloomC);

    // Cáusticas líquidas: ruido lento de tres octavas, casi blancas y con un
    // leve matiz del acento terciario/primario de la paleta. En el filo se
    // separan R y B (1-2 px en sentido tangente) para una dispersión
    // cromática muy leve, como un prisma de vidrio.
    vec3 causticRGB = vec3(causticAt(q));
    if (edgeProx > 0.02) {
        vec2 tangent = vec2(-inward.y, inward.x);
        vec2 split = tangent * (bend * 2.0 / ref);
        causticRGB.r = causticAt(q + split);
        causticRGB.b = causticAt(q - split);
    }
    float caustic = causticRGB.g;
    vec3 causticCol = mix(vec3(1.0), mix(uPrimary.rgb, uTertiary.rgb, 0.5), 0.16);
    tint += causticCol * causticRGB * 0.18;

    // Barrido especular diagonal, halo superior y leve relieve vertical.
    // Todo medido en píxeles lógicos (el mismo "ref" que las cáusticas):
    // así el brillo tiene el mismo grosor en barra, dock, menú y submenú.
    float topHalo = exp(-pixel.y / 22.0);
    float bandPos = fract(t * 0.028);
    vec2 bandPx = pixel / ref;
    float band = exp(-pow((bandPx.x * 0.72 + bandPx.y * 0.58 - bandPos * 1.7 + 0.28) * 5.0, 2.0));
    tint += vec3(1.0, 0.99, 0.97) * (topHalo * 0.10 + band * 0.08);
    tint *= 0.94 + 0.06 * (1.0 - smoothstep(0.0, 260.0, pixel.y));

    // Grano de vidrio esmerilado: sólo el píxel fino. Sin nieblas de baja
    // frecuencia (las manchas grandes de fbm empañaban el cristal). Medido
    // en píxeles lógicos para que barra, dock, menú y submenú tengan el
    // mismo grano.
    float grain = hash21(floor(warped)) - 0.5;
    tint += vec3(0.93, 0.96, 1.0) * (grain * 0.045);

    // Filo interior: el vecindario de la máscara da el grosor del borde sin
    // conocer la trayectoria (sirve para barra, dock y tarjetas).
    float nearL = alphaAt(v_uv - vec2(2.0 * px.x, 0.0));
    float nearR = alphaAt(v_uv + vec2(2.0 * px.x, 0.0));
    float nearU = alphaAt(v_uv - vec2(0.0, 2.0 * px.y));
    float nearD = alphaAt(v_uv + vec2(0.0, 2.0 * px.y));
    float rim = clamp(1.0 - min(min(nearL, nearR), min(nearU, nearD)), 0.0, 1.0) * mask;

    float farL = alphaAt(v_uv - vec2(9.0 * px.x, 0.0));
    float farR = alphaAt(v_uv + vec2(9.0 * px.x, 0.0));
    float farU = alphaAt(v_uv - vec2(0.0, 9.0 * px.y));
    float farD = alphaAt(v_uv + vec2(0.0, 9.0 * px.y));
    float inner = clamp(1.0 - min(min(farL, farR), min(farU, farD)), 0.0, 1.0) * mask;

    // Esquinas redondeadas: en la diagonal falta máscara sólo donde el
    // contorno gira; en los tramos rectos los vecinos diagonales son
    // opacos. Ahí el filo curvo concentra la luz y enciende el destello.
    float dLU = alphaAt(v_uv - vec2(2.0 * px.x, 2.0 * px.y));
    float dRU = alphaAt(v_uv + vec2(2.0 * px.x, -2.0 * px.y));
    float dLD = alphaAt(v_uv - vec2(2.0 * px.x, -2.0 * px.y));
    float dRD = alphaAt(v_uv + vec2(2.0 * px.x, 2.0 * px.y));
    float corner = clamp(1.0 - min(min(dLU, dRU), min(dLD, dRD)), 0.0, 1.0);

    // El filo superior recibe más luz; el inferior queda un poco más hondo,
    // pero el contorno entero lleva su línea: el canto ilumina en todo el
    // perímetro, no sólo donde gira. Con el estilo "borde" activo el filo
    // del cristal toma el primario de la paleta para que el borde de énfasis
    // siga presente también en Liquid Glass (el trazo original queda debajo
    // del shader como máscara).
    float topSide = clamp(0.5 - p.y, 0.0, 1.0);

    // La luz del canto no es blanca pura: sale de la paleta (primario y
    // terciario mezclados y llevados casi a blanco) para que el destello
    // acompañe la estética del estilo en vez de romperla.
    vec3 accentLight = mix(uPrimary.rgb, uTertiary.rgb, 0.5);
    vec3 shineCol = mix(vec3(1.0), accentLight, 0.32);

    vec3 rimCol = mix(base, shineCol, 0.40 + 0.45 * topSide);
    float rimMix = 0.80;
    if (uBorder > 0.5) {
        // Borde de énfasis: el filo es del primario de la paleta en todo el
        // contorno, apenas aclarado por la luz superior, igual que el trazo
        // de 1.5 px del resto de estilos. Se mezcla casi opaco para que se
        // lea nítido sobre el cristal.
        rimCol = mix(uPrimary.rgb, vec3(1.0, 0.99, 0.97),
            0.10 + 0.25 * topSide);
        rimMix = 1.0;
    }
    tint = mix(tint, rimCol, rim * rimMix);

    // Brillo especular continuo en todo el contorno: visible en cualquier
    // tramo recto, algo más fuerte arriba (la luz entra desde arriba) y con
    // remate suave en las esquinas redondeadas, donde el canto curvo
    // concentra el reflejo. Con borde de énfasis el destello baja para no
    // lavar el acento.
    float shine = 0.24 + 0.18 * topSide + corner * 0.40;
    if (uBorder > 0.5) {
        shine *= 0.45;
    }
    tint += shineCol * rim * shine;
    tint += mix(vec3(1.0), uSecondary.rgb, 0.14) * inner * 0.09;

    float alpha = uAlpha + rim * (uBorder > 0.5 ? 0.34 : 0.24)
        + inner * 0.05 + caustic * 0.04;
    alpha = clamp(alpha, 0.0, 1.0) * mask;
    vec3 col = clamp(tint, 0.0, 1.0);
    fragColor = vec4(col * alpha, alpha) * qt_Opacity;
}
