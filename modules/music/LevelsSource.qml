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
    property int interval: 50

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
        } else if (!root.active && root.holdingFeed) {
            root.holdingFeed = false;
            SpectrumFeed.release();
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
    FileView {
        id: waves
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: Quickshell.env("HOME") + "/.cache/caparazon/waves.json"
        watchChanges: false
        printErrors: false

        JsonAdapter {
            id: wavesAdapter
            property list<int> spec: []
        }
    }

    // Una lectura por tick: el tick recarga él mismo waves.json, así que
    // no hace falta (y sobra el coste) un vigilante inotify recargando a
    // 30 fps por cada instancia. Los ambientales pintan a 20 fps: para una
    // ola o un campo de estrellas de fondo es de sobra y el resto de la
    // shell lo agradece. El Timer se pausa si la ventana no se ve.
    Timer {
        running: root.active && root.visible && !GameMode.active
        interval: root.interval
        repeat: true
        onTriggered: {
            waves.reload();
            const next = SpectrumMath.nextLevels(
                wavesAdapter.spec, root.levels, root.playing,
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
