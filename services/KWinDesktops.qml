pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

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

    // ---------- Escritorios por pantalla ----------
    // Con varias pantallas: los rangos de settings.json; la pantalla que
    // no esté ahí toma los primeros escritorios libres (hasta 5).
    readonly property var ranges: {
        const names = [];
        for (let i = 0; i < Quickshell.screens.length; i++)
            names.push(Quickshell.screens[i].name);
        const out = {};
        if (names.length < 2) return out;

        const conf = Theme.wsScreenRanges || {};
        const used = {};
        for (const s of names) {
            if (!conf[s]) continue;
            const last = Math.min(conf[s][1], root.total);
            if (conf[s][0] > last) continue;
            out[s] = [conf[s][0], last];
            for (let n = conf[s][0]; n <= last; n++) used[n] = true;
        }
        for (const s of names) {
            if (out[s]) continue;
            let a = 1;
            while (a <= root.total && used[a]) a++;
            if (a > root.total) continue;
            let b = a;
            while (b < root.total && b - a < 4 && !used[b + 1]) b++;
            out[s] = [a, b];
            for (let n = a; n <= b; n++) used[n] = true;
        }
        return out;
    }

    // KWin los hace cumplir (sistema/kwin/ryu-rangos.js); se carga al arrancar
    // Tatsu y cada vez que cambian los rangos o las pantallas conectadas.
    // Ver qué hizo: journalctl --user -b -g RYU_RANGOS
    readonly property string rangesText: JSON.stringify(root.ranges)
    onRangesTextChanged: rangesTimer.restart()
    Component.onCompleted: rangesTimer.restart()

    Timer {
        id: rangesTimer
        interval: 800
        onTriggered: {
            if (rangesProc.running) {
                rangesTimer.restart();
                return;
            }
            rangesProc.command = ["sh", "-c",
                "f=\"${XDG_RUNTIME_DIR:-/tmp}/tatsu-rangos.js\"; { printf 'const RANGOS = %s;\\n' \"$1\"; cat \"$2\"; } > \"$f\"; "
                + "k='qdbus6 org.kde.KWin'; s=org.kde.kwin.Scripting; "
                + "$k /Scripting $s.unloadScript ryu-rangos >/dev/null 2>&1; "
                + "id=$($k /Scripting $s.loadScript \"$f\" ryu-rangos) && $k /Scripting/Script$id org.kde.kwin.Script.run >/dev/null",
                "sh", root.rangesText, Quickshell.shellPath("sistema/kwin/ryu-rangos.js")];
            rangesProc.running = true;
        }
    }

    Process {
        id: rangesProc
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
