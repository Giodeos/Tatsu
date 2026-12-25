pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// ============================================================
//  Tatsu · Modo Gaming (4.21) · Super+Ctrl+G
//  Guarda cómo estaba todo y lo devuelve igual al salir.
//  Transición: widgets/GamingTransition.qml. El cambio se hace
//  cuando el panal ya cubre la pantalla.
//  Fondos: el filtro pasa a PIC y, si había un video, se pone
//  una imagen. Super+W solo pasa entre imágenes.
//  Guardián: avisa si CPU/GPU se calientan o si al mouse le
//  queda poca batería. No guarda registros.
//  Pantallas: se cambian con Super+P y al salir vuelven igual.
//  Los ajustes del sistema (efectos, energía, suspensión,
//  indexador, pantallas) van en sistema/gaming/ryu-gaming.sh.
// ============================================================

Singleton {
    id: root

    property bool active: false

    property bool previousDnd: false
    property bool previousRotating: false
    property string previousType: "all"
    property string previousWallpaper: ""

    // ---------- Transición ----------
    property bool transitionOn: false
    property int transitionSerial: 0

    function change(on) {
        if (begin.running || apply.running || on === root.active)
            return;
        root.transitionOn = on;
        root.transitionNeeded = true;
        begin.restart();
        transitionRelease.restart();
    }

    // La transición se crea al usarla y se libera después (5.6).
    // Pausa corta para que su imagen ya esté cargada al empezar.
    property bool transitionNeeded: false

    Timer {
        id: begin
        interval: 150
        onTriggered: {
            root.transitionSerial += 1;
            apply.restart();
        }
    }

    Timer {
        id: transitionRelease
        interval: 15000
        onTriggered: root.transitionNeeded = false
    }

    function toggle() {
        root.change(!root.active);
    }

    Timer {
        id: apply
        interval: 1050
        onTriggered: {
            if (root.transitionOn)
                root.enable();
            else
                root.disable();
        }
    }

    // ---------- Guardián ----------
    readonly property int tempLimit: 85      // °C
    property bool cpuWarned: false
    property bool gpuWarned: false
    property bool mouseWarned: false

    function warn(title, body) {
        Quickshell.execDetached(["notify-send", "-u", "critical", "-a", "Ryu Guardián", title, body]);
    }

    function guard() {
        const cpu = Math.round(SystemStats.cpuTemp);
        const gpu = Math.round(SystemStats.gpuTemp);

        if (cpu >= root.tempLimit && !root.cpuWarned) {
            root.cpuWarned = true;
            root.warn("CPU caliente", cpu + " °C");
        } else if (cpu < root.tempLimit - 5) {
            root.cpuWarned = false;
        }

        if (gpu >= root.tempLimit && !root.gpuWarned) {
            root.gpuWarned = true;
            root.warn("GPU caliente", gpu + " °C");
        } else if (gpu < root.tempLimit - 5) {
            root.gpuWarned = false;
        }

        if (MouseBattery.low && !root.mouseWarned) {
            root.mouseWarned = true;
            root.warn("Mouse con poca batería", MouseBattery.level + " %");
        } else if (MouseBattery.charging) {
            root.mouseWarned = false;
        }
    }

    Timer {
        interval: 5000
        repeat: true
        running: root.active
        onTriggered: root.guard()
    }

    // ---------- Encender y apagar ----------
    function system(action) {
        Quickshell.execDetached(["bash", Quickshell.shellPath("sistema/gaming/ryu-gaming.sh"), action]);
    }

    // Si la shell se reinició con el modo puesto, restaura el sistema
    // Guion de KWin: el juego no queda detrás del lanzador (ryu-juegos.js)
    function loadGameRule() {
        Quickshell.execDetached(["sh", "-c",
            "k='qdbus6 org.kde.KWin /Scripting'; s=org.kde.kwin.Scripting; "
            + "$k $s.unloadScript ryu-juegos >/dev/null 2>&1; sleep 1; "
            + "$k $s.loadScript \"$1\" ryu-juegos >/dev/null && $k $s.start",
            "sh", Quickshell.shellPath("sistema/kwin/ryu-juegos.js")]);
    }

    // La pantalla del lanzador pasa a ser la principal mientras esté abierto
    Process {
        running: true
        command: ["journalctl", "--user", "-f", "-n", "0", "-o", "cat", "SYSLOG_IDENTIFIER=kwin_wayland"]
        stdout: SplitParser {
            onRead: line => {
                const i = line.indexOf("RYU_PRINCIPAL ");
                if (i >= 0)
                    Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/ryu-principal"),
                                             line.substring(i + 14).trim()]);
            }
        }
    }

    Component.onCompleted: {
        root.system("off");
        root.loadGameRule();
    }

    function enable() {
        if (root.active)
            return;

        root.previousDnd = Notifications.dnd;
        root.previousRotating = Wallpapers.rotating;
        root.previousType = Wallpapers.typeFilter;
        root.previousWallpaper = Wallpapers.current;

        Notifications.dnd = true;
        Wallpapers.rotating = false;
        Wallpapers.restartBurn();

        // Sin guardar en disco: si la shell se reinicia, vuelve tu filtro
        Wallpapers.typeFilter = "pic";
        if (Wallpapers.isVideo(Wallpapers.current) || Wallpapers.isWe(Wallpapers.current))
            Wallpapers.next();

        root.cpuWarned = false;
        root.gpuWarned = false;
        root.mouseWarned = false;
        SystemStats.users += 1;      // enciende la lectura de sensores

        root.active = true;
        root.system("on");
    }

    function disable() {
        if (!root.active)
            return;

        SystemStats.users -= 1;

        Notifications.dnd = root.previousDnd;
        Wallpapers.typeFilter = root.previousType;
        Wallpapers.rotating = root.previousRotating;

        if (root.previousWallpaper !== "" && root.previousWallpaper !== Wallpapers.current)
            Wallpapers.apply(root.previousWallpaper);
        Wallpapers.restartBurn();

        root.active = false;
        root.system("off");
    }

    IpcHandler {
        target: "gaming"
        function toggle(): void { root.toggle(); }
        function on(): void { root.change(true); }
        function off(): void { root.change(false); }
        function test(): void { root.warn("Prueba del guardián", "Así se verá un aviso"); }
    }
}