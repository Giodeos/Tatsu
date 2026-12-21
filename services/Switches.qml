pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Interruptores (4.20d)
//  Luz nocturna de KDE y Fastfetch en una ventana de kitty.
//  Gamemode usa services/GamingMode.qml (no pasa por aquí).
// ============================================================

Singleton {
    id: root

    // ---------- Luz nocturna (Night Color de KDE) ----------
    property bool nightOn: false

    // Lee el estado real de KDE (se llama al abrir la sección)
    function refreshNight() {
        if (!nightRead.running)
            nightRead.running = true;
    }

    // Enciende o apaga al instante: escribe en kwinrc y recarga KWin
    function setNight(on) {
        if (nightWrite.running)
            return;
        nightWrite.command = ["sh", "-c",
        "kwriteconfig6 --notify --file kwinrc --group NightColor --key Active " + (on ? "true" : "false")
        + " && qdbus6 org.kde.KWin /KWin reconfigure"];
        nightWrite.running = true;
    }

    Process {
        id: nightRead
        command: ["kreadconfig6", "--file", "kwinrc", "--group", "NightColor", "--key", "Active", "--default", "false"]
        stdout: StdioCollector {
            onStreamFinished: root.nightOn = text.trim() === "true"
        }
    }

    Process {
        id: nightWrite
        onRunningChanged: {
            if (!running)
                root.refreshNight();
        }
    }

    // ---------- Fastfetch (ventana de kitty con ryufetch) ----------
    // Encendido = la ventana existe. Si la cierras tú, se apaga solo.
    readonly property bool fetchOn: fetchProc.running

    function setFetch(on) {
        fetchProc.running = on;
    }

    Process {
        id: fetchProc
        command: ["kitty", "--class", "ryufetch", "-o", "remember_window_size=no", "-o", "initial_window_width=130c", "-o", "initial_window_height=26c", "fish"]
    }
}
