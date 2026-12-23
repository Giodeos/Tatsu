// Tatsu · con un lanzador en modo consola (pantalla completa), la ventana
// nueva (el juego) pasa al frente en vez de quedar detrás.
// Queda cargado siempre; sin lanzador a pantalla completa no hace nada.
function esLanzador(w) {
    const c = String(w.resourceClass);
    return c === "app.heronite.Heronite" || c === "heroic"
        || (c === "steam" && String(w.caption).indexOf("Big Picture") >= 0);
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

function traer(w) {
    w.minimized = false;
    workspace.raiseWindow(w);
    workspace.activeWindow = w;
}

workspace.windowAdded.connect(function (w) {
    // Captura durante un juego: que al terminar no quede el lanzador delante
    if (esCaptura(w)) { if (juego) hasta = Date.now() + 8000; return; }
    if (!esJuego(w)) return;
    const l = workspace.windowList().find(x => esLanzador(x) && x.fullScreen && !x.minimized);
    if (!l) return;
    juego = w;
    hasta = Date.now() + 8000;
    w.desktops = l.desktops;
    traer(w);
});

// El lanzador a veces vuelve a ponerse delante mientras el juego carga
workspace.windowActivated.connect(function (w) {
    if (juego && w && esLanzador(w) && Date.now() < hasta) traer(juego);
});
workspace.windowRemoved.connect(function (w) {
    if (w === juego) { juego = null; return; }
    if (juego && esCaptura(w)) {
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
    function revisar() {
        if (veces >= 3 || !seDesborda(w)) return;
        veces++;
        const l = workspace.windowList().find(x => esLanzador(x) && x.fullScreen);
        const destino = l ? l.output : workspace.screenOrder[0];
        w.fullScreen = false;
        const g = destino.geometry;
        w.frameGeometry = { x: g.x, y: g.y, width: g.width, height: g.height };
        w.fullScreen = true;
    }
    w.frameGeometryChanged.connect(revisar);
    revisar();
}
workspace.windowAdded.connect(function (w) {
    if (esJuego(w) && String(w.resourceClass).indexOf("steam_app_") === 0) ajustar(w);
});
