pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Menú de pantallas (estado y acciones)
//  Se abre con:  qs -p <carpeta> ipc call displays toggle
//  Lee las pantallas con kscreen-doctor, saca la marca de cada
//  monitor de su EDID y aplica el modo elegido con
//  kscreen-doctor. Principal = prioridad 1 de KDE (se recuerda
//  en ~/.config/ryu-displays para cuando queda solo el otro).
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
    property string screenName: ""
    property string pending: ""
    property string message: ""
    property var primary: null
    property var other: null

    // Código de fabricante del EDID → nombre corto
    readonly property var brands: ({
        "SKG": "KTC", "GSM": "LG", "ACR": "Acer", "AUS": "ASUS", "MSI": "MSI",
        "SAM": "Samsung", "DEL": "Dell", "HWP": "HP", "LEN": "Lenovo", "AOC": "AOC",
        "BNQ": "BenQ", "PHL": "Philips", "VSC": "ViewSonic", "GBT": "Gigabyte",
        "SNY": "Sony", "IVM": "Iiyama", "TCL": "TCL", "HSN": "Hisense",
        "XMI": "Xiaomi", "NEC": "NEC", "HKC": "HKC", "EIZ": "Eizo"
    })

    function toggle() {
        if (root.shown) root.close();
        else root.open();
    }

    function open() {
        if (root.shown || query.running) return;
        root.pending = "";
        query.running = true;
        root.prepare();
    }

    function close() {
        root.shown = false;
    }

    // La acción se aplica cuando termina la animación de cierre
    function run(action) {
        root.pending = action;
        root.shown = false;
    }

    function setup(o, x, prio) {
        const n = "output." + o.name + ".";
        return [n + "enable", n + "mode." + o.mode, n + "scale." + o.scale,
                n + "position." + x + ",0", n + "priority." + prio];
    }

    function execute() {
        const action = root.pending;
        root.pending = "";
        const p = root.primary;
        const o = root.other;
        if (!p || !o || action === "" || action === "cancel") return;

        const out = "output." + o.name + ".";
        // Siempre se quita la copia de la principal: si las dos se copian entre
        // sí, KWin se queda sin pantallas y el equipo parece congelado
        const free = ["output." + p.name + ".mirror.none"];
        const unmirror = free.concat([out + "mirror.none"]);
        let args = [];

        if (action === "only-primary")
            args = unmirror.concat(root.setup(p, 0, 1), [out + "disable"]);
        else if (action === "only-other")
            args = unmirror.concat(root.setup(o, 0, 1), ["output." + p.name + ".disable"]);
        else if (action === "mirror")
            args = free.concat(root.setup(p, 0, 1), [out + "enable", out + "mode." + o.mode,
                out + "scale." + o.scale, out + "mirror." + p.name]);
        else if (action === "right")
            args = unmirror.concat(root.setup(p, 0, 1), root.setup(o, p.w, 2));
        else if (action === "left")
            args = unmirror.concat(root.setup(p, o.w, 1), root.setup(o, 0, 2));

        if (args.length > 0)
            Quickshell.execDetached(["kscreen-doctor"].concat(args));
    }

    function brandOf(edid, name) {
        const hex = edid[name];
        if (!hex) return name;
        const v = parseInt(hex, 16);
        const id = String.fromCharCode(64 + ((v >> 10) & 31), 64 + ((v >> 5) & 31), 64 + (v & 31));
        return root.brands[id] ?? id;
    }

    function info(o, edid) {
        const modes = o.modes || [];
        const id = o.currentModeId || (o.preferredModes && o.preferredModes[0]);
        const m = modes.find(x => x.id === id) ?? modes[0];
        if (!m) return null;
        return {
            name: o.name,
            enabled: o.enabled,
            priority: o.priority,
            scale: o.scale,
            mode: m.name,
            w: Math.ceil(m.size.width / o.scale),
            mirrored: (o.replicationSource || 0) > 0,
            label: root.brandOf(edid, o.name)
        };
    }

    function parse(text) {
        let active = "";
        let saved = "";
        let orig = "";      // tu principal, si un lanzador la cambió
        let json = null;
        const edid = {};
        for (const l of text.split("\n")) {
            if (l.startsWith("ACTIVE ")) active = l.slice(7).trim();
            else if (l.startsWith("EDID ")) {
                const parts = l.split(" ");
                edid[parts[1]] = parts[2];
            } else if (l.startsWith("ORIG")) orig = l.slice(4).trim();
            else if (l.startsWith("SAVED")) saved = l.slice(5).trim();
            else if (l.startsWith("JSON ")) {
                try { json = JSON.parse(l.slice(5)); } catch (e) { json = null; }
            }
        }

        const list = ((json && json.outputs) ? json.outputs : [])
            .filter(o => o.connected)
            .map(o => root.info(o, edid))
            .filter(o => o !== null);

        const rank = o => o.priority > 0 ? o.priority : 99;
        const allOn = list.length > 1 && list.every(o => o.enabled);
        const lead = list.find(o => o.name === orig) ?? list.find(o => o.priority === 1);

        let p = null;
        if (allOn && lead) p = lead;
        else {
            p = list.find(o => o.name === saved) ?? null;
            if (!p && list.length > 0) {
                const on = list.filter(o => o.enabled);
                p = (on.length > 0 ? on : list).slice().sort((a, b) => rank(a) - rank(b))[0];
            }
        }
        if (p && allOn && p.name !== saved)
            Quickshell.execDetached(["kwriteconfig6", "--file", "ryu-displays", "--group", "main", "--key", "primary", p.name]);

        const o = p ? (list.filter(x => x !== p).sort((a, b) => rank(a) - rank(b))[0] ?? null) : null;

        // Si las dos marcas son iguales, se distinguen por el conector
        if (p && o && p.label === o.label) {
            p.label = p.label + " " + p.name;
            o.label = o.label + " " + o.name;
        }

        root.primary = p;
        root.other = o;
        root.message = !p ? "No se pudieron leer las pantallas"
            : (!o ? "Solo hay una pantalla conectada" : "");
        root.screenName = active;
        root.shown = true;
    }

    Process {
        id: query
        command: ["sh", "-c",
            "qdbus6 org.kde.KWin /KWin org.kde.KWin.activeOutputName | sed 's/^/ACTIVE /'; "
            + "for f in /sys/class/drm/card*-*/edid; do d=${f%/edid}; n=${d##*/}; n=${n#card*-}; "
            + "h=$(od -An -tx1 -j8 -N2 \"$f\" 2>/dev/null | tr -d ' \\n'); [ -n \"$h\" ] && echo \"EDID $n $h\"; done; "
            + "echo \"ORIG $(cat ~/.local/state/tatsu/principal-original 2>/dev/null)\"; "
            + "echo \"SAVED $(kreadconfig6 --file ryu-displays --group main --key primary)\"; "
            + "echo \"JSON $(kscreen-doctor -j | tr -d '\\n')\""]
        stdout: StdioCollector {
            onStreamFinished: root.parse(text)
        }
    }

    IpcHandler {
        target: "displays"
        function toggle(): void { root.toggle(); }
    }
}