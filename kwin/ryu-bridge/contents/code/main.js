// Tatsu Bridge
// Informa a Tatsu qué escritorio muestra cada pantalla
// y qué escritorios tienen ventanas en cada pantalla.
// Cada cambio se escribe en el registro como:  RYU-WS {json}

let ultimo = "";

function numeroDe(escritorio) {
    const lista = workspace.desktops;
    for (let i = 0; i < lista.length; i++) {
        if (lista[i].id === escritorio.id) return i + 1;
    }
    return 0;
}

function cuenta(w) {
    return w && (w.normalWindow || w.dialog) && !w.skipTaskbar && !w.onAllDesktops;
}

function enviar(excluir) {
    const estado = { total: workspace.desktops.length, pantallas: {} };

    const pantallas = workspace.screens;
    for (let i = 0; i < pantallas.length; i++) {
        const p = pantallas[i];
        const d = workspace.currentDesktopForScreen(p);
        estado.pantallas[p.name] = { actual: d ? numeroDe(d) : 0, ocupados: [] };
    }

    const ventanas = workspace.windowList();
    for (let i = 0; i < ventanas.length; i++) {
        const w = ventanas[i];
        if (w === excluir || !cuenta(w) || !w.output) continue;
        const info = estado.pantallas[w.output.name];
        if (!info) continue;
        const ds = w.desktops;
        for (let j = 0; j < ds.length; j++) {
            const n = numeroDe(ds[j]);
            if (n > 0 && info.ocupados.indexOf(n) === -1) info.ocupados.push(n);
        }
    }

    for (const nombre in estado.pantallas) {
        estado.pantallas[nombre].ocupados.sort(function (a, b) { return a - b; });
    }

    const texto = JSON.stringify(estado);
    if (texto !== ultimo) {
        ultimo = texto;
        print("RYU-WS " + texto);
    }
}

function vigilar(w) {
    if (!w) return;
    w.desktopsChanged.connect(function () { enviar(null); });
    w.outputChanged.connect(function () { enviar(null); });
}

const iniciales = workspace.windowList();
for (let i = 0; i < iniciales.length; i++) vigilar(iniciales[i]);

workspace.windowAdded.connect(function (w) { vigilar(w); enviar(null); });
workspace.windowRemoved.connect(function (w) { enviar(w); });
workspace.currentDesktopChanged.connect(function () { enviar(null); });
workspace.desktopsChanged.connect(function () { enviar(null); });
workspace.screensChanged.connect(function () { enviar(null); });

enviar(null);