import QtQuick
import "../theme"
import "../theme/StyleProfiles.js" as StyleProfiles

/*
  Superficie temática reutilizable. Pinta el fondo del perfil activo (sólido,
  degradado o halftone) con borde y radio configurables; los hijos no se
  atenúan. Soporta siluetas con chaflán (Lithic) y borde tipo labio.
*/
Item {
    id: root

    property string variant: "card"
    // Vacío = perfil activo; un id válido de StyleProfiles = vista previa de
    // ese perfil usando la paleta base actual para los perfiles dinámicos.
    property string profileId: ""
    // -1 delega en Theme.radius (o en StyleProfiles.radiusOf(profileId));
    // 0 deja la superficie recta en Dotsquared/Retro.
    property int radius: -1
    // Si tiene alfa > 0, pinta un relleno sólido en lugar del del perfil.
    property color color: "transparent"
    property bool showBorder: true
    // Override opcional de borde (p. ej. foco m3Primary en desplegables).
    // -1 = usar el borde del perfil; >0 o color con alfa lo sustituyen.
    property int borderWidth: -1
    property color borderColor: "transparent"
    // Silueta clásica de barra "labio" (borde cóncavo) para las superficies
    // que no usan GlassPath (degradados/halftones). lipSide: top/bottom/left/right.
    property bool lip: false
    property string lipSide: "top"
    // Receta continua compartida por barra y dock cuando comparten borde.
    property bool fused: false
    property real fusedX: 0
    property real fusedY: 0
    property real fusedWidth: 0
    property real fusedHeight: 0

    default property alias content: contentItem.data

    readonly property bool previewProfile: StyleProfiles.isValidId(root.profileId)
    readonly property var previewData: root.previewProfile
        ? StyleProfiles.profile(root.profileId)
        : null
    readonly property var profileSurfaces: {
        if (!root.previewProfile)
            return null;
        return StyleProfiles.resolveSurfaces(
            StyleProfiles.profile(root.profileId),
            StyleProfiles.resolvePalette(
                StyleProfiles.profile(root.profileId), Theme.basePalette));
    }
    readonly property int resolvedRadius: root.radius >= 0
        ? root.radius
        : (root.previewProfile
            ? StyleProfiles.radiusOf(root.profileId)
            : Theme.radius)
    // Chaflán a 45°: manda sobre resolvedRadius cuando el perfil es "cut".
    readonly property bool cutCorners: root.previewProfile
        ? StyleProfiles.cornersOf(root.previewData) === "cut"
        : Theme.corners === "cut"
    readonly property int chamferSize: root.previewProfile
        ? StyleProfiles.chamferOf(root.previewData)
        : Theme.chamfer
    readonly property var surface: {
        const list = root.previewProfile ? root.profileSurfaces : Theme.surfaces;
        if (list && list[root.variant])
            return list[root.variant];
        return list ? list.common : null;
    }
    readonly property bool customColor: root.color.a > 0
    // Color de texto/icono que el tema resolvió para esta superficie
    // (itemColor de Ambxst: overPrimary, primaryFixed, white…).
    readonly property color itemColor: root.surface && root.surface.itemColor
        ? root.surface.itemColor : Theme.m3OnSurface

    onVariantChanged: canvas.requestPaint()
    onProfileIdChanged: canvas.requestPaint()
    onRadiusChanged: canvas.requestPaint()
    onResolvedRadiusChanged: canvas.requestPaint()
    onCutCornersChanged: canvas.requestPaint()
    onChamferSizeChanged: canvas.requestPaint()
    onColorChanged: canvas.requestPaint()
    onSurfaceChanged: canvas.requestPaint()
    onShowBorderChanged: canvas.requestPaint()
    onBorderWidthChanged: canvas.requestPaint()
    onBorderColorChanged: canvas.requestPaint()
    onLipChanged: canvas.requestPaint()
    onLipSideChanged: canvas.requestPaint()
    onFusedChanged: canvas.requestPaint()
    onFusedXChanged: canvas.requestPaint()
    onFusedYChanged: canvas.requestPaint()
    onFusedWidthChanged: canvas.requestPaint()
    onFusedHeightChanged: canvas.requestPaint()
    onWidthChanged: canvas.requestPaint()
    onHeightChanged: canvas.requestPaint()

    function roundedPath(ctx, x, y, w, h, r) {
        const rr = Math.max(0, Math.min(r, Math.min(w, h) / 2));
        ctx.beginPath();
        if (rr <= 0.01) {
            ctx.rect(x, y, w, h);
            return;
        }
        ctx.moveTo(x + rr, y);
        ctx.lineTo(x + w - rr, y);
        ctx.quadraticCurveTo(x + w, y, x + w, y + rr);
        ctx.lineTo(x + w, y + h - rr);
        ctx.quadraticCurveTo(x + w, y + h, x + w - rr, y + h);
        ctx.lineTo(x + rr, y + h);
        ctx.quadraticCurveTo(x, y + h, x, y + h - rr);
        ctx.lineTo(x, y + rr);
        ctx.quadraticCurveTo(x, y, x + rr, y);
        ctx.closePath();
    }

    // CutRect: octógono con las cuatro esquinas cortadas a 45° en `cut` px
    // sobre cada lado. Sustituye a roundedPath cuando el perfil es "cut".
    function chamferPath(ctx, x, y, w, h, cut) {
        const c = Math.max(0, Math.min(Number(cut) || 0,
            Math.min(w, h) / 2));
        ctx.beginPath();
        if (c <= 0.01) {
            ctx.rect(x, y, w, h);
            return;
        }
        ctx.moveTo(x + c, y);
        ctx.lineTo(x + w - c, y);
        ctx.lineTo(x + w, y + c);
        ctx.lineTo(x + w, y + h - c);
        ctx.lineTo(x + w - c, y + h);
        ctx.lineTo(x + c, y + h);
        ctx.lineTo(x, y + h - c);
        ctx.lineTo(x, y + c);
        ctx.closePath();
    }

    // Silueta "labio" (GlassPath): borde pegado al filo con esquinas
    // cóncavas y el lado interior redondeado. Se genera en coordenadas
    // canónicas (filo arriba) y se mapea a top/bottom/left/right para que la
    // barra horizontal o vertical comparta el mismo trazado.
    function lipPath(ctx, x, y, w, h, radius) {
        const side = String(root.lipSide || "top");
        const vertical = side === "left" || side === "right";
        const len = vertical ? h : w;
        const thick = vertical ? w : h;
        const rb = Math.max(0, Math.min(radius, thick / 2));
        const rt = radius > 0 ? Math.max(0, Math.min(radius + 2, thick / 2)) : 0;

        function map(u, v) {
            if (side === "bottom")
                return [x + u, y + h - v];
            if (side === "left")
                return [x + v, y + h - u];
            if (side === "right")
                return [x + w - v, y + u];
            return [x + u, y + v];
        }
        function addLine(px, py) {
            const point = map(px, py);
            ctx.lineTo(point[0], point[1]);
        }
        function addArc(cx, cy, r, start, end) {
            if (r <= 0) {
                addLine(cx, cy);
                return;
            }
            const steps = Math.max(6, Math.ceil(r / 2));
            for (let i = 0; i <= steps; ++i) {
                const angle = start + (end - start) * (i / steps);
                addLine(cx + Math.cos(angle) * r, cy + Math.sin(angle) * r);
            }
        }

        ctx.beginPath();
        const start = map(0, 0);
        ctx.moveTo(start[0], start[1]);
        addLine(len, 0);
        // Cuña cóncava del filo: centro en el extremo del filo (len, rt),
        // no en (len - rt, 0). Así el arco es tangente al borde y a la pared
        // y vacía la esquina hacia dentro igual que GlassPath.
        addArc(len, rt, rt, -Math.PI / 2, -Math.PI);
        addLine(len - rt, thick - rb);
        // Esquinas interiores convexas (mismo sentido que GlassPath).
        addArc(len - rt - rb, thick - rb, rb, 0, Math.PI / 2);
        addLine(rt + rb, thick);
        addArc(rt + rb, thick - rb, rb, Math.PI / 2, Math.PI);
        addLine(rt, rt);
        // Segunda cuña cóncava del filo, espejo de la primera.
        addArc(0, rt, rt, 0, -Math.PI / 2);
        ctx.closePath();
    }

    function outlinePath(ctx, x, y, w, h, radius, cut) {
        if (root.cutCorners)
            root.chamferPath(ctx, x, y, w, h, cut);
        else if (root.lip)
            root.lipPath(ctx, x, y, w, h, radius);
        else
            root.roundedPath(ctx, x, y, w, h, radius);
    }

    function stopColor(stop) {
        if (!stop)
            return Theme.surface;
        if (typeof stop === "string")
            return stop;
        if (Array.isArray(stop))
            return stop[0] || Theme.surface;
        return stop.color || Theme.surface;
    }

    function stopPosition(stop) {
        if (Array.isArray(stop))
            return Number(stop[1]) || 0;
        return stop && stop.position !== undefined ? Number(stop.position) : 0;
    }

    function distance(ax, ay, bx, by) {
        const dx = ax - bx;
        const dy = ay - by;
        return Math.sqrt(dx * dx + dy * dy);
    }

    function fillGradient(ctx, gradient, stops) {
        for (let i = 0; i < stops.length; ++i) {
            gradient.addColorStop(
                Math.max(0, Math.min(1, root.stopPosition(stops[i]))),
                root.stopColor(stops[i]));
        }
        ctx.fillStyle = gradient;
        ctx.fillRect(0, 0, canvas.width, canvas.height);
    }

    function paintSurface() {
        const ctx = canvas.getContext("2d");
        if (!ctx)
            return;
        const w = canvas.width;
        const h = canvas.height;
        ctx.clearRect(0, 0, w, h);
        if (w <= 0 || h <= 0)
            return;

        const surface = root.surface || ({});
        const kind = surface.kind || "solid";
        const stops = surface.stops || [];
        const opacity = surface.opacity === undefined ? 1 : surface.opacity;
        const fusedOpaque = root.fused && opacity > 0.01 && opacity < 0.99;
        const fullW = root.fused && root.fusedWidth > 0 ? root.fusedWidth : w;
        const fullH = root.fused && root.fusedHeight > 0 ? root.fusedHeight : h;
        const offX = root.fused ? root.fusedX : 0;
        const offY = root.fused ? root.fusedY : 0;

        ctx.save();
        root.outlinePath(ctx, 0, 0, w, h, root.resolvedRadius, root.chamferSize);
        ctx.clip();
        // Cristal sin compositor que desenfoque detrás (p. ej. Liquid Glass
        // en Plasma/KWin): una base del primer color del cristal al 55 %
        // mantiene legible el texto sobre ventanas y deja traslucir el fondo.
        // Los perfiles opacos (opacidad 1) o transparentes (0) no la llevan.
        if (!root.customColor && opacity > 0.01 && opacity < 0.99) {
            ctx.globalAlpha = fusedOpaque ? 1 : 0.55;
            ctx.fillStyle = root.stopColor(stops[0]);
            ctx.fillRect(0, 0, w, h);
        }
        ctx.globalAlpha = root.customColor ? 1 : opacity;

        if (root.customColor) {
            ctx.fillStyle = root.color;
            ctx.fillRect(0, 0, w, h);
        } else if (kind === "linear" && stops.length > 1) {
            const angle = (Number(surface.angle) || 0) * Math.PI / 180;
            const dx = Math.sin(angle);
            const dy = Math.cos(angle);
            const half = 0.5 * (Math.abs(dx) * fullW + Math.abs(dy) * fullH);
            const cx = fullW / 2 - offX;
            const cy = fullH / 2 - offY;
            const gradient = ctx.createLinearGradient(
                cx - dx * half, cy - dy * half,
                cx + dx * half, cy + dy * half);
            root.fillGradient(ctx, gradient, stops);
        } else if (kind === "radial" && stops.length > 0) {
            // Ambxst mide el radio radial en coordenadas normalizadas
            // (qt_TexCoord0, 0..1): 0.5 llega al borde y 1 al máximo. El
            // Canvas trabaja en píxeles; se dibuja en un cuadrado unidad
            // escalado para conservar el mismo centro y las mismas paradas.
            const cx = surface.centerX === undefined ? 0.5 : surface.centerX;
            const cy = surface.centerY === undefined ? 0.5 : surface.centerY;
            ctx.save();
            if (root.fused) {
                ctx.scale(fullW, fullH);
                ctx.translate(-offX / fullW, -offY / fullH);
            } else {
                ctx.scale(w, h);
            }
            const gradient = ctx.createRadialGradient(cx, cy, 0, cx, cy, 1);
            for (let i = 0; i < stops.length; ++i) {
                gradient.addColorStop(
                    Math.max(0, Math.min(1, root.stopPosition(stops[i]))),
                    root.stopColor(stops[i]));
            }
            ctx.fillStyle = gradient;
            ctx.fillRect(0, 0, 1, 1);
            ctx.restore();
        } else if (kind === "halftone") {
            // Mismo muestreo que el shader halftone de Ambxst: rejilla de
            // celdas de 2 × dotMax, puntos centrados en la rejilla y radio
            // que interpola de dotMax a dotMin según la proyección del
            // gradiente (dotMin 0 / dotMax 2 = trama que se desvanece).
            const ht = surface.halftone || ({});
            ctx.fillStyle = ht.backgroundColor || root.stopColor(stops[0]);
            ctx.fillRect(0, 0, w, h);

            const dotMin = Number(ht.dotMin) || 0;
            const dotMax = Number(ht.dotMax) || 0;
            const start = ht.start === undefined ? 0 : Number(ht.start);
            const end = ht.end === undefined ? 1 : Number(ht.end);
            const angle = (Number(surface.angle) || 0) * Math.PI / 180;
            const cos = Math.cos(angle);
            const sin = Math.sin(angle);
            const centerX = fullW / 2;
            const centerY = fullH / 2;
            const corners = [
                [-centerX, -centerY],
                [fullW - centerX, -centerY],
                [-centerX, fullH - centerY],
                [fullW - centerX, fullH - centerY]
            ];
            let minGx = Infinity;
            let maxGx = -Infinity;
            let minGy = Infinity;
            let maxGy = -Infinity;
            let minProj = Infinity;
            let maxProj = -Infinity;
            for (let c = 0; c < corners.length; ++c) {
                const rx = corners[c][0];
                const ry = corners[c][1];
                const gx = cos * rx + sin * ry;
                const gy = -sin * rx + cos * ry;
                if (gx < minGx) minGx = gx;
                if (gx > maxGx) maxGx = gx;
                if (gy < minGy) minGy = gy;
                if (gy > maxGy) maxGy = gy;
                const projection = rx * sin + ry * cos;
                if (projection < minProj) minProj = projection;
                if (projection > maxProj) maxProj = projection;
            }
            const cellSize = Math.max(1, dotMax * 2);
            const range = Math.max(maxProj - minProj, 0.001);
            const activeStart = minProj + start * range;
            const activeEnd = minProj + end * range;
            const activeRange = Math.max(activeEnd - activeStart, 0.001);
            const ixMin = Math.floor(minGx / cellSize) - 1;
            const ixMax = Math.ceil(maxGx / cellSize) + 1;
            const iyMin = Math.floor(minGy / cellSize) - 1;
            const iyMax = Math.ceil(maxGy / cellSize) + 1;
            ctx.fillStyle = ht.dotColor || Theme.m3Primary;
            for (let iy = iyMin; iy <= iyMax; ++iy) {
                for (let ix = ixMin; ix <= ixMax; ++ix) {
                    const gx = ix * cellSize;
                    const gy = iy * cellSize;
                    const relX = cos * gx - sin * gy;
                    const relY = sin * gx + cos * gy;
                    const px = centerX + relX - offX;
                    const py = centerY + relY - offY;
                    const projection = relX * sin + relY * cos;
                    let dotRadius;
                    if (projection < activeStart) {
                        const growth = (activeStart - projection) / activeRange;
                        dotRadius = dotMax * (1 + growth);
                    } else if (projection > activeEnd) {
                        continue;
                    } else {
                        const t = (projection - activeStart) / activeRange;
                        dotRadius = dotMax + (dotMin - dotMax) * t;
                    }
                    if (dotRadius <= 0.01)
                        continue;
                    if (px + dotRadius < 0 || px - dotRadius > w
                            || py + dotRadius < 0 || py - dotRadius > h)
                        continue;
                    ctx.beginPath();
                    ctx.arc(px, py, dotRadius, 0, Math.PI * 2);
                    ctx.fill();
                }
            }
        } else {
            ctx.fillStyle = root.stopColor(stops[0]);
            ctx.fillRect(0, 0, w, h);
        }
        ctx.restore();

        const border = surface.border || ({});
        const borderWidth = root.borderWidth >= 0
            ? root.borderWidth : (Number(border.width) || 0);
        if (root.showBorder && borderWidth > 0) {
            const strokeColor = root.borderColor.a > 0
                ? root.borderColor
                : (border.color || Theme.m3OutlineVariant);
            ctx.save();
            ctx.strokeStyle = strokeColor;
            if (root.lip && !root.cutCorners) {
                // El labio tiene esquinas cóncavas: encoger el radio no las
                // desplaza igual que las convexas. Se recorta a la silueta
                // exacta y se traza el contorno con el doble de grosor para
                // que el borde interior siga el filo sin cruzarlo.
                ctx.lineWidth = borderWidth * 2;
                root.lipPath(ctx, 0, 0, w, h, root.resolvedRadius);
                ctx.clip();
                ctx.stroke();
            } else {
                ctx.lineWidth = borderWidth;
                const half = borderWidth / 2;
                // En un chaflán el borde interior se encoge media línea menos
                // que un radio: el corte baja 0,586 × half para seguir a 45°.
                const innerCut = Math.max(0, root.chamferSize - half * 0.5858);
                root.outlinePath(
                    ctx, half, half,
                    Math.max(0, w - borderWidth), Math.max(0, h - borderWidth),
                    Math.max(0, root.resolvedRadius - half), innerCut);
                ctx.stroke();
            }
            ctx.restore();
        }
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        antialiasing: true
        onPaint: root.paintSurface()
    }

    Item {
        id: contentItem
        anchors.fill: parent
    }
}
