pragma Singleton

import QtQuick
import Quickshell

// ============================================================
//  Tatsu · Abrir programas en su propio grupo (5.7)
//  Un programa abierto por la shell hereda su grupo de procesos,
//  y el Monitor del sistema sumaba su memoria a «Tatsu».
//  Con systemd-run cada uno queda aparte, como los que abre KDE.
//    Apps.run(["dolphin"], "org.kde.dolphin")
//    Apps.runEntry(entrada)      entrada .desktop
// ============================================================

Singleton {
    id: root

    property int count: 0

    readonly property string script: "u=$1; shift; "
        + "command -v systemd-run >/dev/null 2>&1 && "
        + "exec systemd-run --user --scope --quiet --collect --slice=app.slice --unit=\"$u\" -- \"$@\"; "
        + "exec \"$@\""

    // app-<programa>-<número>.scope: el nombre que KDE sabe leer
    function unitName(id) {
        const clean = String(id || "programa").replace(/\.desktop$/, "").replace(/[^A-Za-z0-9_.\-]/g, "_").replace(/-/g, "\\x2d");
        root.count++;
        return "app-" + clean + "-" + Date.now() + root.count + ".scope";
    }

    function run(command, id, dir) {
        const list = [];
        for (const part of command) list.push(part);
        if (list.length === 0) return;
        const full = ["sh", "-c", root.script, "sh", root.unitName(id || list[0].split("/").pop())].concat(list);
        if (dir) Quickshell.execDetached({ command: full, workingDirectory: dir });
        else Quickshell.execDetached(full);
    }

    function runEntry(entry) {
        const terminal = entry.runInTerminal ? ["kitty", "-e"] : [];
        root.run(terminal.concat([...entry.command]), entry.id, entry.workingDirectory);
    }
}
