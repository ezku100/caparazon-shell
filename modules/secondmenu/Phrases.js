// Frase del día para la tarjeta del héroe.
//
// Cada entrada lleva la serie, la cita, el personaje y la referencia. Hay 48
// frases: se barajan en ciclos de 48 días para que no se repita ninguna hasta
// agotar el mazo. El orden es pseudoaleatorio pero estable durante todo el
// día y entre recargas (la semilla depende sólo del número de ciclo), así que
// no hace falta red ni guardar estado extra.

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
    },
    {
        series: "Code Geass",
        quote: "El mundo no cambiará solo con palabras bonitas",
        character: "Lelouch vi Britannia",
        reference: "Code Geass – Zero Requiem y frases memorables"
    },
    {
        series: "Code Geass",
        quote: "Si el rey no se mueve, sus súbditos no lo seguirán",
        character: "Lelouch vi Britannia",
        reference: "Episodio 1 – The Day a New Demon Was Born"
    },
    {
        series: "Code Geass",
        quote: "Para derrotar al mal, debo convertirme en un mal aún mayor",
        character: "Lelouch vi Britannia",
        reference: "Lelouch – recopilación de citas"
    },
    {
        series: "Naruto",
        quote: "Nunca me retracto de mis palabras. ¡Ese es mi camino ninja!",
        character: "Naruto Uzumaki",
        reference: "Naruto Official – Chūnin Exams"
    },
    {
        series: "Naruto",
        quote: "Aunque fracase, seguiré intentándolo",
        character: "Rock Lee",
        reference: "Naruto – Wikiquote"
    },
    {
        series: "Naruto",
        quote: "Incluso cuando fracasabas, siempre fuiste un orgulloso fracasado ante mis ojos",
        character: "Hinata Hyūga",
        reference: "ComicBook – La frase de Hinata"
    },
    {
        series: "Naruto",
        quote: "No permitiré que nadie lastime a mis amigos",
        character: "Naruto Uzumaki",
        reference: "Naruto – diálogo del episodio"
    },
    {
        series: "Naruto",
        quote: "Los que tenemos que esforzarnos debemos entrenar todos los días",
        character: "Rock Lee",
        reference: "Naruto – Wikiquote, examen Chūnin"
    },
    {
        series: "Anohana",
        quote: "Todos han cambiado... No, quien más ha cambiado soy yo",
        character: "Jinta Yadomi",
        reference: "Anohana – Great Quotes in Japanese"
    },
    {
        series: "Anohana",
        quote: "Jintan, me gusta más cuando sonríes",
        character: "Meiko Honma (Menma)",
        reference: "Diálogo de Menma y Jintan"
    },
    {
        series: "Anohana",
        quote: "La que debería avergonzarse soy yo",
        character: "Naruko Anjō (Anaru)",
        reference: "Anohana – frases de Anaru"
    },
    {
        series: "Golden Time",
        quote: "Puede que no sea confiable, pero estoy aquí. Siempre estaré a tu lado",
        character: "Banri Tada",
        reference: "Golden Time – Animechan"
    },
    {
        series: "Golden Time",
        quote: "Cuando pierdes la oportunidad de decir algo, las palabras se vuelven cada vez más tóxicas",
        character: "Linda (Nana Hayashida)",
        reference: "Golden Time – frases románticas"
    },
    {
        series: "Golden Time",
        quote: "Este es el único lugar donde realmente puedo ser yo misma",
        character: "Kōko Kaga",
        reference: "Golden Time – episodio 19"
    },
    {
        series: "Toradora!",
        quote: "No importa cuánto tenga que esperar, si puedo estar contigo, esperaré para siempre",
        character: "Taiga Aisaka",
        reference: "Toradora – Animechan"
    },
    {
        series: "Toradora!",
        quote: "Las pequeñas cosas que parecen no importar son las que más cuentan",
        character: "Minori Kushieda",
        reference: "Frases de Minori – Anime Rankers"
    },
    {
        series: "Toradora!",
        quote: "Si ya has levantado el pie para avanzar, solo te queda dar ese paso",
        character: "Sumire Kanō",
        reference: "Toradora – 15 mejores frases"
    },
    {
        series: "Clockwork Planet",
        quote: "Aunque sea difícil, tengo que arreglarlo",
        character: "Naoto Miura",
        reference: "Clockwork Planet – transcripción de episodios"
    },
    {
        series: "Clockwork Planet",
        quote: "Estaré a tu lado y te serviré en todo lo que necesites",
        character: "RyuZU",
        reference: "Clockwork Planet – subtítulos del anime"
    },
    {
        series: "Clannad",
        quote: "Si tienes ganas de llorar, no contengas tus lágrimas",
        character: "Tomoya Okazaki",
        reference: "Clannad – 25 Iconic Quotes"
    },
    {
        series: "Clannad",
        quote: "Conocerte fue lo mejor que me ha pasado",
        character: "Nagisa Furukawa",
        reference: "Clannad – frases de Nagisa"
    },
    {
        series: "Clannad",
        quote: "El mundo es hermoso. Incluso si estás lleno de lágrimas y tristeza, abre los ojos",
        character: "Padres de Kotomi Ichinose",
        reference: "Clannad – frases y episodios"
    },
    {
        series: "Fairy Tail",
        quote: "No debes morir por tus amigos. Debes vivir por ellos",
        character: "Natsu Dragneel",
        reference: "Fairy Tail – episodio 41, Home"
    },
    {
        series: "Fairy Tail",
        quote: "Nadie puede tenerlo todo. Por eso debes valorar lo que tienes",
        character: "Natsu Dragneel",
        reference: "Fairy Tail – Dearest Friends"
    },
    {
        series: "Fairy Tail",
        quote: "No hay nada más importante para mí que mis amigos y mi gremio",
        character: "Lucy Heartfilia",
        reference: "Fairy Tail – Tartaros Chapter"
    },
    {
        series: "Shigatsu wa Kimi no Uso",
        quote: "No es que no puedas tocar, simplemente no tocas",
        character: "Kaori Miyazono",
        reference: "Your Lie in April – IMDb Quotes"
    },
    {
        series: "Shigatsu wa Kimi no Uso",
        quote: "La música habla más fuerte que las palabras",
        character: "Kōsei Arima",
        reference: "Your Lie in April – Animechan"
    },
    {
        series: "Shigatsu wa Kimi no Uso",
        quote: "La primavera está por llegar. La estación en la que te conocí está llegando",
        character: "Kōsei Arima",
        reference: "Your Lie in April – recopilación de frases"
    },
    {
        series: "Kiznaiver",
        quote: "Todos quieren dejar sus cicatrices en alguien más",
        character: "Noriko Sonozaki",
        reference: "Kiznaiver – transcripción de diálogo"
    },
    {
        series: "Kiznaiver",
        quote: "También quieren conectar con alguien más",
        character: "Noriko Sonozaki",
        reference: "Kiznaiver – transcripción de diálogo"
    },
    {
        series: "Plastic Memories",
        quote: "Tengo miedo. No quiero estar sola",
        character: "Isla",
        reference: "Plastic Memories – análisis del episodio 12 y diálogo original"
    },
    {
        series: "Plastic Memories",
        quote: "Estoy aquí. Estoy a tu lado",
        character: "Tsukasa Mizugaki",
        reference: "Plastic Memories – diálogo del episodio 12"
    }
];

var cachedCycle = null;
var cachedOrder = null;

// Generador xorshift32: determinista para una semilla y sin dependencias.
function makeRandom(seed) {
    var state = (seed >>> 0) || 0x9E3779B9;
    return function() {
        state ^= state << 13;
        state ^= state >>> 17;
        state ^= state << 5;
        return (state >>> 0) / 4294967296;
    };
}

function rawOrder(cycle) {
    var count = PHRASES.length;
    var order = [];
    for (var i = 0; i < count; i++)
        order.push(i);
    var rand = makeRandom((cycle + 1) * 2654435761);
    for (var j = count - 1; j > 0; j--) {
        var k = Math.floor(rand() * (j + 1));
        var tmp = order[j];
        order[j] = order[k];
        order[k] = tmp;
    }
    return order;
}

function orderForCycle(cycle) {
    if (cachedCycle === cycle && cachedOrder)
        return cachedOrder;
    var order = rawOrder(cycle);
    var count = order.length;
    // Si la última frase del ciclo anterior coincide con la primera de este,
    // se cambia por otra para no repetir en días consecutivos.
    if (count > 1) {
        var prevOrder = rawOrder(cycle - 1);
        if (order[0] === prevOrder[count - 1]) {
            var swapIndex = 1 + Math.floor(makeRandom(cycle + 7919)()
                * (count - 1));
            var tmp = order[0];
            order[0] = order[swapIndex];
            order[swapIndex] = tmp;
        }
    }
    cachedCycle = cycle;
    cachedOrder = order;
    return order;
}

// Día absoluto en hora local, estable ante cambios de zona horaria y DST.
function dayNumber(date) {
    if (!(date instanceof Date) || isNaN(date.getTime()))
        return 0;
    var start = Date.UTC(1970, 0, 1);
    var current = Date.UTC(
        date.getFullYear(), date.getMonth(), date.getDate());
    return Math.round((current - start) / 86400000);
}

function phraseFor(date) {
    var count = PHRASES.length;
    var day = dayNumber(date);
    var cycle = Math.floor(day / count);
    var position = day - cycle * count;
    return PHRASES[orderForCycle(cycle)[position]];
}
