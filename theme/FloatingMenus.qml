pragma Singleton
import QtQuick

// Exclusión mutua de menús flotantes de dock y barra dock: apps,
// discos, descargas, papelera, desbordamiento, música y bandeja.
// Abrir cualquiera cierra el que estuviera abierto; sin esto, el menú
// de los botoncitos extra convivía con el contextual de apps.
QtObject {
    id: root

    property var active: null

    function activate(menu) {
        if (!menu)
            return;
        if (root.active && root.active !== menu) {
            const top = typeof root.active.topMenu === "function"
                ? root.active.topMenu()
                : root.active;
            if (top !== menu && typeof top.close === "function")
                top.close();
        }
        root.active = menu;
    }

    function deactivate(menu) {
        if (root.active === menu)
            root.active = null;
    }

    function closeActive() {
        if (root.active && typeof root.active.close === "function")
            root.active.close();
    }
}
