pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Batería del mouse ATTACK SHARK X3 (4.6)
//  Corre sistema/mouse-battery/ryu-mouse-battery.py, que solo
//  ESCUCHA el dongle (nunca le escribe al mouse) y avisa una
//  línea por cada cambio:
//    level <0-100> <0|1> · charging · asleep · absent · noperm
//  Necesita la regla udev 70-ryu-mouse-battery.rules (lectura
//  sin sudo, solo de la interfaz de batería del dongle).
//
//  En la barra solo se muestra cuando importa (showInBar):
//    ≤ 20 % (low) · ≤ 10 % (critical) · cargando · recién cargado
//  "Recién cargado" dura fullFlashMs (5 s de destello + el
//  tiempo de recogerse).
// ============================================================

Singleton {
    id: root

    // ---------- Umbrales ----------
    readonly property int lowThreshold: 20
    readonly property int criticalThreshold: 10
    readonly property int fullFlashMs: 5200

    // ---------- Estado ----------
    property int level: -1                 // 0..100 (−1 = aún no se sabe)
    property string status: "absent"       // battery | charging | asleep | absent | noperm

    readonly property bool known: root.level >= 0
    readonly property bool present: root.status !== "absent" && root.status !== "noperm"
    readonly property bool charging: root.status === "charging"
    readonly property bool low: root.known && root.status === "battery"
                                && root.level <= root.lowThreshold
    readonly property bool critical: root.known && root.status === "battery"
                                     && root.level <= root.criticalThreshold

    // Destello al desconectar el cable con carga completa
    property bool justCharged: false
    property bool wasCharging: false

    readonly property bool showInBar: root.low || root.charging || root.justCharged

    readonly property string statusText: {
        switch (root.status) {
        case "battery":  return "en batería";
        case "charging": return "cargando";
        case "asleep":   return "dormido";
        case "noperm":   return "sin permiso";
        default:         return "sin receptor";
        }
    }

    // ---------- Lector ----------
    Process {
        id: reader
        running: true
        command: ["python3", "-u", Quickshell.shellDir + "/sistema/mouse-battery/ryu-mouse-battery.py"]
        stdout: SplitParser {
            onRead: data => root.handle(data.trim())
        }
        onExited: restartTimer.start()      // si se cae, se vuelve a lanzar
    }

    Timer {
        id: restartTimer
        interval: 5000
        onTriggered: reader.running = true
    }

    Timer {
        id: fullTimer
        interval: root.fullFlashMs
        onTriggered: root.justCharged = false
    }

    function handle(line) {
        const f = line.split(" ");
        if (f[0] === "level" && f.length >= 3) {
            const lvl = Number(f[1]);
            const chg = f[2] === "1";
            if (root.wasCharging && !chg && lvl >= 100) {
                root.justCharged = true;
                fullTimer.restart();
            }
            root.wasCharging = chg;
            root.level = lvl;
            root.status = chg ? "charging" : "battery";
        } else if (f[0] === "charging") {
            root.wasCharging = true;
            root.status = "charging";
        } else if (f[0] === "asleep" || f[0] === "absent" || f[0] === "noperm") {
            root.status = f[0];
        }
    }
}