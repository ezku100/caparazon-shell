// Calculadora del buscador tipo spotlight del menú central.
//
// Evalúa expresiones aritméticas sin usar eval(): sólo números, paréntesis
// y las operaciones habituales (+, -, *, /, ^ y % como porcentaje). Si la
// expresión no es válida devuelve { ok: false, error } en vez de lanzar.

function formatNumber(value) {
    if (!isFinite(value))
        return "";
    if (Math.abs(value - Math.round(value)) < 1e-10)
        return String(Math.round(value));
    return String(parseFloat(value.toPrecision(12)));
}

function Parser(text) {
    this.text = text;
    this.pos = 0;
}

Parser.prototype.skipSpaces = function() {
    while (this.pos < this.text.length
            && /\s/.test(this.text.charAt(this.pos)))
        this.pos += 1;
};

Parser.prototype.peek = function() {
    this.skipSpaces();
    return this.text.charAt(this.pos);
};

Parser.prototype.parseExpression = function() {
    var value = this.parseTerm();
    while (true) {
        var ch = this.peek();
        if (ch === "+" || ch === "-") {
            this.pos += 1;
            var right = this.parseTerm();
            value = ch === "+" ? value + right : value - right;
        } else {
            break;
        }
    }
    return value;
};

Parser.prototype.parseTerm = function() {
    var value = this.parsePower();
    while (true) {
        var ch = this.peek();
        if (ch === "*" || ch === "/") {
            this.pos += 1;
            var right = this.parsePower();
            if (ch === "/" && right === 0)
                throw new Error("No se puede dividir entre 0");
            value = ch === "*" ? value * right : value / right;
        } else {
            break;
        }
    }
    return value;
};

Parser.prototype.parsePower = function() {
    var value = this.parseUnary();
    if (this.peek() === "^") {
        this.pos += 1;
        var exponent = this.parsePower();
        value = Math.pow(value, exponent);
    }
    return value;
};

Parser.prototype.parseUnary = function() {
    var ch = this.peek();
    if (ch === "+") {
        this.pos += 1;
        return this.parseUnary();
    }
    if (ch === "-") {
        this.pos += 1;
        return -this.parseUnary();
    }
    return this.parsePostfix();
};

Parser.prototype.parsePostfix = function() {
    var value = this.parsePrimary();
    while (this.peek() === "%") {
        this.pos += 1;
        value = value / 100;
    }
    return value;
};

Parser.prototype.parsePrimary = function() {
    this.skipSpaces();
    var ch = this.text.charAt(this.pos);
    if (ch === "(") {
        this.pos += 1;
        var value = this.parseExpression();
        if (this.peek() !== ")")
            throw new Error("Falta cerrar un paréntesis");
        this.pos += 1;
        return value;
    }

    var start = this.pos;
    while (this.pos < this.text.length
            && /[0-9.]/.test(this.text.charAt(this.pos)))
        this.pos += 1;
    if (start === this.pos)
        throw new Error("Expresión no válida");
    var raw = this.text.slice(start, this.pos);
    if ((raw.match(/\./g) || []).length > 1)
        throw new Error("Número no válido");
    var number = Number(raw);
    if (!isFinite(number))
        throw new Error("Número no válido");
    return number;
};

function compute(expression) {
    var normalized = String(expression || "")
        .replace(/×/g, "*")
        .replace(/÷/g, "/")
        .replace(/−/g, "-")
        .replace(/,/g, ".")
        .trim();
    if (normalized.length === 0)
        return { ok: false, error: "Escribe una operación" };

    try {
        var parser = new Parser(normalized);
        var value = parser.parseExpression();
        parser.skipSpaces();
        if (parser.pos < normalized.length)
            throw new Error("Expresión no válida");
        if (!isFinite(value))
            throw new Error("Resultado fuera de rango");
        return { ok: true, value: value, text: formatNumber(value) };
    } catch (error) {
        return { ok: false, error: error.message || "Expresión no válida" };
    }
}

function evaluate(expression) {
    var result = compute(expression);
    return result.ok ? result.value : NaN;
}
