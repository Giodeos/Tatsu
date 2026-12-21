pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Paneles de la barra abiertos con el teclado
//  qs -p <carpeta> ipc call panel system|sound|bluetooth|network|tray|calendar|bar
//  El mismo comando abre y cierra. Sale en el monitor del mouse.
// ============================================================

Singleton {
    id: root

    property string tab: ""          // "" = ninguno (pul, vol, bt, net)
    property string screenName: ""
    property string wanted: ""
    property string trayScreen: ""   // monitor con la bandeja abierta ("" = cerrada)

    property string calScreen: ""    // monitor con el calendario abierto ("" = cerrado)

    property bool barHidden: false   // barra oculta (en todos los monitores)

    function toggle(key) {
        if (key === "bar") {
            root.barHidden = !root.barHidden;
            return;
        }
        if (key === "calendar" && root.calScreen !== "") {
            root.calScreen = "";
            return;
        }
        if (key === "tray" && root.trayScreen !== "") {
            root.trayScreen = "";
            return;
        }
        if (root.tab === key) {
            root.close();
            return;
        }
        root.wanted = key;
        if (!query.running) query.running = true;
    }

    function close() {
        root.tab = "";
    }

    Process {
        id: query
        command: ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.activeOutputName"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (root.wanted === "tray") {
                    root.trayScreen = text.trim();
                } else if (root.wanted === "calendar") {
                    root.close();
                    root.calScreen = text.trim();
                } else {
                    root.calScreen = "";
                    root.screenName = text.trim();
                    root.tab = root.wanted;
                }
            }
        }
    }

    IpcHandler {
        target: "panel"
        function system(): void { root.toggle("pul"); }
        function sound(): void { root.toggle("vol"); }
        function bluetooth(): void { root.toggle("bt"); }
        function network(): void { root.toggle("net"); }
        function tray(): void { root.toggle("tray"); }
        function calendar(): void { root.toggle("calendar"); }
        function bar(): void { root.toggle("bar"); }
    }

    // Centro del boton del lanzador en cada pantalla (lo usa la pestana del dock, 4.18)
    property var launchers: ({})
    function setLauncher(name, x, y) {
        const o = root.launchers[name];
        if (o && o.x === x && o.y === y) return;
        const n = Object.assign({}, root.launchers);
        n[name] = { x: x, y: y };
        root.launchers = n;
    }
}
