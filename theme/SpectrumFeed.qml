pragma Singleton
import Quickshell
import Quickshell.Io
import QtQuick

/*
  Sampler compartido del espectro de audio.

  Varios componentes pueden necesitar waves.json a la vez: el modo compacto
  de Música, las ondas de Ajustes rápidos y el visualizador de fondo. El
  sampler (modules/music/spectrumfeed.py) se arranca con el primer cliente y
  se detiene cuando se va el último, así ninguno mata el trabajo de otro.
*/
Item {
    id: root

    visible: false

    property int clients: 0

    function acquire() {
        root.clients += 1;
        if (root.clients === 1 && !feed.running && !GameMode.active)
            feed.running = true;
    }

    // Modo Gaming: el sampler se detiene aunque haya clientes, y vuelve
    // solo al salir si alguien lo sigue necesitando.
    Connections {
        target: GameMode
        function onActiveChanged() {
            if (GameMode.active) {
                if (!stopProcess.running)
                    stopProcess.running = true;
            } else if (root.clients > 0 && !feed.running) {
                rearmTimer.restart();
            }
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
            "python3",
            Quickshell.shellPath("modules/music/spectrumfeed.py"),
            Quickshell.env("HOME") + "/.cache/caparazon"
        ]

        // Si el sampler se cae mientras hay clientes (por ejemplo al
        // cruzarse el pkill de una recarga de la shell con el proceso
        // nuevo), se relanza solo: así los visualizadores no se congelan.
        onExited: {
            if (root.clients > 0 && !GameMode.active && !rearmTimer.running)
                rearmTimer.restart();
        }
    }

    // Para el sampler. El patrón con corchetes no coincide con el propio
    // pkill, así que no se mata a sí mismo.
    Process {
        id: stopProcess
        command: ["pkill", "-f", "spectrumfeed[.]py"]
        onExited: {
            // Si alguien pidió el sampler mientras se estaba deteniendo, se
            // vuelve a levantar tras dejar que el pkill termine de matar al
            // anterior: el disparo pudo alcanzarlo recién nacido.
            if (root.clients > 0 && !GameMode.active)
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
            if (root.clients > 0 && !GameMode.active && !feed.running)
                feed.running = true;
        }
    }

    Component.onDestruction: {
        if (root.clients > 0) {
            root.clients = 0;
            stopProcess.running = true;
        }
    }
}
