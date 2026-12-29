.pragma library

// Cambio rápido entre los estilos de color de la shell.
//
// Hay nueve estilos (material, oled, perla, ghost, mamba negra, liquid
// glass, cómic y sus variantes mamba) y el modo
// día/noche puede tenerlos todos disponibles o sólo algunos. Al tocar el
// tile de estilo se pasa al siguiente disponible, empezando por el actual.
//
// La lógica vive aquí y no dentro del QML para poder comprobarla con node.



// El estilo siguiente al actual, dentro de la lista de disponibles.
function next(current, available) {
    const list = available || [];
    if (list.length === 0)
        return "";

    const index = list.indexOf(current);
    if (index === -1)
        return list[0];

    return list[(index + 1) % list.length];
}

// El nombre que se le pone al estilo en la interfaz.
function label(key) {
    const names = {
        material: "Material",
        oled: "OLED",
        perla: "Perla",
        ghost: "Ghost",
        "mamba-negra": "Mamba Negra",
        "liquid-glass": "Liquid Glass",
        comic: "Cómic",
        "vidrio-mamba": "Vidrio Mamba",
        "tinta-mamba": "Tinta Mamba",
        "cristal-anime": "Cristal Anime",
        "mamba-anime": "Mamba Anime",
        neon: "Neón",
        pixel: "Pixel 8 Bits",
        "pixel-mamba": "Pixel Mamba",
        acuarela: "Tinta Acuarela",
        "acuarela-mamba": "Acuarela Mamba",
        crt: "Terminal CRT",
        tela: "Tela",
        "tela-mamba": "Tela Mamba",
        nebula: "Nebulosa",
        "nebula-mamba": "Nebulosa Mamba",
        nevada: "Nevada",
        "nevada-mamba": "Nevada Mamba",
    };
    const value = String(key || "");
    return names[value] !== undefined ? names[value] : value;
}
