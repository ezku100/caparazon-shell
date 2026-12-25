import Quickshell
import Quickshell.Io
import QtQuick
import "../../theme"
import "SpectrumMath.js" as SpectrumMath

/*
  Fuente compartida de niveles para los visualizadores de fondo.

  Lee waves.json (lo publica spectrumfeed.py a ~30 fps), suaviza los
  valores con SpectrumMath y los expone en `levels`. Los visualizadores
  ambientales (Oleaje, Segmentos, LED, Aurora, Brasas y Destellos) la
  instancian para no duplicar
  el FileView ni el ciclo de vida del sampler. El cliente pide el sampler
  al singleton SpectrumFeed al activarse y lo suelta al desactivarse.
*/
Item {
    id: root

    // Activo: el sampler sólo corre mientras haya al menos un cliente.
    property bool active: false
    // Hay reproducción: si no, los niveles decaen a cero.
    property bool playing: false
    // Bandas suavizadas a exponer (el sampler publica 128).
    property int bars: 64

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
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: wavesAdapter
            property list<int> spec: []
        }
    }

    // A 30 fps, como publica el sampler.
    Timer {
        running: root.active
        interval: 33
        repeat: true
        onTriggered: {
            root.levels = SpectrumMath.nextLevels(
                wavesAdapter.spec, root.levels, root.playing,
                root.bars, SpectrumMath.ATTACK, SpectrumMath.RELEASE)
        }
    }
}
