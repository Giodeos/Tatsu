pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// ============================================================
//  Tatsu · Preguntas del Modo Gaming (4.21b)
//    control  -> ¿usar este control?
//    launcher -> ¿qué lanzador por defecto?
//    exit     -> ¿salir o seguir?
//  Con un juego abierto no se muestra ninguna.
//  Prueba: qs -p <carpeta> ipc call gamingprompt control
// ============================================================

Singleton {
    id: root

    property string kind: ""            // "" = no hay pregunta
    property string screenName: ""
    property string padId: ""
    property string padName: ""
    property int focusIndex: 0
    property int seconds: 0
    property double lastPress: 0
    property string nextKind: ""

    signal controlReady(string id)      // control aceptado y lanzador elegido
    signal exitAnswered(bool leave)

    readonly property var launchers: ["steam", "heroic", "heronite"].filter(id => GameSettings.isInstalled(id))
    readonly property var options: {
        if (root.kind === "control") return ["Sí", "No"];
        if (root.kind === "exit") return ["Salir", "Seguir"];
        if (root.kind === "launcher") return root.launchers.concat(["Listo"]);
        return [];
    }

    function askControl(id, name) {
        root.padId = id;
        root.padName = name;
        root.request("control");
    }
    function askLauncher() { root.padId = ""; root.request("launcher"); }
    function askExit() { root.request("exit"); }

    function request(kind) {
        if (root.kind !== "" || check.running) return;
        root.nextKind = kind;
        check.running = true;
    }

    function show(kind) {
        root.focusIndex = kind === "exit" ? 1 : 0;
        root.seconds = kind === "exit" ? 10 : 30;
        root.kind = kind;
    }

    function move(step) {
        const n = root.options.length;
        if (n > 0) root.focusIndex = (root.focusIndex + step + n) % n;
        // Mientras se está respondiendo no se agota el tiempo
        if (root.kind === "launcher") root.seconds = 30;
    }

    function activate(index) {
        // El control y Steam pueden mandar la misma pulsación dos veces
        const now = Date.now();
        if (now - root.lastPress < 350) return;
        root.lastPress = now;

        if (root.kind === "control") {
            const yes = index === 0;
            const id = root.padId;
            GameSettings.remember(id, root.padName, yes);
            if (yes && !GameSettings.asked) {
                root.show("launcher");
                return;
            }
            root.kind = "";
            if (yes) root.controlReady(id);
        } else if (root.kind === "exit") {
            root.kind = "";
            root.exitAnswered(index === 0);
        } else if (root.kind === "launcher") {
            const id = root.options[index];
            root.seconds = 30;
            if (id !== "Listo") {
                root.focusIndex = index;
                GameSettings.setLauncher(GameSettings.launcher === id ? "none" : id);
                return;
            }
            GameSettings.setLauncher(GameSettings.launcher);
            root.kind = "";
            root.controlReady(root.padId);
        }
    }

    // B, Esc o tiempo agotado
    function cancel() {
        const was = root.kind;
        root.kind = "";
        if (was === "exit") root.exitAnswered(false);
    }

    Timer {
        interval: 1000
        repeat: true
        running: root.kind !== ""
        onTriggered: {
            root.seconds -= 1;
            if (root.seconds <= 0) root.cancel();
        }
    }

    // Antes de preguntar: ¿hay un juego? ¿en qué pantalla estoy?
    Process {
        id: check
        command: ["sh", "-c", "bash \"$1\" juego; qdbus6 org.kde.KWin /KWin org.kde.KWin.activeOutputName",
        "sh", Quickshell.shellPath("sistema/gaming/ryu-lanzador.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                root.screenName = lines[1] || "";
                if (lines[0] === "no") root.show(root.nextKind);
                else if (root.nextKind === "exit") root.exitAnswered(false);
            }
        }
    }

    // El control, solo mientras hay una pregunta
    Process {
        running: root.kind !== ""
        command: ["setpriv", "--pdeathsig", "TERM", "python3", Quickshell.shellPath("sistema/gaming/ryu-mando.py")]
        stdout: SplitParser {
            onRead: line => {
                if (line === "arriba" || line === "izquierda") root.move(-1);
                else if (line === "abajo" || line === "derecha") root.move(1);
                else if (line === "a") root.activate(root.focusIndex);
                else if (line === "b") root.cancel();
            }
        }
    }

    IpcHandler {
        target: "gamingprompt"
        function control(): void { root.askControl("prueba", "Control de prueba"); }
        function launcher(): void { root.padId = ""; root.askLauncher(); }
        function exit(): void { root.askExit(); }
    }
}
