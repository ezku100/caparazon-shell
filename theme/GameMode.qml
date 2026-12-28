pragma Singleton
import QtQuick

/*
  Modo Gaming: apaga los efectos de la shell que consumen GPU, CPU y
  RAM mientras se juega, y los restaura al salir.

  Se activa solo cuando hay una ventana en pantalla completa (en KDE lo
  reporta el puente de KWin vía caparazon-wm) o a mano desde el botón
  de Configs rápidas. Con el modo activo:
  - los visualizadores de audio se detienen (sampler incluido),
  - los shaders Liquid Glass / Cómic / Anime dejan de pintarse y las
    superficies caen a relleno plano,
  - las sombras con MultiEffect no se instancian,
  - las animaciones de la shell duran 0.
  Nada se guarda: al salir de pantalla completa todo vuelve solo.
*/
QtObject {
    id: root

    // Activación manual desde Configs rápidas.
    property bool manual: false
    // Hay una ventana en pantalla completa (lo alimenta
    // ActiveWindowService desde caparazon-wm).
    property bool fullscreen: false

    readonly property bool active: root.manual || root.fullscreen

    function toggleManual() {
        root.manual = !root.manual;
    }
}
