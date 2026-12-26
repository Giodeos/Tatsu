pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell

// ============================================================
//  Tatsu · Apuntes para el vigía (5.7)
//  Anota qué panel se abre y qué programas se abren o cierran,
//  para saber qué hace subir la memoria o la CPU de la shell.
//  Solo escribe si el vigía está en marcha, en un archivo
//  temporal que se borra al apagar. Nunca guarda títulos de
//  ventanas, teclas ni clics.
//    P Lanzador   panel abierto
//    A dolphin    programa abierto     C dolphin   cerrado
// ============================================================

Singleton {
    id: root

    property var apps: []
    readonly property var tabNames: ({ pul: "Sistema", vol: "Sonido", bt: "Bluetooth", net: "Red" })

    // La llama shell.qml al arrancar, para que el servicio exista
    function start() {}

    function write(kind, name) {
        const clean = String(name).replace(/[^\wÀ-ÿ.\- ]/g, "_").slice(0, 60);
        Quickshell.execDetached(["sh", "-c",
            "d=\"${XDG_RUNTIME_DIR:-/tmp}\"; [ -f \"$d/vigia-tatsu.pid\" ] && printf '%s %s\\n' \"$1\" \"$2\" >> \"$d/vigia-tatsu.eventos\"",
            "sh", kind, clean]);
    }

    function note(name) { root.write("P", name); }
    function noteTab(key) { root.note(root.tabNames[key] || key); }

    function checkApps() {
        const now = [];
        for (const w of (Overview.windows || [])) {
            if (w.app && now.indexOf(w.app) < 0) now.push(w.app);
        }
        const before = root.apps;
        root.apps = now;
        for (const a of now) if (before.indexOf(a) < 0) root.write("A", a);
        for (const b of before) if (now.indexOf(b) < 0) root.write("C", b);
    }

    Connections { target: Overview;      function onWindowsChanged() { root.checkApps(); }
                                         function onShownChanged() { if (Overview.shown) root.note("Overview"); } }
    Connections { target: Launcher;      function onShownChanged() { if (Launcher.shown) root.note("Lanzador"); } }
    Connections { target: Wallpapers;    function onShownChanged() { if (Wallpapers.shown) root.note("Fondos"); } }
    Connections { target: SettingsPanel; function onShownChanged() { if (SettingsPanel.shown) root.note("Ajustes"); } }
    Connections { target: Wheel;         function onShownChanged() { if (Wheel.shown) root.note("Rueda"); } }
    Connections { target: Power;         function onShownChanged() { if (Power.shown) root.note("Apagado"); } }
    Connections { target: Keybinds;      function onShownChanged() { if (Keybinds.shown) root.note("Atajos"); } }
    Connections { target: Displays;      function onShownChanged() { if (Displays.shown) root.note("Pantallas"); } }
    Connections { target: Osd;           function onShownChanged() { if (Osd.shown) root.note("Volumen-brillo"); } }
    Connections { target: Notifications; function onHistoryOpenChanged() { if (Notifications.historyOpen) root.note("Notificaciones"); } }
    Connections { target: GamingMode;    function onActiveChanged() { root.note(GamingMode.active ? "Gaming-entra" : "Gaming-sale"); } }
}
