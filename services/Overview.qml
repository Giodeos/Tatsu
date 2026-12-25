pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Overview de escritorios (estado y ventanas)
//  Se abre con:  qs -p <carpeta> ipc call overview toggle
//  Al abrir: averigua la pantalla activa, pide a KWin la lista
//  de ventanas (script sistema/kwin/ryu-ventanas.js) y la lee
//  del diario del sistema. Las acciones (traer al frente,
//  mover, minimizar) se mandan a KWin como scripts al vuelo.
// ============================================================

Singleton {
    id: root

    property bool shown: false
    // La ventana se crea al abrir y se libera 15 s después de cerrarla (5.6).
    // Se prepara ANTES de poner shown = true: así su animación de entrada no cambia.
    property bool needed: false
    function prepare() {
        root.needed = true;
        releaseTimer.restart();
    }
    onShownChanged: releaseTimer.restart()
    Timer {
        id: releaseTimer
        interval: 15000
        onTriggered: if (!root.shown) root.needed = false
    }
    property bool waiting: false
    property string screenName: ""
    property var windows: []
    property var actCmd: []

    readonly property string scriptPath: Quickshell.shellDir + "/sistema/kwin/ryu-ventanas.js"
    readonly property string kwin: "busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting "

    // Ventanas visibles de un escritorio (1 a 10)
    function onDesktop(n) {
        return root.windows.filter(w => !w.min && w.esc === n);
    }

    // Ventanas minimizadas de todos los escritorios
    function minimized() {
        return root.windows.filter(w => w.min);
    }

    function toggle() {
        if (root.shown) root.close();
        else root.open();
    }

    function open() {
        if (root.shown || root.waiting) return;
        root.waiting = true;
        query.running = true;
        root.prepare();
    }

    function close() {
        root.waiting = false;
        root.shown = false;
    }

    // kind: activate | move | minimize   (desk solo para move: 1 a 10)
    function act(kind, id, desk) {
        if (actProc.running) return;
        let code = "";
        if (kind === "activate")
            code = "w.minimized = false; if (w.desktops.length > 0) workspace.currentDesktop = w.desktops[0]; workspace.activeWindow = w;";
        else if (kind === "move")
            code = "w.minimized = false; w.desktops = [workspace.desktops[" + (desk - 1) + "]];";
        else if (kind === "minimize")
            code = "w.minimized = true;";
        else if (kind === "close")
            code = "w.closeWindow();";
        else
            return;
        const js = "for (const w of workspace.windowList()) { if (w.internalId.toString() == \"" + id + "\") { " + code + " } }";
        root.actCmd = ["sh", "-c", "printf %s \"$1\" > /tmp/ryu-accion.js; "
            + root.kwin + "unloadScript s ryu-accion >/dev/null 2>&1; "
            + root.kwin + "loadScript ss /tmp/ryu-accion.js ryu-accion >/dev/null; "
            + root.kwin + "start >/dev/null; sleep 0.3; "
            + root.kwin + "unloadScript s ryu-accion >/dev/null", "sh", js];
        actProc.running = true;
    }

    function parse(line) {
        if (!line.startsWith("RYU_VENTANAS ")) return;
        try {
            root.windows = JSON.parse(line.substring(13));
        } catch (e) {
            return;
        }
        if (root.waiting) {
            root.waiting = false;
            root.shown = true;
        }
    }

    // Pantalla activa
    Process {
        id: query
        command: ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.activeOutputName"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.screenName = text.trim();
                snap.running = true;
            }
        }
    }

    // Carga el script en KWin, lo ejecuta y lo descarga
    Process {
        id: snap
        command: ["sh", "-c", root.kwin + "unloadScript s ryu-ventanas >/dev/null 2>&1; "
            + root.kwin + "loadScript ss " + root.scriptPath + " ryu-ventanas >/dev/null; "
            + root.kwin + "start >/dev/null; sleep 0.3; "
            + root.kwin + "unloadScript s ryu-ventanas >/dev/null"]
    }

    // Ejecuta una acción en KWin y luego actualiza la lista
    Process {
        id: actProc
        command: root.actCmd
        onExited: snap.running = true
    }

    // Lee del diario lo que escribe el script de KWin
    Process {
        running: true
        command: ["journalctl", "--user", "-f", "-n", "0", "-o", "cat", "SYSLOG_IDENTIFIER=kwin_wayland"]
        stdout: SplitParser {
            onRead: data => root.parse(data)
        }
    }

    // Si KWin tarda, abre igual con la última lista conocida
    Timer {
        interval: 800
        running: root.waiting
        onTriggered: {
            root.waiting = false;
            root.shown = true;
        }
    }

    IpcHandler {
        target: "overview"
        function toggle(): void { root.toggle(); }
    }
}
