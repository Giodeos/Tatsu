pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// ============================================================
//  Tatsu · Reproductor de música (4.12) · estado
//  Controla solo a Spotify (MPRIS): los videos y otras apps no
//  aparecen en el reproductor.
//  Abrir Spotify: lo lanza (Flatpak). La regla de ventana de
//  KDE «Spotify minimizado» hace que arranque sin ventana.
// ============================================================

Singleton {
    id: root

    readonly property bool spotifyRunning: Mpris.players.values.some(p => (p.dbusName || "").toLowerCase().indexOf("spotify") >= 0)

    // Mientras arranca no se ofrece de nuevo (evita abrirlo dos veces)
    property bool launching: false
    readonly property bool canLaunch: !root.spotifyRunning && !root.launching

    function launchSpotify() {
        if (!root.canLaunch) return;
        root.launching = true;
        launchGuard.restart();
        Apps.run(["flatpak", "run", "com.spotify.Client"], "com.spotify.Client");
    }

    // Mostrar u ocultar la ventana de Spotify (script de KWin de un solo uso)
    function toggleSpotifyWindow() {
        const script = "N=ryu-spotify-toggle; qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript $N >/dev/null 2>&1; "
                     + "id=$(qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript \"$1\" $N) || exit 1; "
                     + "qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.start; "
                     + "sleep 1; qdbus6 org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript $N";
        Quickshell.execDetached(["sh", "-c", script, "ryu", Quickshell.shellDir + "/kwin/ryu-spotify-toggle.js"]);
    }

    Timer {
        id: launchGuard
        interval: 10000
        onTriggered: root.launching = false
    }

    readonly property var player: Mpris.players.values.find(p => (p.dbusName || "").toLowerCase().indexOf("spotify") >= 0) || null
}
