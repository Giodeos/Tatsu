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
//  El número de pantalla de KDE (display0, display1…) no es fijo:
//  se buscan todas y se sigue la última que cambió.
// ============================================================

Singleton {
    id: root

    readonly property string service: "org.kde.ScreenBrightness"
    property string path: ""
    property var seen: ({})             // último valor leído de cada pantalla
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
        // Una línea por pantalla: ruta, brillo y máximo
        command: ["sh", "-c",
            "for p in $(busctl --user tree --list \"$1\" | grep -E '/display[0-9]+$'); do "
            + "echo $p $(busctl --user get-property \"$1\" $p \"$2\" Brightness MaxBrightness); done",
            "sh", root.service, root.iface]
        stdout: StdioCollector {
            onStreamFinished: {
                const now = {};
                let changed = "", first = "";
                for (const line of this.text.trim().split("\n")) {
                    const f = line.split(/\s+/);    // ruta i brillo i máximo
                    const b = parseInt(f[2]), m = parseInt(f[4]);
                    if (isNaN(b) || !(m > 0)) continue;
                    now[f[0]] = { b: b, m: m };
                    if (first === "") first = f[0];
                    if (root.seen[f[0]] && root.seen[f[0]].b !== b) changed = f[0];
                }
                root.seen = now;
                const sel = changed || (now[root.path] ? root.path : first);
                root.path = sel;
                root.available = sel !== "";
                if (sel !== "") {
                    root.maxRaw = now[sel].m;
                    root.value = now[sel].b / now[sel].m;
                }
                watchProc.running = true;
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
