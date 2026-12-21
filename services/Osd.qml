pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.theme

// ============================================================
//  Tatsu · Avisos en pantalla (OSD) · estado
//  Tres barras: volumen, micrófono y brillo.
//  · Sale al cambiar cualquiera de los tres (perilla, teclas,
//    rueda, otra app…); "kind" dice cuál cambió (se resalta).
//  · Se oculta 2 s después del último cambio; con el mouse
//    encima se queda.
//  · Abierto desde el borde (peek): se cierra al salir de él.
//  · Abierto con atajo (toggle): queda fijo hasta repetirlo.
//  · No sale solo mientras la pestaña Sonido o Sistema del
//    menú está abierta (ahí ya se ve el valor): menuUsers.
//  · Los primeros 2 s de la shell no sale solo (lecturas
//    iniciales).
// ============================================================

Singleton {
    id: root

    // ---------- Audio (PipeWire) ----------
    readonly property PwNode sink: Pipewire.defaultAudioSink
    readonly property PwNode source: Pipewire.defaultAudioSource

    PwObjectTracker {
        objects: [root.sink, root.source]
    }

    readonly property bool sinkReady: root.sink !== null && root.sink.audio !== null
    readonly property bool sourceReady: root.source !== null && root.source.audio !== null

    readonly property real volume: root.sinkReady ? Math.min(1, root.sink.audio.volume) : 0
    readonly property bool muted: root.sinkReady ? root.sink.audio.muted : true
    readonly property real mic: root.sourceReady ? Math.min(1, root.source.audio.volume) : 0
    readonly property bool micMuted: root.sourceReady ? root.source.audio.muted : true
    readonly property real brightness: Brightness.value
    readonly property bool brightnessReady: Brightness.available

    // AppAudio solo consulta PipeWire mientras el aviso o la pestaña Sonido están a la vista
    Binding {
        target: AppAudio
        property: "watching"
        value: root.shown || root.menuUsers > 0
    }

    // ---------- Estado del aviso ----------
    property bool shown: false
    property string kind: "vol"          // vol | mic | bri
    property bool hovered: false         // mouse sobre el aviso
    property bool edgeHovered: false     // mouse en el borde de la pantalla
    property bool byMouse: false         // abierto desde el borde
    property bool pinned: false          // abierto con el atajo
    property int menuUsers: 0            // pestañas Sonido/Sistema abiertas
    property bool ready: false

    readonly property bool inside: root.hovered || root.edgeHovered
    readonly property int hideDelay: Theme.osdHideDelay * 1000
    readonly property int leaveDelay: 350

    Timer {
        interval: 2000
        running: true
        onTriggered: root.ready = true
    }

    // Aparición por un cambio de nivel
    function show(k) {
        if (!root.ready || root.menuUsers > 0) return;
        root.kind = k;
        if (!root.inside) root.byMouse = false;
        root.shown = true;
        if (!root.pinned) root.restartHide(root.hideDelay);
    }

    // Apertura desde el borde
    function peek() {
        if (root.shown || root.menuUsers > 0) return;
        root.byMouse = true;
        root.shown = true;
    }

    // Atajo: abre fijo o cierra
    function toggle() {
        if (root.shown && root.pinned) {
            root.shown = false;
            return;
        }
        hideTimer.stop();
        root.pinned = true;
        root.shown = true;
    }

    function restartHide(ms) {
        hideTimer.interval = ms;
        hideTimer.restart();
    }

    Timer {
        id: hideTimer
        onTriggered: if (!root.inside && !root.pinned) root.shown = false
    }

    onInsideChanged: {
        if (root.inside) hideTimer.stop();
        else if (root.shown && !root.pinned)
            root.restartHide(root.byMouse ? root.leaveDelay : root.hideDelay);
    }

    onShownChanged: {
        if (root.shown) return;
        hideTimer.stop();
        root.byMouse = false;
        root.pinned = false;
    }

    onMenuUsersChanged: if (root.menuUsers > 0) root.shown = false

    onVolumeChanged: root.show("vol")
    onMutedChanged: root.show("vol")
    onMicChanged: root.show("mic")
    onMicMutedChanged: root.show("mic")
    onBrightnessChanged: root.show("bri")

    IpcHandler {
        target: "osd"
        function toggle(): void { root.toggle(); }
    }

    // ---------- Acciones (rueda y clic sobre el aviso) ----------
    function setVolume(v) {
        if (!root.sinkReady) return;
        v = Math.max(0, Math.min(1, v));
        root.sink.audio.volume = Math.round(v * 100) / 100;
        if (v > 0 && root.sink.audio.muted) root.sink.audio.muted = false;
    }

    function setMic(v) {
        if (!root.sourceReady) return;
        v = Math.max(0, Math.min(1, v));
        root.source.audio.volume = Math.round(v * 100) / 100;
        if (v > 0 && root.source.audio.muted) root.source.audio.muted = false;
    }

    function setBrightness(v) {
        Brightness.setValue(v);
    }

    function toggleMute() {
        if (root.sinkReady) root.sink.audio.muted = !root.sink.audio.muted;
    }

    function toggleMicMute() {
        if (root.sourceReady) root.source.audio.muted = !root.source.audio.muted;
    }
}