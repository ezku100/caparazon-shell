import QtQuick

/*
  Icono vectorial compacto para el rediseño de Configs.

  La propuesta exterior usaba Canvas; aquí se conserva ese lenguaje, pero
  todos los símbolos se dibujan sobre una retícula de 18×18 para mantener
  el mismo grosor a los 16, 18 o 34 px de los badges.
*/

Canvas {
    id: root

    property string kind: ""
    property color color: "#ffffff"

    implicitWidth: 18
    implicitHeight: 18

    onKindChanged: requestPaint()
    onColorChanged: requestPaint()

    onPaint: {
        const ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        ctx.save();
        ctx.scale(width / 18, height / 18);
        ctx.strokeStyle = root.color;
        ctx.fillStyle = root.color;
        ctx.lineWidth = 1.7;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";

        if (root.kind === "palette") {
            ctx.beginPath();
            ctx.arc(9, 9, 6.8, 0.25, Math.PI * 1.82);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(6.8, 6.8, 1.05, 0, Math.PI * 2);
            ctx.arc(11.1, 6.8, 1.05, 0, Math.PI * 2);
            ctx.arc(6.3, 11.2, 1.05, 0, Math.PI * 2);
            ctx.fill();
        } else if (root.kind === "layout") {
            ctx.strokeRect(2.4, 3, 13.2, 10.4);
            ctx.beginPath();
            ctx.moveTo(2.4, 6.4);
            ctx.lineTo(15.6, 6.4);
            ctx.moveTo(6.2, 15.4);
            ctx.lineTo(11.8, 15.4);
            ctx.stroke();
        } else if (root.kind === "scale") {
            ctx.beginPath();
            ctx.moveTo(3, 7.3);
            ctx.lineTo(3, 3);
            ctx.lineTo(7.3, 3);
            ctx.moveTo(3, 3);
            ctx.lineTo(7.4, 7.4);
            ctx.moveTo(15, 10.7);
            ctx.lineTo(15, 15);
            ctx.lineTo(10.7, 15);
            ctx.moveTo(15, 15);
            ctx.lineTo(10.6, 10.6);
            ctx.stroke();
        } else if (root.kind === "music") {
            ctx.beginPath();
            ctx.moveTo(6.2, 13.2);
            ctx.lineTo(6.2, 4.1);
            ctx.lineTo(13.8, 2.7);
            ctx.lineTo(13.8, 11.7);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(4.6, 13.5, 2.15, 0, Math.PI * 2);
            ctx.arc(12.2, 12.1, 2.15, 0, Math.PI * 2);
            ctx.fill();
        } else if (root.kind === "vinyl") {
            ctx.beginPath();
            ctx.arc(9, 9, 6.8, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(9, 9, 2.05, 0, Math.PI * 2);
            ctx.fill();
        } else if (root.kind === "cassette") {
            ctx.strokeRect(2.2, 4.2, 13.6, 9.6);
            ctx.beginPath();
            ctx.arc(6.3, 8.8, 2.2, 0, Math.PI * 2);
            ctx.arc(11.7, 8.8, 2.2, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(5.2, 12.3);
            ctx.lineTo(12.8, 12.3);
            ctx.stroke();
        } else if (root.kind === "sync") {
            ctx.beginPath();
            ctx.arc(9, 9, 6.3, 0.35, Math.PI * 1.08);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(12.7, 4.5);
            ctx.lineTo(13.4, 8.1);
            ctx.lineTo(9.8, 8.4);
            ctx.stroke();
        } else if (root.kind === "monitor") {
            ctx.strokeRect(2.2, 3, 13.6, 8.8);
            ctx.beginPath();
            ctx.moveTo(9, 11.8);
            ctx.lineTo(9, 14.4);
            ctx.moveTo(6.4, 14.6);
            ctx.lineTo(11.6, 14.6);
            ctx.stroke();
        } else if (root.kind === "keyboard") {
            ctx.strokeRect(1.8, 4.4, 14.4, 9.2);
            ctx.beginPath();
            ctx.moveTo(4.6, 7.2);
            ctx.lineTo(5.4, 7.2);
            ctx.moveTo(8.2, 7.2);
            ctx.lineTo(9, 7.2);
            ctx.moveTo(11.8, 7.2);
            ctx.lineTo(12.6, 7.2);
            ctx.moveTo(4.4, 10.4);
            ctx.lineTo(13.6, 10.4);
            ctx.stroke();
        } else if (root.kind === "window") {
            ctx.strokeRect(2.4, 4.4, 9.4, 9.4);
            ctx.beginPath();
            ctx.moveTo(6.2, 4.4);
            ctx.lineTo(6.2, 2.4);
            ctx.lineTo(15.6, 2.4);
            ctx.lineTo(15.6, 11.8);
            ctx.lineTo(13.6, 11.8);
            ctx.stroke();
        } else if (root.kind === "behavior") {
            ctx.beginPath();
            ctx.moveTo(2.4, 5.6);
            ctx.lineTo(15.6, 5.6);
            ctx.moveTo(2.4, 12.4);
            ctx.lineTo(15.6, 12.4);
            ctx.stroke();
            ctx.beginPath();
            ctx.arc(6.4, 5.6, 2, 0, Math.PI * 2);
            ctx.arc(11.6, 12.4, 2, 0, Math.PI * 2);
            ctx.fill();
        } else if (root.kind === "bars") {
            // Escamas: barras finas de distinta altura que nacen abajo.
            const bars = [4.5, 9, 6.5, 11.5];
            ctx.lineWidth = 2.2;
            for (let i = 0; i < bars.length; ++i) {
                const x = 4 + i * 3.3;
                ctx.beginPath();
                ctx.moveTo(x, 15.2);
                ctx.lineTo(x, 15.2 - bars[i]);
                ctx.stroke();
            }
        } else if (root.kind === "waves") {
            // Mareas: una onda suave y continua.
            ctx.lineWidth = 2;
            ctx.beginPath();
            for (let i = 0; i <= 36; ++i) {
                const x = 2.6 + (i / 36) * 12.8;
                const y = 9.2 + Math.sin((i / 36) * Math.PI * 2.4) * 2.7;
                if (i === 0)
                    ctx.moveTo(x, y);
                else
                    ctx.lineTo(x, y);
            }
            ctx.stroke();
        } else if (root.kind === "solid") {
            // Núcleo: barras opacas redondeadas como el modo compacto.
            const bars = [5, 10.5, 7.5, 12];
            for (let i = 0; i < bars.length; ++i) {
                const x = 3.2 + i * 3.1;
                const h = bars[i];
                ctx.fillRect(x, 15.4 - h, 1.9, h);
            }
        } else if (root.kind === "segments") {
            // Segmentos: columnas de bloques sólidos, Núcleo troceado.
            const cols = [2, 3, 2];
            for (let c = 0; c < 3; ++c) {
                const x = 3.2 + c * 4.5;
                for (let s = 0; s < 3; ++s) {
                    if (s >= cols[c])
                        continue;
                    ctx.fillRect(x, 15.4 - s * 4.2 - 2.8, 2.6, 2.4);
                }
            }
        } else if (root.kind === "swell") {
            // Oleaje: silueta de ola rellena.
            ctx.beginPath();
            ctx.moveTo(2, 15.4);
            ctx.lineTo(2, 10.2);
            ctx.bezierCurveTo(4.6, 5.2, 6.8, 12.6, 9.2, 8.2);
            ctx.bezierCurveTo(11.6, 4.6, 13.6, 11.8, 16, 7.0);
            ctx.lineTo(16, 15.4);
            ctx.closePath();
            ctx.fill();
        } else if (root.kind === "glassSolid") {
            // Núcleo Cristal: las mismas barras con cuerpo translúcido,
            // bisel y un filo de luz interior.
            const bars = [5, 10.5, 7.5, 12];
            for (let i = 0; i < bars.length; ++i) {
                const x = 3.2 + i * 3.1;
                const h = bars[i];
                ctx.globalAlpha = 0.45;
                ctx.fillRect(x, 15.4 - h, 1.9, h);
                ctx.globalAlpha = 1;
                ctx.strokeRect(x, 15.4 - h, 1.9, h);
                ctx.globalAlpha = 0.7;
                ctx.beginPath();
                ctx.moveTo(x + 0.55, 15.4 - h + 0.8);
                ctx.lineTo(x + 0.55, 14.6);
                ctx.stroke();
                ctx.globalAlpha = 1;
            }
        } else if (root.kind === "glassSegments") {
            // Segmentos Cristal: bloques de vidrio con huecos y filo.
            const cols = [2, 3, 2];
            for (let c = 0; c < 3; ++c) {
                const x = 3.2 + c * 4.5;
                for (let s = 0; s < 3; ++s) {
                    if (s >= cols[c])
                        continue;
                    const y = 15.4 - s * 4.2 - 2.8;
                    ctx.globalAlpha = 0.45;
                    ctx.fillRect(x, y, 2.6, 2.4);
                    ctx.globalAlpha = 1;
                    ctx.strokeRect(x, y, 2.6, 2.4);
                    ctx.globalAlpha = 0.7;
                    ctx.beginPath();
                    ctx.moveTo(x + 0.6, y + 0.5);
                    ctx.lineTo(x + 2.0, y + 0.5);
                    ctx.stroke();
                    ctx.globalAlpha = 1;
                }
            }
        } else if (root.kind === "glassSwell") {
            // Oleaje Cristal: la ola rellena de cristal translúcido, con
            // doble filo (cresta y cáustica interior).
            ctx.beginPath();
            ctx.moveTo(2, 15.4);
            ctx.lineTo(2, 10.2);
            ctx.bezierCurveTo(4.6, 5.2, 6.8, 12.6, 9.2, 8.2);
            ctx.bezierCurveTo(11.6, 4.6, 13.6, 11.8, 16, 7.0);
            ctx.lineTo(16, 15.4);
            ctx.closePath();
            ctx.globalAlpha = 0.42;
            ctx.fill();
            ctx.globalAlpha = 1;
            ctx.stroke();
            ctx.globalAlpha = 0.65;
            ctx.beginPath();
            ctx.moveTo(2, 12.2);
            ctx.bezierCurveTo(4.8, 8.0, 6.8, 14.2, 9.3, 10.4);
            ctx.bezierCurveTo(11.6, 7.2, 13.6, 13.4, 16, 9.4);
            ctx.stroke();
            ctx.globalAlpha = 1;
        } else if (root.kind === "sparkles") {
            // Destellos: una estrella de cuatro puntas con dos motas.
            ctx.beginPath();
            ctx.moveTo(8, 2.6);
            ctx.lineTo(9.35, 7.4);
            ctx.lineTo(14.2, 8.75);
            ctx.lineTo(9.35, 10.1);
            ctx.lineTo(8, 14.9);
            ctx.lineTo(6.65, 10.1);
            ctx.lineTo(1.8, 8.75);
            ctx.lineTo(6.65, 7.4);
            ctx.closePath();
            ctx.fill();
            ctx.beginPath();
            ctx.arc(14.6, 13.2, 0.9, 0, Math.PI * 2);
            ctx.fill();
        } else if (root.kind === "led") {
            // LED: tres columnas de segmentos, encendidos de abajo arriba.
            const cols = [1, 3, 2];
            ctx.lineWidth = 2.1;
            for (let c = 0; c < 3; ++c) {
                const x = 4 + c * 5;
                for (let s = 0; s < 3; ++s) {
                    const y = 13.2 - s * 4.4;
                    ctx.beginPath();
                    ctx.moveTo(x, y);
                    ctx.lineTo(x, y - 2.2);
                    if (s < cols[c])
                        ctx.stroke();
                    else {
                        ctx.globalAlpha = 0.3;
                        ctx.stroke();
                        ctx.globalAlpha = 1;
                    }
                }
            }
        } else if (root.kind === "aurora") {
            // Aurora: dos cintas onduladas superpuestas.
            ctx.lineWidth = 1.9;
            ctx.beginPath();
            for (let i = 0; i <= 32; ++i) {
                const x = 2.4 + (i / 32) * 13.2;
                const y = 6.6 + Math.sin((i / 32) * Math.PI * 2.2) * 2.1;
                if (i === 0)
                    ctx.moveTo(x, y);
                else
                    ctx.lineTo(x, y);
            }
            ctx.stroke();
            ctx.beginPath();
            for (let i = 0; i <= 32; ++i) {
                const x = 2.4 + (i / 32) * 13.2;
                const y = 12.2 + Math.sin((i / 32) * Math.PI * 2.2 + 0.9) * 2.1;
                if (i === 0)
                    ctx.moveTo(x, y);
                else
                    ctx.lineTo(x, y);
            }
            ctx.stroke();
        } else if (root.kind === "embers") {
            // Brasas: puntos que ascienden, cada vez más pequeños.
            ctx.beginPath();
            ctx.arc(5.4, 13.2, 2.1, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(9.2, 9.2, 1.45, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(12.6, 5.4, 0.95, 0, Math.PI * 2);
            ctx.fill();
        } else if (root.kind === "rain") {
            // Lluvia digital: glifos verticales a distintas alturas.
            ctx.lineWidth = 1.8;
            const drops = [
                [4.2, 2.6, 4.0], [8.4, 5.0, 6.2], [12.6, 3.2, 4.8],
                [6.2, 12.2, 3.2], [10.8, 13.0, 3.0]
            ];
            for (let i = 0; i < drops.length; ++i) {
                const x = drops[i][0];
                const y = drops[i][1];
                const len = drops[i][2];
                ctx.beginPath();
                ctx.moveTo(x, y);
                ctx.lineTo(x, y + len);
                ctx.stroke();
            }
        } else if (root.kind === "scope") {
            // Osciloscopio: retícula tenue y trazo de onda.
            ctx.globalAlpha = 0.35;
            ctx.lineWidth = 1;
            ctx.beginPath();
            ctx.moveTo(3, 9);
            ctx.lineTo(15, 9);
            ctx.moveTo(9, 3);
            ctx.lineTo(9, 15);
            ctx.stroke();
            ctx.globalAlpha = 1;
            ctx.lineWidth = 1.8;
            ctx.beginPath();
            ctx.moveTo(2.2, 10.6);
            ctx.bezierCurveTo(4.4, 4.2, 6.8, 13.6, 9.0, 8.2);
            ctx.bezierCurveTo(11.2, 2.8, 13.4, 12.6, 15.8, 6.6);
            ctx.stroke();
        } else if (root.kind === "lava") {
            // Lava/Metaballs: tres burbujas que se funden.
            ctx.beginPath();
            ctx.arc(6.2, 11.2, 3.9, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(11.6, 9.2, 3.2, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.arc(9.4, 5.4, 2.1, 0, Math.PI * 2);
            ctx.fill();
            ctx.globalAlpha = 0.35;
            ctx.beginPath();
            ctx.arc(4.6, 15.0, 1.2, 0, Math.PI * 2);
            ctx.fill();
            ctx.globalAlpha = 1;
        } else if (root.kind === "retrowave") {
            // Retrowave: sol con bandas sobre horizonte y rejilla.
            ctx.lineWidth = 1.7;
            ctx.beginPath();
            ctx.arc(9, 8.4, 4.0, Math.PI, 0);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(5.2, 7.2);
            ctx.lineTo(12.8, 7.2);
            ctx.moveTo(5.6, 5.2);
            ctx.lineTo(12.4, 5.2);
            ctx.moveTo(2.2, 10.4);
            ctx.lineTo(15.8, 10.4);
            ctx.stroke();
            ctx.globalAlpha = 0.55;
            ctx.beginPath();
            ctx.moveTo(7.4, 10.4);
            ctx.lineTo(3.0, 15.4);
            ctx.moveTo(10.6, 10.4);
            ctx.lineTo(15.0, 15.4);
            ctx.moveTo(9, 10.4);
            ctx.lineTo(9, 15.4);
            ctx.moveTo(3.4, 12.4);
            ctx.lineTo(14.6, 12.4);
            ctx.stroke();
            ctx.globalAlpha = 1;
        } else if (root.kind === "bar") {
            // Barra: franja superior con sus puntos de estado.
            ctx.strokeRect(2.6, 3.4, 12.8, 4.6);
            ctx.beginPath();
            ctx.arc(5.4, 5.7, 1.1, 0, Math.PI * 2);
            ctx.arc(9, 5.7, 1.1, 0, Math.PI * 2);
            ctx.arc(12.6, 5.7, 1.1, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.moveTo(2.6, 13.8);
            ctx.lineTo(15.4, 13.8);
            ctx.stroke();
        } else if (root.kind === "dock") {
            // Dock: fila de apps y su línea base.
            ctx.beginPath();
            ctx.arc(4.6, 8.6, 1.7, 0, Math.PI * 2);
            ctx.arc(9, 8.6, 1.7, 0, Math.PI * 2);
            ctx.arc(13.4, 8.6, 1.7, 0, Math.PI * 2);
            ctx.fill();
            ctx.beginPath();
            ctx.moveTo(2.6, 13.4);
            ctx.lineTo(15.4, 13.4);
            ctx.stroke();
        } else if (root.kind === "apps") {
            // Menú de apps: cuadrícula de cuatro iconos.
            ctx.lineWidth = 1.6;
            ctx.strokeRect(2.6, 2.6, 5, 5);
            ctx.strokeRect(10.4, 2.6, 5, 5);
            ctx.strokeRect(2.6, 10.4, 5, 5);
            ctx.strokeRect(10.4, 10.4, 5, 5);
        } else if (root.kind === "battery") {
            ctx.strokeRect(2, 5.4, 12, 7.2);
            ctx.fillRect(4, 7.4, 5.6, 3.2);
            ctx.beginPath();
            ctx.moveTo(16.2, 7.8);
            ctx.lineTo(16.2, 10.2);
            ctx.stroke();
        } else if (root.kind === "power") {
            // Rayo.
            ctx.beginPath();
            ctx.moveTo(10.2, 2.4);
            ctx.lineTo(4.6, 10);
            ctx.lineTo(8.6, 10);
            ctx.lineTo(7.8, 15.6);
            ctx.lineTo(13.4, 8);
            ctx.lineTo(9.4, 8);
            ctx.closePath();
            ctx.stroke();
        } else if (root.kind === "lock") {
            ctx.strokeRect(3.6, 8, 10.8, 7.2);
            ctx.beginPath();
            ctx.moveTo(5.8, 8);
            ctx.lineTo(5.8, 6);
            ctx.arc(9, 6, 3.2, Math.PI, 0);
            ctx.lineTo(12.2, 8);
            ctx.stroke();
        } else if (root.kind === "off") {
            // Silencio: círculo tachado.
            ctx.beginPath();
            ctx.arc(9, 9, 6.2, 0, Math.PI * 2);
            ctx.stroke();
            ctx.beginPath();
            ctx.moveTo(4.9, 4.9);
            ctx.lineTo(13.1, 13.1);
            ctx.stroke();
        } else {
            ctx.strokeRect(2.5, 2.5, 13, 13);
        }

        ctx.restore();
    }
}
