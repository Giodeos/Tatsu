// Tatsu · con un lanzador en modo consola (pantalla completa), la ventana
// nueva (el juego) pasa al frente en vez de quedar detrás.
// Queda cargado siempre; sin lanzador a pantalla completa no hace nada.
function esLanzador(w) {
    const c = String(w.resourceClass);
    return c === "app.heronite.Heronite" || c === "heroic"
        || (c === "steam" && String(w.caption).indexOf("Big Picture") >= 0);
}
function esProton(w) {
    const c = String(w.resourceClass);
    return c.indexOf("steam_app_") === 0 || c === "gamescope";
}
function esCaptura(w) {
    return !!w && String(w.resourceClass).toLowerCase().indexOf("spectacle") >= 0;
}
function esJuego(w) {
    if (!w || !w.normalWindow || w.dialog || w.transient || esLanzador(w)) return false;
    const c = String(w.resourceClass);
    return ["steam", "quickshell", "org.quickshell", "plasmashell", "xwaylandvideobridge"].indexOf(c) < 0
        && !esCaptura(w);
}

let juego = null;
let hasta = 0;
let antes = null;        // última ventana usada que no fuera la de captura
let volver = false;      // la captura se tomó estando en el juego

function traer(w) {
    w.minimized = false;
    workspace.raiseWindow(w);
    workspace.activeWindow = w;
}

workspace.windowAdded.connect(function (w) {
    // Captura durante un juego: que al terminar no quede el lanzador delante
    if (esCaptura(w)) {
        volver = !!juego && antes === juego;
        if (volver) hasta = Date.now() + 8000;
        return;
    }
    if (!esJuego(w)) return;
    const l = workspace.windowList().find(x => esLanzador(x) && x.fullScreen && !x.minimized);
    // Solo un juego: el navegador u otra app se abre donde esté el foco
    if (!l || !(esProton(w) || (w.fullScreen && w.output === l.output))) return;
    juego = w;
    hasta = Date.now() + 8000;
    print("RYU_JUEGOS " + w.resourceClass + " abre en " + (w.output && w.output.name)
        + ", lanzador en " + (l.output && l.output.name));
    w.desktops = l.desktops;
    traer(w);
});

// El lanzador a veces vuelve a ponerse delante mientras el juego carga
workspace.windowActivated.connect(function (w) {
    if (w && !esCaptura(w) && !(volver && esLanzador(w))) antes = w;
    if (juego && w && esLanzador(w) && Date.now() < hasta) traer(juego);
});
workspace.windowRemoved.connect(function (w) {
    if (w === juego) { juego = null; return; }
    if (juego && esCaptura(w) && volver) {
        volver = false;
        hasta = Date.now() + 3000;
        traer(juego);
    }
});

// ---------- El juego en un solo monitor ----------
// Con pantallas extendidas algunos juegos (Proton) abren una ventana que
// ocupa las dos. Se deja a pantalla completa en el monitor del lanzador o,
// sin lanzador, en el principal; el otro queda libre.
function seDesborda(w) {
    const g = w.frameGeometry, o = w.output.geometry;
    return g.width > o.width + 8 || g.height > o.height + 8;
}
function ajustar(w) {
    let veces = 0;
    // Al abrir: a la pantalla del lanzador; durante unos segundos, porque los
    // juegos suelen volver solos a la principal. Después se mueve a gusto.
    const inicio = workspace.windowList().find(x => esLanzador(x) && x.fullScreen);
    const casa = inicio ? inicio.output : null;
    const plazo = Date.now() + 10000;
    let llevadas = 0;
    function acomodar() {
        if (!casa || llevadas >= 5 || Date.now() > plazo || !w.output || w.output === casa) return;
        llevadas++;
        llenar(casa);
        if (inicio.desktops) w.desktops = inicio.desktops;
    }
    let pasando = false;
    function llenar(destino) {
        const g = destino.geometry, antesDe = pasando;
        pasando = true;
        w.fullScreen = false;
        w.frameGeometry = { x: g.x, y: g.y, width: g.width, height: g.height };
        w.fullScreen = true;
        pasando = antesDe;
    }
    function revisar() {
        if (veces >= 3 || !seDesborda(w)) return;
        veces++;
        const l = workspace.windowList().find(x => esLanzador(x) && x.fullScreen);
        llenar(l ? l.output : workspace.screenOrder[0]);
    }
    w.frameGeometryChanged.connect(function () { if (!pasando) { acomodar(); revisar(); } });
    // Al pasarlo a otro monitor (atajo o arrastre) toma el tamaño de ese monitor
    w.outputChanged.connect(function () {
        if (pasando) return;
        llenar(w.output);
        acomodar();
    });
    acomodar();
    revisar();
}
workspace.windowAdded.connect(function (w) {
    if (esJuego(w) && String(w.resourceClass).indexOf("steam_app_") === 0) ajustar(w);
});
