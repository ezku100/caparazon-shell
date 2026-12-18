// Frase del día para la tarjeta del héroe.
//
// Cada entrada lleva la serie, sus temas, la cita, el personaje y la
// referencia. La frase rota a diario de forma determinista: no hace falta red
// ni estado extra y es fácil de comprobar con node.

var PHRASES = [
    {
        series: "Fairy Tail",
        quote: "No tienes que conocer el mañana. ¡Por eso podemos darlo todo hoy!",
        character: "Natsu Dragneel",
        reference: "Fairy Tail: Anime Quotes on Love, Courage, and Friendship"
    },
    {
        series: "Fairy Tail",
        quote: "No necesitas una razón para llorar. Solo necesitas sentir el calor que llevas en el pecho",
        character: "Lucy Heartfilia",
        reference: "Best Fairy Tail Quotes Ever"
    },
    {
        series: "Fairy Tail",
        quote: "El miedo no es malo. Si conoces tus debilidades, puedes volverte más fuerte y también más amable",
        character: "Gildarts Clive",
        reference: "Gildarts Clive – Fairy Tail Wiki"
    },
    {
        series: "Fairy Tail",
        quote: "¡Estar vivo es una señal de fortaleza!",
        character: "Erza Scarlet",
        reference: "Erza Scarlet – Fairy Tail Wiki"
    },
    {
        series: "Shigatsu wa Kimi no Uso",
        quote: "Aunque estés triste, herido o vacío, tienes que seguir tocando",
        character: "Kaori Miyazono",
        reference: "Episodio 3 – Inside Spring"
    },
    {
        series: "Shigatsu wa Kimi no Uso",
        quote: "Gracias por existir",
        character: "Kōsei Arima",
        reference: "Episodio 6 – On the Way Home"
    },
    {
        series: "Shigatsu wa Kimi no Uso",
        quote: "Desde el momento en que conocemos a alguien, ninguno de nosotros vuelve a estar solo",
        character: "Kōsei Arima",
        reference: "Episodio 22 – Spring Wind, guion"
    },
    {
        series: "Shigatsu wa Kimi no Uso",
        quote: "¿Pude vivir dentro de tu corazón?",
        character: "Kaori Miyazono",
        reference: "Your Lie in April – carta de Kaori"
    },
    {
        series: "Kiznaiver",
        quote: "Todos queremos conectar con alguien",
        character: "Noriko Sonozaki",
        reference: "Noriko Sonozaki – Kiznaiver Wiki"
    },
    {
        series: "Kiznaiver",
        quote: "Todos queremos ser especiales para alguien",
        character: "Noriko Sonozaki",
        reference: "The Best Kiznaiver Quotes – Ranker"
    },
    {
        series: "Kiznaiver",
        quote: "Si tan solo nuestros ojos pudieran ver las almas, ¡qué diferentes serían nuestros ideales de belleza!",
        character: "Noriko Sonozaki",
        reference: "The Best Kiznaiver Quotes – Ranker"
    },
    {
        series: "Kiznaiver",
        quote: "Creo que estás bien tal y como eres",
        character: "Katsuhira Agata",
        reference: "The Best Kiznaiver Quotes – Ranker"
    },
    {
        series: "Plastic Memories",
        quote: "Tener recuerdos felices y hermosos no siempre te salvará",
        character: "Isla",
        reference: "Isla – Plastic Memories Wiki"
    },
    {
        series: "Plastic Memories",
        quote: "Nada hace más feliz a alguien que estar con la persona que ama",
        character: "Isla",
        reference: "Plastic Memories – recopilación de frases"
    },
    {
        series: "Plastic Memories",
        quote: "Es difícil olvidar a alguien que te dio tanto que recordar",
        character: "Tsukasa Mizugaki",
        reference: "Plastic Memories – recopilación de frases"
    },
    {
        series: "Plastic Memories",
        quote: "Espero que algún día vuelvas a reunirte con la persona que tanto aprecias",
        character: "Isla",
        reference: "Plastic Memories – episodio 12"
    }
];

// Día del año en UTC: estable ante cambios de zona horaria y reproducible.
function dayOfYear(date) {
    if (!(date instanceof Date) || isNaN(date.getTime()))
        return 0;
    const start = Date.UTC(date.getFullYear(), 0, 0);
    const current = Date.UTC(
        date.getFullYear(), date.getMonth(), date.getDate());
    return Math.floor((current - start) / 86400000);
}

function phraseFor(date) {
    const index = ((dayOfYear(date) % PHRASES.length) + PHRASES.length)
        % PHRASES.length;
    return PHRASES[index];
}
