// Tatsu · Mostrar u ocultar la ventana de Spotify
// Se carga en KWin solo un instante (lo hace services/Media.qml):
//   · minimizada → la trae al escritorio actual y la activa
//   · a la vista → la minimiza
// Si Spotify no tiene ventana, no hace nada.

(function () {
    const lista = workspace.windowList();
    let ventana = null;
    for (let i = 0; i < lista.length; i++) {
        const clase = String(lista[i].resourceClass || "").toLowerCase();
        if (clase.indexOf("spotify") >= 0 && lista[i].normalWindow) {
            ventana = lista[i];
            break;
        }
    }
    if (!ventana) return;

    if (ventana.minimized) {
        ventana.desktops = [workspace.currentDesktop];
        ventana.minimized = false;
        workspace.activeWindow = ventana;
    } else {
        ventana.minimized = true;
    }
})();
