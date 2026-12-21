pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris
import Quickshell.Services.Pipewire

// ============================================================
//  Tatsu · Audio por aplicación
//  "apps" = aplicaciones que están sonando ahora (estado
//  "running" en PipeWire). Se consulta cada 1 s con pw-dump,
//  solo mientras el aviso o la pestaña Sonido están a la vista
//  (watching).
// ============================================================

Singleton {
    id: root

    // Lo activa Osd.qml: aviso abierto o pestaña Sonido abierta
    property bool watching: false

    // Flujos de las aplicaciones
    readonly property var allStreams: Pipewire.nodes.values.filter(n => n.isStream)

    PwObjectTracker {
        objects: root.allStreams
    }

    readonly property var playback: root.allStreams.filter(
        n => (n.properties || {})["media.class"] === "Stream/Output/Audio")

    // id del flujo -> "running" | "idle" | ...
    property var states: ({})

    // Aplicaciones que están sonando. La lista solo se reemplaza cuando cambia,
    // para que las barras no se recreen cada segundo.
    property var apps: []

    // Si la app tiene reproductor MPRIS (Spotify, Opera...), cuenta como que suena
    // solo cuando ese reproductor está reproduciendo. Chromium deja el flujo de
    // audio en marcha unos segundos después de pausar; MPRIS avisa al instante.
    // Las apps sin reproductor (Discord, juegos) se guían solo por PipeWire.
    function isPlayingNow(n) {
        const name = ((n.properties || {})["application.name"] || "").toLowerCase();
        if (!name) return true;
        const players = Mpris.players.values;
        let found = false;
        for (let i = 0; i < players.length; i++) {
            if ((players[i].identity || "").toLowerCase() !== name) continue;
            found = true;
            if (players[i].playbackState === MprisPlaybackState.Playing) return true;
        }
        return !found;
    }

    function refreshApps() {
        const next = root.playback.filter(n => root.states[n.id] === "running" && root.isPlayingNow(n));
        let same = next.length === root.apps.length;
        for (let i = 0; same && i < next.length; i++)
            if (next[i] !== root.apps[i]) same = false;
        if (!same) root.apps = next;
    }

    onPlaybackChanged: root.refreshApps()

    Process {
        id: poll
        command: ["pw-dump"]
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    Timer {
        interval: 1000
        running: root.watching
        repeat: true
        triggeredOnStart: true
        onTriggered: if (!poll.running) poll.running = true
    }

    onWatchingChanged: if (!root.watching) {
        root.states = ({});
        root.refreshApps();
    }

    function parse(text) {
        let data;
        try {
            data = JSON.parse(text);
        } catch (e) {
            return;
        }
        const s = {};
        for (const o of data) {
            const p = o.info && o.info.props;
            if (p && p["media.class"] === "Stream/Output/Audio") s[o.id] = o.info.state;
        }
        root.states = s;
        root.refreshApps();
    }

    // ---------- Datos y controles de cada app ----------
    // Ícono: se busca por el programa (opera-gx) y por el nombre (Spotify)
    // en las apps instaladas; si no aparece, el que declare la app.
    function iconFor(n) {
        const p = n.properties || {};
        const bin = (p["application.process.binary"] || "").toLowerCase();
        const entries = DesktopEntries.applications.values;
        if (bin) {
            for (let i = 0; i < entries.length; i++) {
                const id = (entries[i].id || "").toLowerCase();
                if (entries[i].icon && (id === bin || id.endsWith("." + bin))) return entries[i].icon;
            }
        }
        const keys = [p["application.process.binary"], p["application.name"]];
        for (let i = 0; i < keys.length; i++) {
            if (!keys[i]) continue;
            const e = DesktopEntries.heuristicLookup(keys[i]);
            if (e && e.icon) return e.icon;
        }
        return p["application.icon-name"] || "audio-x-generic";
    }

    function nameFor(n) {
        const p = n.properties || {};
        return p["application.name"] || n.description || n.name;
    }

    function setVolume(n, v) {
        if (!n || !n.audio) return;
        v = Math.max(0, Math.min(1, v));
        n.audio.volume = Math.round(v * 100) / 100;
        if (v > 0 && n.audio.muted) n.audio.muted = false;
    }

    function toggleMute(n) {
        if (n && n.audio) n.audio.muted = !n.audio.muted;
    }
}
