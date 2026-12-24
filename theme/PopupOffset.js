.pragma library

// Corrimiento que hay que sumar al ancla de un PopupWindow.
//
// El ancla va en coordenadas de la ventana, pero Quickshell 0.3.2 la escala
// desde el origen del monitor (QHighDpi::toNativePixels en
// src/wayland/popupanchor.cpp): manda (ancla - origen) * escala + origen en
// vez de ancla * escala. Con la shell al 100 %, o en el monitor que empieza en
// 0, da lo mismo; en los demás el globo salía lejos de su icono. Esto lo
// compensa. Si Quickshell pasa a usar toNativeLocalPosition, sobra.

function shift(origin, scale) {
    if (!(scale > 0))
        return 0;
    return origin - origin / scale;
}
