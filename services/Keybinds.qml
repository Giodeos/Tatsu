pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Visor y gestor de atajos (estado y datos)
//  Se abre con:  qs -p <carpeta> ipc call keybinds toggle   (Super+K)
//  Todo pasa por scripts/ryu-keyedit, que lee y escribe
//  kde/keybinds.conf (la única fuente) y lo aplica en KDE.
//  No deja procesos corriendo.
// ============================================================

Singleton {
    id: root

    property bool shown: false
    // La ventana se crea al abrir y se libera 15 s después de cerrarla (5.6).
    // Se prepara ANTES de poner shown = true: así su animación de entrada no cambia.
    property bool needed: false
    function prepareWindow() {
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
    property var all: []            // todas las filas, ya preparadas
    property string error: ""

    // ---------- Gestor ----------
    property var actions: []        // acciones que se pueden asignar
    property var groups: []         // grupos de keybinds.conf
    property string cmdGroup: ""    // grupo sugerido para comandos
    property bool busy: false       // guardando o eliminando
    property var who: null          // { key, error, owners, suggestions }
    property string notice: ""      // aviso tras guardar

    signal answered(var result)     // respuesta de guardar o eliminar

    readonly property string script: Quickshell.shellDir + "/scripts/ryu-keyedit"

    function norm(s) {
        return String(s).toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
    }

    // Convierte lo que entrega ryu-keyedit en filas del visor
    function prepare(list) {
        return list.map(e => {
            const desc = e.desc ?? "";
            const cut = desc.indexOf(": ");
            const func = cut > 0 ? desc.slice(0, cut) : (e.name ?? "");
            const detail = cut > 0 ? desc.slice(cut + 2) : desc;
            const note = (e.kind === "hw" || e.kind === "nota") ? (e.arg ?? "") : "";
            const text = [(e.keys ?? []).join(" "), e.name, func, detail, note, e.group, e.kind].join(" ");
            return {
                header: false,
                n: e.n,
                keys: e.keys ?? [],
                name: e.name ?? "",
                desc: desc,
                arg: e.arg ?? "",
                editable: e.editable === true,
                func: func,
                detail: detail,
                group: e.group ?? "",
                rawGroup: e.group ?? "",
                kind: e.kind ?? "",
                note: note,
                search: root.norm(text).replace(/\+/g, " ")
            };
        });
    }

    function toggle() {
        if (root.shown) root.close();
        else root.open();
    }

    function open() {
        if (root.shown || query.running) return;
        root.notice = "";
        query.show = true;
        query.running = true;
        root.prepareWindow();
    }

    function close() {
        root.shown = false;
    }

    // Relee el archivo sin cerrar ni volver a abrir el visor
    function reload() {
        if (query.running) return;
        query.show = false;
        query.running = true;
    }

    function loadActions() {
        if (!actionsQuery.running) actionsQuery.running = true;
    }

    property var pending: null      // consulta de tecla en espera

    function ask(key, n) {
        root.pending = { key: key, n: n };
        root.runAsk();
    }

    function runAsk() {
        if (whoQuery.running || root.pending === null) return;
        const p = root.pending;
        root.pending = null;
        whoQuery.key = p.key;
        whoQuery.command = [root.script, "who", p.key].concat(p.n === null ? [] : [String(p.n)]);
        whoQuery.running = true;
    }

    function save(data) {
        root.send(["save", JSON.stringify(data)]);
    }

    function remove(n) {
        root.send(["delete", String(n)]);
    }

    function send(args) {
        if (writer.running) return;
        root.busy = true;
        writer.command = [root.script].concat(args);
        writer.running = true;
    }

    function parse(text) {
        try {
            return JSON.parse(text);
        } catch (e) {
            console.warn("Atajos: JSON ilegible");
            return null;
        }
    }

    // Primera línea: monitor activo (donde está el mouse); el resto: los atajos en JSON
    Process {
        id: query
        property bool show: false
        command: ["sh", "-c", "qdbus6 org.kde.KWin /KWin org.kde.KWin.activeOutputName; \"$1\" entries",
        "sh", root.script]
        stdout: StdioCollector {
            onStreamFinished: {
                const cut = text.indexOf("\n");
                if (query.show) root.screenName = (cut < 0 ? text : text.slice(0, cut)).trim();
                const data = root.parse(cut < 0 ? "" : text.slice(cut + 1));
                if (Array.isArray(data)) {
                    root.all = root.prepare(data);
                    root.error = "";
                } else {
                    root.all = [];
                    root.error = data?.error ?? "No se pudo leer la lista de atajos";
                }
                if (query.show) root.shown = true;
            }
        }
    }

    Process {
        id: actionsQuery
        command: [root.script, "actions"]
        stdout: StdioCollector {
            onStreamFinished: {
                const data = root.parse(text);
                root.actions = data?.actions ?? [];
                root.groups = data?.groups ?? [];
                root.cmdGroup = data?.cmdGroup ?? "";
            }
        }
    }

    Process {
        id: whoQuery
        property string key: ""
        stdout: StdioCollector {
            onStreamFinished: {
                const data = root.parse(text);
                if (data) root.who = Object.assign({ key: whoQuery.key }, data);
            }
        }
        onExited: Qt.callLater(root.runAsk)
    }

    Process {
        id: writer
        stdout: StdioCollector {
            onStreamFinished: {
                const data = root.parse(text) ?? { ok: false, error: "No hubo respuesta del motor de atajos" };
                root.busy = false;
                if (data.ok) {
                    root.notice = data.failed.length > 0 ? "KDE no aceptó: " + data.failed.join("  ")
                    : data.relogin ? "Guardado. Cierra sesión para que la orden nueva tome efecto."
                    : "Guardado y aplicado";
                    root.reload();
                } else root.notice = data.error ?? "";
                root.answered(data);
            }
        }
    }

    IpcHandler {
        target: "keybinds"
        function toggle(): void { root.toggle(); }
    }
}
