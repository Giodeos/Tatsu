pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Brillo del monitor (a través de KDE)
//  KDE (PowerDevil) controla el brillo de los monitores
//  externos por DDC/CI. Tatsu le pide los cambios a KDE
//  en vez de hablar con el monitor, así los dos quedan
//  siempre sincronizados.
//  · Lee el brillo al arrancar (busctl).
//  · Escucha los cambios con "gdbus monitor" (sin consultar
//    a cada rato).
//  · setValue(v) agrupa los cambios seguidos (rueda o
//    arrastre) y manda solo el último: el monitor tarda
//    ~0,5 s en cada cambio.
//  Solo el KTC acepta DDC/CI (el TV LG no).
// ============================================================

Singleton {
    id: root

    readonly property string service: "org.kde.ScreenBrightness"
    readonly property string path: "/org/kde/ScreenBrightness/display0"
    readonly property string iface: "org.kde.ScreenBrightness.Display"

    property bool available: false
    property int maxRaw: 10000
    property real value: 0              // 0..1

    // Ignora el eco de KDE mientras uno mismo está cambiando el brillo
    property double lastSet: 0
    property int pending: -1

    function setValue(v) {
        if (!root.available) return;
        v = Math.max(0, Math.min(1, Math.round(v * 100) / 100));
        root.value = v;
        root.pending = Math.round(v * root.maxRaw);
        root.lastSet = Date.now();
        sendTimer.restart();
    }

    function change(step) {
        root.setValue(root.value + step);
    }

    // ---------- Lectura inicial ----------
    Process {
        id: readProc
        running: true
        command: ["busctl", "--user", "get-property", root.service, root.path, root.iface,
                  "Brightness", "MaxBrightness"]
        stdout: StdioCollector {
            onStreamFinished: {
                const nums = this.text.trim().split("\n").map(l => parseInt(l.split(/\s+/)[1]));
                if (nums.length === 2 && !isNaN(nums[0]) && nums[1] > 0) {
                    root.maxRaw = nums[1];
                    root.value = nums[0] / nums[1];
                    root.available = true;
                    watchProc.running = true;
                }
            }
        }
    }

    // ---------- Cambios (de Tatsu, de KDE o de atajos) ----------
    Process {
        id: watchProc
        // Sin --object-path: KDE avisa a veces desde la raíz y no desde display0.
        // Ante cualquier aviso de brillo se vuelve a leer el valor.
        command: ["setpriv", "--pdeathsig", "TERM", "stdbuf", "-oL", "gdbus", "monitor", "--session",
                  "--dest", root.service]
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("Brightness") >= 0) rereadTimer.restart();
            }
        }
        // Si se cae (p. ej. KDE reinicia PowerDevil), se vuelve a conectar
        onExited: restartTimer.restart()
    }

    Timer {
        id: rereadTimer
        interval: 250
        onTriggered: {
            if (root.pending >= 0 || Date.now() - root.lastSet < 800) return;
            if (readProc.running) restart();
            else readProc.running = true;
        }
    }

    Timer {
        id: restartTimer
        interval: 3000
        onTriggered: readProc.running = true
    }

    // ---------- Envío (solo el último valor) ----------
    Timer {
        id: sendTimer
        interval: 120
        onTriggered: {
            if (setProc.running) { sendTimer.restart(); return; }
            if (root.pending < 0) return;
            // flags = 1 → KDE no muestra su propio aviso
            setProc.command = ["busctl", "--user", "call", root.service, root.path, root.iface,
                               "SetBrightness", "iu", String(root.pending), "1"];
            root.pending = -1;
            root.lastSet = Date.now();
            setProc.running = true;
        }
    }

    Process {
        id: setProc
        onExited: root.lastSet = Date.now()
    }
}
