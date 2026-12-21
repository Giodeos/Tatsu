pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Ajustes del Modo Gaming (4.21b)
//  Se guardan al instante en ~/.local/state/tatsu/gaming.json
//    launcher    -> "steam", "heroic", "heronite" o "none"
//    asked       -> ya se preguntó el lanzador por defecto
//    waitMinutes -> espera tras salir a mano
//    controllers -> controles recordados: id -> { name, use }
// ============================================================

Singleton {
    id: root

    property string launcher: "steam"
    property bool asked: false
    property int waitMinutes: 10
    property var controllers: ({})
    property var installed: []          // lanzadores instalados

    readonly property var waitOptions: [5, 10, 15, 20, 25, 30]
    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/tatsu"

    function isInstalled(id) {
        return root.installed.indexOf(id) >= 0;
    }

    function setLauncher(id) {
        root.launcher = id;
        root.asked = true;
        root.save();
    }

    function setWait(minutes) {
        root.waitMinutes = minutes;
        root.save();
    }

    function remember(id, name, use) {
        const next = Object.assign({}, root.controllers);
        next[id] = { name: name, use: use };
        root.controllers = next;
        root.save();
    }

    function forget(id) {
        const next = Object.assign({}, root.controllers);
        delete next[id];
        root.controllers = next;
        root.save();
    }

    function save() {
        const data = JSON.stringify({ launcher: root.launcher, asked: root.asked,
            waitMinutes: root.waitMinutes, controllers: root.controllers });
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$1\"; printf '%s' \"$2\" > \"$1/gaming.json\"",
                                "sh", root.stateDir, data]);
    }

    // Vuelve a mirar qué lanzadores hay instalados
    function refresh() {
        check.running = true;
    }

    Process {
        id: check
        running: true
        command: ["sh", "-c", "for p in steam heroic heronite-rs; do command -v $p >/dev/null && echo $p; done; true"]
        stdout: StdioCollector {
            onStreamFinished: root.installed = text.split("\n").filter(l => l !== "")
            .map(l => l === "heronite-rs" ? "heronite" : l)
        }
    }

    FileView {
        path: root.stateDir + "/gaming.json"
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text());
                root.launcher = ["steam", "heroic", "heronite", "none"].indexOf(d.launcher) >= 0 ? d.launcher : "steam";
                root.asked = d.asked === true;
                root.waitMinutes = root.waitOptions.indexOf(d.waitMinutes) >= 0 ? d.waitMinutes : 10;
                root.controllers = d.controllers || {};
            } catch (e) {
                console.warn("Modo Gaming: gaming.json ilegible, se empieza de cero");
            }
        }
    }
}
