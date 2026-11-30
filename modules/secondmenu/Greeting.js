// Saludo en japonés de la tarjeta del usuario.
//
// Cambia con la hora: por la mañana, por la tarde y por la noche. Vive en
// JavaScript para poder comprobarlo con node, como la rejilla del calendario.

function greeting(hour) {
    const value = Number(hour);
    if (!isFinite(value))
        return "こんにちは";
    const current = Math.floor(value);
    if (current >= 5 && current < 12)
        return "おはようございます";
    if (current >= 12 && current < 18)
        return "こんにちは";
    return "こんばんは";
}
