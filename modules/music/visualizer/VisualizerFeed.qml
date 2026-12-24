import Quickshell
import Quickshell.Io
import QtQuick
import "../../../theme"
import "lib/spectrum.js" as SpectrumMath

/*
  Lectura del sampler compartido caparazon-spectrumfeed: niveles 0..1 y, para
  el estilo line, la forma de onda de wave.json.
*/
Item {
    id: root

    property bool active: false
    // El estilo `line` necesita la forma de onda real del monitor; se pide
    // sólo para ese estilo y el backend Go la publica en wave.json.
    property bool wantWaveform: false
    property var levels: []
    property real peak: 0
    property bool sourceSounding: false
    property bool holdingFeed: false
    property var waveSamples: []
    property bool waveSounding: false
    property bool waveReady: false

    function syncFeed() {
        if (root.active && !root.holdingFeed) {
            root.holdingFeed = true;
            SpectrumFeed.acquire();
        } else if (!root.active && root.holdingFeed) {
            root.holdingFeed = false;
            SpectrumFeed.release();
        }
    }

    function clearWave() {
        root.waveSamples = [];
        root.waveSounding = false;
        root.waveReady = false;
    }

    onActiveChanged: {
        root.syncFeed();
        if (!root.active) {
            root.levels = [];
            root.peak = 0;
            root.sourceSounding = false;
            root.clearWave();
        }
    }

    onWantWaveformChanged: if (!root.wantWaveform) root.clearWave()

    Component.onCompleted: root.syncFeed()

    Component.onDestruction: {
        if (root.holdingFeed) {
            root.holdingFeed = false;
            SpectrumFeed.release();
        }
    }

    // La lista es `list<int>` por la misma razón que en Spectrum.qml: con
    // `var`, el JsonAdapter entrega una QVariantList y Quickshell 0.3.2
    // revienta al convertirla a JavaScript en cada recarga.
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

    // Captura de forma de onda del backend Go, sólo viva mientras el estilo
    // `line` la pide. Usa el mismo binario que el sampler (modo --wave).
    Process {
        id: waveFeed
        running: root.active && root.wantWaveform
        command: [
            "caparazon-spectrumfeed", "--wave",
            Quickshell.env("HOME") + "/.cache/caparazon"
        ]
    }

    FileView {
        id: waveFile
        preload: false
        blockAllReads: true
        blockWrites: true
        Component.onCompleted: data()
        path: Quickshell.env("HOME") + "/.cache/caparazon/wave.json"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: waveAdapter
            property real ts: 0
            property list<real> samples: []
            property bool silent: true
        }
    }

    // A 30 fps, como publica el sampler. Motion suaviza a su propio ritmo
    // (30/45/60) sobre estos niveles, así que no se pierde resolución.
    Timer {
        running: root.active
        interval: 33
        repeat: true
        onTriggered: {
            var frame = SpectrumMath.levelsFromBytes(wavesAdapter.spec)
                || { levels: [], peak: 0 };
            var peak = Number(frame.peak);
            if (!isFinite(peak))
                peak = 0;
            root.levels = frame.levels || [];
            root.peak = peak;
            root.sourceSounding = frame.peak > 0.02;

            if (!root.active || !root.wantWaveform) {
                root.clearWave();
            } else {
                var raw = waveAdapter.samples;
                var count = (raw && typeof raw.length === "number")
                    ? raw.length : 0;
                var stamp = Number(waveAdapter.ts);
                var fresh = isFinite(stamp)
                    && Math.abs(Date.now() / 1000 - stamp) < 1.0;
                if (fresh && count >= 2) {
                    var samples = new Array(count);
                    for (var i = 0; i < count; i++) {
                        var value = Number(raw[i]);
                        samples[i] = isFinite(value)
                            ? Math.max(-1, Math.min(1, value)) : 0;
                    }
                    root.waveSamples = samples;
                    root.waveSounding = waveAdapter.silent !== true;
                    root.waveReady = true;
                } else {
                    root.clearWave();
                }
            }
        }
    }
}
