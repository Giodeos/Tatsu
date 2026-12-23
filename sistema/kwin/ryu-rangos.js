// ============================================================
//  Tatsu · Escritorios por pantalla
//  Con dos o más pantallas, cada una tiene sus escritorios
//  (p. ej. KTC 1–5 y TV 6–10) y aquí se hacen cumplir:
//  · Mandar una ventana al 6 la pasa a la segunda pantalla, que
//    cambia al 6 para que se vea.
//  · Ir al 6 lo cambia en la segunda pantalla, no en la primera.
//  · Llevar una ventana a otra pantalla la deja en el
//    escritorio que esa pantalla muestra.
//  Con una sola pantalla no hace nada.
//  La carga services/KWinDesktops.qml, que antes escribe:
//    const RANGOS = { "DP-3": [1, 5], "HDMI-A-1": [6, 10] };
// ============================================================

const ultimo = {};      // pantalla -> último escritorio válido
const destino = {};     // ventana -> { n } mientras va en camino
const relojes = [];

function luego(ms, f) {
    const t = new QTimer();
    t.interval = ms;
    t.singleShot = true;
    relojes.push(t);
    t.timeout.connect(function () {
        const i = relojes.indexOf(t);
        if (i >= 0) relojes.splice(i, 1);
        f();
    });
    t.start();
}

function numeroDe(d) {
    const lista = workspace.desktops;
    for (let i = 0; i < lista.length; i++)
        if (lista[i].id === d.id) return i + 1;
    return 0;
}

function dentro(nombre, n) {
    const r = RANGOS[nombre];
    return !!r && n >= r[0] && n <= r[1];
}

function pantallaDe(n) {
    const p = workspace.screens;
    for (let i = 0; i < p.length; i++)
        if (dentro(p[i].name, n)) return p[i];
    return null;
}

function activo() {
    const p = workspace.screens;
    let con = 0;
    for (let i = 0; i < p.length; i++) if (RANGOS[p[i].name]) con++;
    return con > 1;
}

function sirve(w) {
    return w && !w.deleted && (w.normalWindow || w.dialog) && w.output
        && w.desktops.length === 1;
}

// ---------- Escritorio que muestra cada pantalla ----------
function revisarPantallas() {
    if (!activo()) return;
    const p = workspace.screens;
    const pedidos = [];
    for (let i = 0; i < p.length; i++) {
        const nombre = p[i].name;
        if (!RANGOS[nombre]) continue;
        const d = workspace.currentDesktopForScreen(p[i]);
        const n = d ? numeroDe(d) : 0;
        if (dentro(nombre, n)) {
            ultimo[nombre] = n;
            continue;
        }
        const vuelve = dentro(nombre, ultimo[nombre]) ? ultimo[nombre] : RANGOS[nombre][0];
        ultimo[nombre] = vuelve;
        pedidos.push([vuelve, p[i]]);
        const duena = pantallaDe(n);
        if (duena) pedidos.push([n, duena]);
    }
    for (let i = 0; i < pedidos.length; i++) {
        const d = workspace.desktops[pedidos[i][0] - 1];
        if (d) workspace.setCurrentDesktopForScreen(d, pedidos[i][1]);
    }
}

// ---------- Ventanas ----------
function anota(texto) {
    print("RYU_RANGOS " + texto);
}

// Manda el escritorio: la ventana va a la pantalla que lo tiene.
// ver = esa pantalla cambia a ese escritorio, para que quede a la vista
function porEscritorio(w, ver) {
    if (!activo() || !sirve(w)) return;
    const id = w.internalId.toString();
    if (destino[id]) return;                  // va en camino

    const n = numeroDe(w.desktops[0]);
    const p = pantallaDe(n);
    if (!p || p.name === w.output.name) return;
    anota(w.resourceClass + ": " + w.output.name + " -> " + p.name + ", escritorio " + n);
    destino[id] = { n: n };
    if (ver) {
        ultimo[p.name] = n;
        workspace.setCurrentDesktopForScreen(workspace.desktops[n - 1], p);
    }
    pasar(w, p, n);
    luego(150, function () { confirmar(w, id, 1); });
}

// No se usa sendClientToScreen: si la ventana no cabe en la otra pantalla la
// achica, y KWin no la cambia de pantalla hasta que la app responda; mientras
// tanto Krohnkite la acomoda en la de origen y cancela el viaje (KWin 6.8.4,
// Window::sendToOutput). Moverla SIN cambiarle el tamaño es inmediato; después
// Krohnkite le da el tamaño del mosaico de esa pantalla.
function pasar(w, p, n) {
    if (w.output.name !== p.name) {
        if (w.fullScreen) {
            // Juegos: sendClientToScreen espera a la app y no los pasa
            const a = p.geometry;
            w.fullScreen = false;
            w.frameGeometry = { x: a.x, y: a.y, width: a.width, height: a.height };
            w.fullScreen = true;
        } else if (w.maximizeMode > 0) {
            workspace.sendClientToScreen(w, p);
        } else {
            const g = w.frameGeometry;
            const a = p.geometry;
            w.frameGeometry = {
                x: Math.round(a.x + (a.width - g.width) / 2),
                y: Math.round(a.y + (a.height - g.height) / 2),
                width: g.width,
                height: g.height
            };
        }
    }
    const d = workspace.desktops[n - 1];
    if (d && w.desktops.length === 1 && w.desktops[0].id !== d.id) w.desktops = [d];
}

function confirmar(w, id, vez) {
    const d = destino[id];
    if (!d) return;
    const p = sirve(w) && activo() ? pantallaDe(d.n) : null;
    if (!p) {
        delete destino[id];
        return;
    }
    const llego = w.output.name === p.name;
    if (llego && numeroDe(w.desktops[0]) === d.n) {
        delete destino[id];
        anota(w.resourceClass + ": llegó a " + p.name + ", escritorio " + d.n);
        return;
    }
    if (vez > 6 && !llego) {
        // No se pudo: queda a la vista donde está, nunca escondida
        delete destino[id];
        const c = workspace.currentDesktopForScreen(w.output);
        if (c) w.desktops = [c];
        anota(w.resourceClass + ": no pasó a " + p.name + ", se queda en " + w.output.name);
        return;
    }
    anota(w.resourceClass + ": intento " + vez + ", está en " + w.output.name
        + " escritorio " + numeroDe(w.desktops[0]));
    pasar(w, p, d.n);
    luego(150, function () { confirmar(w, id, vez + 1); });
}

// Manda la pantalla: la ventana toma el escritorio que ahí se ve
function porPantalla(w) {
    if (!activo() || !sirve(w) || destino[w.internalId.toString()]) return;
    if (w.move) {
        luego(300, function () { porPantalla(w); });
        return;
    }
    if (!RANGOS[w.output.name] || dentro(w.output.name, numeroDe(w.desktops[0]))) return;
    const d = workspace.currentDesktopForScreen(w.output);
    if (d && dentro(w.output.name, numeroDe(d))) w.desktops = [d];
}

function vigilar(w) {
    if (!w) return;
    w.desktopsChanged.connect(function () { porEscritorio(w, true); });
    // Con espera: al apagar una pantalla KWin mueve sus ventanas y no hay que tocarlas
    w.outputChanged.connect(function () { luego(300, function () { porPantalla(w); }); });
}

function ordenarTodo() {
    revisarPantallas();
    const lista = workspace.windowList();
    for (let i = 0; i < lista.length; i++) porEscritorio(lista[i], false);
}

const iniciales = workspace.windowList();
for (let i = 0; i < iniciales.length; i++) vigilar(iniciales[i]);
workspace.windowAdded.connect(vigilar);
workspace.windowRemoved.connect(function (w) { delete destino[w.internalId.toString()]; });
workspace.currentDesktopChanged.connect(function () { luego(10, revisarPantallas); });
workspace.screensChanged.connect(function () { luego(1500, ordenarTodo); });
ordenarTodo();
