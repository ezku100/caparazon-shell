pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

/*
  Sampler compartido del espectro: arranca caparazon-spectrumfeed con el
  primer cliente y lo detiene al salir el último.
*/
Item {
    id: root

    visible: false

    property int clients: 0

    function acquire() {
        root.clients += 1;
        if (root.clients === 1 && !feed.running) {
            // Si un pkill anterior sigue en marcha, esperar a que termine
            // evita lanzar un sampler que moriría recién nacido; el timer de
            // rearme lo arranca en cuanto stopProcess salga.
            if (stopProcess.running)
                rearmTimer.restart();
            else
                feed.running = true;
        }
    }

    function release() {
        if (root.clients <= 0)
            return;
        root.clients -= 1;
        if (root.clients === 0 && !stopProcess.running)
            stopProcess.running = true;
    }

    // Arranca el sampler de cava.
    Process {
        id: feed
        command: [
            "caparazon-spectrumfeed",
            Quickshell.env("HOME") + "/.cache/caparazon"
        ]

        // Si el sampler se cae mientras hay clientes (por ejemplo al
        // cruzarse el pkill de una recarga de la shell con el proceso
        // nuevo), se relanza solo: así los visualizadores no se congelan.
        onExited: {
            if (root.clients > 0 && !rearmTimer.running)
                rearmTimer.restart();
        }
    }

    // Para el sampler. El patrón con corchetes no coincide con el propio
    // pkill, así que no se mata a sí mismo.
    Process {
        id: stopProcess
        command: ["pkill", "-f", "caparazon-spectrumfeed"]
        onExited: {
            // Si alguien pidió el sampler mientras se estaba deteniendo, se
            // vuelve a levantar tras dejar que el pkill termine de matar al
            // anterior: el disparo pudo alcanzarlo recién nacido.
            if (root.clients > 0)
                rearmTimer.restart();
        }
    }

    // Espera a que el pkill termine antes de relanzar el sampler pedido
    // durante la parada, y evita bucles si ya había otro sampler vivo.
    Timer {
        id: rearmTimer
        interval: 80
        repeat: false
        onTriggered: {
            if (root.clients > 0 && !feed.running) {
                if (stopProcess.running)
                    rearmTimer.restart();
                else
                    feed.running = true;
            }
        }
    }

    Component.onDestruction: {
        if (root.clients > 0) {
            root.clients = 0;
            stopProcess.running = true;
        }
    }
}
