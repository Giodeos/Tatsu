pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Escritorios virtuales de KDE (servicio)
//  Lee lo que informa el puente de KWin (kwin/ryu-bridge):
//  qué escritorio muestra cada pantalla y cuáles tienen
//  ventanas en cada pantalla.
//  Uso:  import qs.services
//        KWinDesktops.current("DP-3")   → 1
//        KWinDesktops.occupied("DP-3")  → [1, 3]
//        KWinDesktops.activate(4)       → cambia la pantalla
//                                         que está bajo el mouse
// ============================================================

Singleton {
    id: root

    // Número total de escritorios en KDE
    property int total: 10
    // { "DP-3": { actual: 1, ocupados: [1] }, "HDMI-A-1": {...} }
    property var screens: ({})
    // true cuando ya llegó el primer dato del puente
    property bool ready: false

    function current(name) {
        const s = root.screens[name];
        return s ? s.actual : 1;
    }

    function occupied(name) {
        const s = root.screens[name];
        return s ? s.ocupados : [];
    }

    function activate(n) {
        switcher.command = ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.setCurrentDesktop", String(n)];
        switcher.running = true;
    }

    function parse(line) {
        const i = line.indexOf("{");
        if (i < 0)
            return;
        try {
            const data = JSON.parse(line.slice(i));
            root.total = data.total;
            root.screens = data.pantallas;
            root.ready = true;
        } catch (e) {
            console.warn("KWinDesktops: línea no válida:", line);
        }
    }

    // Escucha el registro: últimas líneas del puente y luego en vivo
    Process {
        id: watcher
        running: true
        command: ["journalctl", "--user", "-b", "-f", "-n", "20", "-o", "cat", "-g", "^RYU-WS "]
        stdout: SplitParser {
            onRead: line => root.parse(line)
        }
        // Si se cae, vuelve a arrancar a los 2 s
        onExited: restart.start()
    }

    Timer {
        id: restart
        interval: 2000
        onTriggered: watcher.running = true
    }

    Process {
        id: switcher
    }
}
