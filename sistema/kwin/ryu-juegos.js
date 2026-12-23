// Tatsu · con un lanzador en modo consola (pantalla completa), la ventana
// nueva (el juego) pasa al frente en vez de quedar detrás.
// Queda cargado siempre; sin lanzador a pantalla completa no hace nada.
function esLanzador(w) {
    const c = String(w.resourceClass);
    return c === "app.heronite.Heronite" || c === "heroic"
        || (c === "steam" && String(w.caption).indexOf("Big Picture") >= 0);
}
function esJuego(w) {
    if (!w || !w.normalWindow || w.dialog || w.transient || esLanzador(w)) return false;
    const c = String(w.resourceClass);
    return ["steam", "quickshell", "org.quickshell", "plasmashell", "xwaylandvideobridge"].indexOf(c) < 0;
}

let juego = null;
let hasta = 0;

function traer(w) {
    w.minimized = false;
    workspace.raiseWindow(w);
    workspace.activeWindow = w;
}

workspace.windowAdded.connect(function (w) {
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
    if (w === juego) juego = null;
});
