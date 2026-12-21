pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Menú de apagado (estado y acciones)
//  Se abre con:  qs -p <carpeta> ipc call power toggle
//  Al abrir: averigua la pantalla activa y muestra el
//  escritorio (solo el fondo). Al cerrar, devuelve las
//  ventanas (salvo que el escritorio ya estuviera visible).
//  Hibernar: solo el botón; su función es otra tarea.
// ============================================================

Singleton {
    id: root

    property bool shown: false
    property string screenName: ""
    property bool restoreWindows: false
    property string pending: ""

    function toggle() {
        if (root.shown) root.close();
        else root.open();
    }

    function open() {
        if (root.shown || query.running) return;
        root.pending = "";
        query.running = true;
    }

    function close() {
        if (!root.shown) return;
        root.shown = false;
        if (root.restoreWindows)
            Quickshell.execDetached(["sh", "-c", "[ \"$(qdbus6 org.kde.KWin /KWin org.kde.KWin.showingDesktop)\" = true ] && " + root.toggleDesktop]);
        root.restoreWindows = false;
    }

    // La acción se ejecuta cuando termina la animación de cierre
    function run(action) {
        root.pending = action;
        root.close();
    }

    function execute() {
        const shutdown = ["qdbus6", "org.kde.Shutdown", "/Shutdown"];
        const commands = {
            "shutdown": shutdown.concat("org.kde.Shutdown.logoutAndShutdown"),
            "reboot": shutdown.concat("org.kde.Shutdown.logoutAndReboot"),
            "logout": shutdown.concat("org.kde.Shutdown.logout"),
            "suspend": ["systemctl", "suspend"],
            "hibernate": ["systemctl", "hibernate"],
            "lock": ["loginctl", "lock-session"]
        };
        const c = commands[root.pending];
        root.pending = "";
        if (c) Quickshell.execDetached(c);
    }

    // Misma acción que Super+D (la orden showDesktop de KWin no hace nada)
    readonly property string toggleDesktop: "qdbus6 org.kde.kglobalaccel /component/kwin invokeShortcut 'Show Desktop'"

    // Línea 1: pantalla activa · línea 2: "restore" si se ocultaron las ventanas
    Process {
        id: query
        command: ["sh", "-c", "qdbus6 org.kde.KWin /KWin org.kde.KWin.activeOutputName; "
            + "if [ \"$(qdbus6 org.kde.KWin /KWin org.kde.KWin.showingDesktop)\" = false ]; then "
            + root.toggleDesktop + " >/dev/null; echo restore; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                root.screenName = (lines[0] || "").trim();
                root.restoreWindows = (lines[1] || "").trim() === "restore";
                root.shown = true;
            }
        }
    }

    IpcHandler {
        target: "power"
        function toggle(): void { root.toggle(); }
    }
}
