import Quickshell
import Quickshell.Io
import QtQuick
import "../../theme"
import "SpectrumMath.js" as SpectrumMath

/*
  Fuente compartida de niveles para los visualizadores de fondo.

  Lee waves.json (lo publica spectrumfeed.py a ~30 fps), suaviza los
  valores con SpectrumMath y los expone en `levels`. Los visualizadores
  ambientales la instancian para no duplicar el FileView ni el ciclo de
  vida del sampler. El cliente pide el sampler al singleton SpectrumFeed
  al activarse y lo suelta al desactivarse.

  Mejoras comunes: `gain` (sensibilidad/ganancia), `attack` y `release`
  (envolventes) y el Timer se pausa cuando el item no está visible.
*/
Item {
    id: root

    // Activo: el sampler sólo corre mientras haya al menos un cliente.
    property bool active: false
    // Hay reproducción: si no, los niveles decaen a cero.
    property bool playing: false
    // Bandas suavizadas a exponer (el sampler publica 128).
    property int bars: 64
    // Sensibilidad (ganancia) y envolventes de subida/caída.
    property real gain: 1.0
    property real attack: SpectrumMath.ATTACK
    property real release: SpectrumMath.RELEASE
    property int interval: 42

    property list<real> levels: []

    // Hay actividad si alguna banda está por encima del suelo. En silencio
    // los niveles caen a cero y los visualizadores se apagan solos.
    readonly property bool hasActivity: {
        for (let i = 0; i < root.levels.length; ++i) {
            if (root.levels[i] > 0.01)
                return true;
        }
        return false;
    }

    property bool holdingFeed: false

    function syncFeed() {
        if (root.active && !root.holdingFeed) {
            root.holdingFeed = true;
            SpectrumFeed.acquire();
            SharedLevels.acquire();
        } else if (!root.active && root.holdingFeed) {
            root.holdingFeed = false;
            SpectrumFeed.release();
            SharedLevels.release();
        }
    }

    onActiveChanged: {
        root.syncFeed();
        if (!root.active)
            root.levels = [];
    }

    Component.onCompleted: root.syncFeed()

    Component.onDestruction: {
        if (root.holdingFeed) {
            root.holdingFeed = false;
            SpectrumFeed.release();
        }
    }

    // Los bytes que publica el sampler. `list<int>` y no `var`: con `var`
    // el JsonAdapter entrega una QVariantList y al convertirla a JavaScript
    // Quickshell 0.3.2 revienta al recargar la shell.
    // El bucle sólo corre mientras hay música reproducándose. Sin música no
    // hay nada que muestrear: dejarlo corriendo encadenaba SharedLevels →
    // levelsChanged → tick() del visualizador y repintaba la escena a 24 fps
    // en silencio. Todos los visualizadores ya exponen `playing`, así que
    // apagarlo aquí duerme toda la cadena (el visualizador va oculto de
    // todas formas porque su opacidad depende de `playing`).
    Timer {
        running: root.active && root.visible && root.playing && !GameMode.active
        interval: root.interval
        repeat: true
        onTriggered: {
            const next = SpectrumMath.nextLevels(
                SharedLevels.spec, root.levels, root.playing,
                root.bars, root.attack, root.release);
            const gain = Number(root.gain);
            if (isFinite(gain) && gain !== 1.0) {
                for (let i = 0; i < next.length; ++i)
                    next[i] = Math.min(1, Math.max(0, next[i] * gain));
            }
            root.levels = next;
        }
    }
}
