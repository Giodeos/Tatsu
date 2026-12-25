import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// ============================================================
//  Tatsu · Controles y Modo Gaming (5.1 y 4.21b)
//  Escucha los eventos del sistema (udev) y detecta cualquier
//  control (ID_INPUT_JOYSTICK). Ignora los virtuales.
//  Conectar: avisa y, si el control es de Modo Gaming, lo activa.
//  Desconectar: pregunta «¿Salir o seguir?».
//  Al activarse el modo (como sea) abre el lanzador elegido;
//  al salir (como sea) lo cierra sin matarlo, si no hay un juego.
// ============================================================

Scope {
    id: root

    property var event: ({})            // propiedades del evento en curso
    property var connected: ({})        // ruta -> id de los controles encendidos
    property double blockedUntil: 0     // espera tras salir a mano
    property bool leavingByControl: false
    property string opened: ""          // lanzador que se abrió

    // Se leen desde el arranque para tener los ajustes cargados
    readonly property var remembered: GameSettings.controllers

    readonly property string script: Quickshell.shellPath("sistema/gaming/ryu-lanzador.sh")

    function notice(title, name) {
        Quickshell.execDetached(["notify-send", "-a", "Control", "-i", "input-gaming", title, name]);
    }

    // ---------- Lanzador ----------
    // Solo se abre si no hay un juego abierto
    function openLauncher() {
        if (GameSettings.launcher === "none") return;
        root.opened = GameSettings.launcher;
        Quickshell.execDetached(["sh", "-c", "[ \"$(bash \"$1\" juego)\" = no ] && bash \"$1\" abrir \"$2\"",
                                "sh", root.script, root.opened]);
    }

    function closeLauncher() {
        if (root.opened !== "")
            Quickshell.execDetached(["bash", root.script, "cerrar", root.opened]);
    }

    // Al salir a mano: también se cierra, salvo que haya un juego abierto
    function closeLauncherIfIdle() {
        if (root.opened !== "")
            Quickshell.execDetached(["sh", "-c", "[ \"$(bash \"$1\" juego)\" = no ] && bash \"$1\" cerrar \"$2\"",
                                    "sh", root.script, root.opened]);
    }

    // ---------- Salir de Heronite = salir del modo ----------
    // Con «Mantener en la bandeja», cerrar la ventana no mata el programa;
    // «Salir de Heronite» sí: ahí se sale del modo sin preguntar.
    property bool sawHeronite: false

    Timer {
        interval: 2000
        repeat: true
        running: GamingMode.active && GameSettings.launcher === "heronite"
        onRunningChanged: root.sawHeronite = false
        onTriggered: if (!heroniteProc.running) heroniteProc.running = true
    }

    Process {
        id: heroniteProc
        command: ["pgrep", "-x", "heronite-rs"]
        onExited: (code, status) => {
            if (code === 0) {
                root.sawHeronite = true;
            } else if (code === 1 && root.sawHeronite && GamingMode.active) {
                root.sawHeronite = false;
                root.leavingByControl = true;
                if (GamingPrompts.kind === "exit") GamingPrompts.cancel();
                GamingMode.change(false);
            }
        }
    }

    // ---------- Reglas ----------
    // force: el usuario acaba de decir «Sí» en la pregunta, no hay espera
    function activate(force) {
        if (GamingMode.active) return;
        const left = root.blockedUntil - Date.now();
        if (!force && left > 0) {
            root.notice("Modo Gaming en espera", "Saliste a mano: el control vuelve a activarlo en "
                + Math.ceil(left / 60000) + " min. Para entrar ya: Super+Ctrl+G");
            return;
        }
        GamingMode.change(true);
    }

    function plugged(path, id, name) {
        root.connected[path] = id;
        root.notice("Control conectado", name);

        // Volvió a tiempo: se queda en el modo
        if (GamingPrompts.kind === "exit")
            GamingPrompts.cancel();
        if (GamingMode.active)
            return;

        const known = root.remembered[id];
        if (known === undefined)
            GamingPrompts.askControl(id, name);
        else if (known.use)
            root.activate(false);
    }

    function unplugged(path, id, name) {
        delete root.connected[path];
        root.notice("Control desconectado", name);

        if (GamingPrompts.kind === "control" && GamingPrompts.padId === id)
            GamingPrompts.cancel();

        const another = Object.values(root.connected).some(o => root.remembered[o]?.use);
        if (GamingMode.active && root.remembered[id]?.use && !another)
            GamingPrompts.askExit();
    }

    Connections {
        target: GamingPrompts

        function onControlReady(id) {
            if (GamingMode.active) root.openLauncher();
            else if (id !== "") root.activate(true);
        }

        function onExitAnswered(leave) {
            if (!leave || !GamingMode.active) return;
            root.leavingByControl = true;
            root.closeLauncher();
            GamingMode.change(false);
        }
    }

    Connections {
        target: GamingMode

        function onActiveChanged() {
            if (GamingMode.active) {
                if (GameSettings.asked) root.openLauncher();
                else GamingPrompts.askLauncher();
                return;
            }
            // Salida a mano: se cierra el lanzador y conectar no reactiva el modo por un rato
            if (!root.leavingByControl) {
                root.closeLauncherIfIdle();
                root.blockedUntil = Date.now() + GameSettings.waitMinutes * 60000;
            }
            root.leavingByControl = false;
        }
    }

    // ---------- Eventos del sistema ----------
    function flush() {
        const e = root.event;
        root.event = ({});
        const path = e.DEVPATH ?? "";
        // Solo el dispositivo principal (inputNN) de un control real
        if (e.ID_INPUT_JOYSTICK !== "1" || !/\/input\d+$/.test(path)) return;
        if (path.startsWith("/devices/virtual/input/")) return;

        const name = (e.NAME ?? "Control").replace(/"/g, "");
        const id = e.ID_VENDOR_ID ? e.ID_VENDOR_ID + ":" + e.ID_MODEL_ID : name;
        if (e.ACTION === "add") root.plugged(path, id, name);
        else if (e.ACTION === "remove") root.unplugged(path, id, name);
    }

    function line(text) {
        const i = text.indexOf("=");
        if (text.startsWith("ACTION=")) root.flush();
        if (i < 0) {
            root.flush();
            return;
        }
        root.event[text.substring(0, i)] = text.substring(i + 1);
        last.restart();
    }

    // El último evento de una tanda no tiene otro detrás
    Timer {
        id: last
        interval: 200
        onTriggered: root.flush()
    }

    Process {
        running: true
        command: ["setpriv", "--pdeathsig", "TERM", "stdbuf", "-oL", "udevadm", "monitor", "--udev", "--subsystem-match=input", "--property"]
        stdout: SplitParser {
            onRead: data => root.line(data)
        }
    }
}
