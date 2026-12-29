// ============================================================
//  Tatsu · Dock · Datos y acciones
//  Adaptado de ekremx25/quickshell (MIT, Copyright (c) 2026 ekremx25):
//  Modules/bar/Dock/DockBackend.qml y DockDataService.qml.
//  Cambios: las ventanas vienen de KWin (Overview.windows, con el
//  script sistema/kwin/ryu-ventanas.js en modo vivo) en lugar de
//  Hyprland; las apps salen de DesktopEntries; las fijadas se
//  guardan en ~/.local/state/tatsu/dock.json.
// ============================================================
import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme
import qs.services

Item {
    id: backend
    visible: false
    width: 0
    height: 0

    property bool is4K: false
    property bool suspendHotReload: false

    property var dockConfigData: ({})
    property var pinnedApps: []
    property var leftModules: []
    property var rightModules: []
    property var runningWindows: []
    property var dockItems: []
    property var desktopIcons: ({})
    property var desktopCommands: ({})
    property var desktopEntries: ({})
    property string lastDockConfigContent: ""

    property string lastSig: ""

    readonly property string stateFile: Quickshell.env("HOME") + "/.local/state/tatsu/dock.json"
    readonly property string scriptPath: Quickshell.shellDir + "/sistema/kwin/ryu-ventanas.js"
    readonly property string kwin: "busctl --user call org.kde.KWin /Scripting org.kde.kwin.Scripting "
    readonly property var defaultPinned: ["org.kde.dolphin", "kitty", "com.opera.opera-gx", "chromium", "org.kde.kate", "systemsettings"]

    // ---------- Utilidades ----------
    function logToFile(msg) {
    }

    function norm(s) {
        return String(s || "").toLowerCase().replace(/\.desktop$/, "");
    }

    function resolveThemedIconName(iconName) {
        return iconName;
    }

    function entryFor(id) {
        if (!id) return null;
        return DesktopEntries.byId(id) || DesktopEntries.heuristicLookup(id) || null;
    }

    function matches(pinned, w) {
        const p = backend.norm(pinned.appId);
        if (p === backend.norm(w.df) || p === backend.norm(w.app)) return true;
        const e = backend.entryFor(pinned.appId);
        return !!e && !!e.startupClass && backend.norm(e.startupClass) === backend.norm(w.app);
    }

    function appKey(w) {
        return backend.norm(w.df) || backend.norm(w.app);
    }

    // ---------- Construcción de los íconos ----------
    function buildItem(appId, wins, pinned) {
        const e = backend.entryFor(appId);
        const any = wins.length > 0;
        let pick = null;
        for (let i = 0; i < wins.length; i++) {
            if (wins[i].act && !wins[i].min) { pick = wins[i]; break; }
        }
        if (!pick && any) pick = wins[0];
        return {
            name: e ? e.name : (any ? wins[0].app : appId),
            icon: (e && e.icon) ? e.icon : appId,
            cmd: appId,
            appId: appId,
            isPinned: pinned,
            isRunning: any,
            isMinimized: any && wins.every(w => w.min),
            isActive: wins.some(w => w.act && !w.min),
            windowId: pick ? pick.id : -1,
            windowCount: wins.length,
            isModule: false
        };
    }

    function rebuildDockItems() {
        const wins = Overview.windows || [];
        const used = {};
        const items = [];

        for (let i = 0; i < backend.pinnedApps.length; i++) {
            const p = backend.pinnedApps[i];
            const ws = wins.filter(w => backend.matches(p, w));
            ws.forEach(w => { used[w.id] = true; });
            // Fijada que no está instalada y sin ventanas: no se muestra (saldría sin ícono)
            if (ws.length === 0 && !backend.entryFor(p.appId)) continue;
            items.push(backend.buildItem(p.appId, ws, true));
        }

        const groups = {};
        const order = [];
        wins.forEach(w => {
            if (used[w.id]) return;
            const k = backend.appKey(w);
            if (!k) return;
            if (!groups[k]) { groups[k] = []; order.push(k); }
            groups[k].push(w);
        });
        order.forEach(k => {
            const first = groups[k][0];
            const id = first.df ? String(first.df).replace(/\.desktop$/, "") : first.app;
            items.push(backend.buildItem(id, groups[k], false));
        });

        backend.runningWindows = wins;
        backend.dockItems = items;
    }

    // Solo reconstruye si cambió algo que se ve (los títulos no cuentan)
    function refresh() {
        const wins = Overview.windows || [];
        const sig = JSON.stringify(wins.map(w => [w.id, w.app, w.df, w.min, w.act]));
        if (sig === backend.lastSig) return;
        backend.lastSig = sig;
        backend.rebuildDockItems();
    }

    // ---------- Apps fijadas ----------
    function savePinnedApps() {
        store.setText(JSON.stringify({ pinned: backend.pinnedApps.map(p => p.appId) }, null, 2) + "\n");
    }

    function setPinnedApps(next) {
        backend.pinnedApps = next;
        backend.savePinnedApps();
        backend.rebuildDockItems();
    }

    function loadPinned(text) {
        try {
            const d = JSON.parse(text);
            backend.pinnedApps = (d.pinned || []).map(id => ({ appId: id }));
        } catch (e) {
            backend.pinnedApps = backend.defaultPinned.map(id => ({ appId: id }));
        }
        backend.rebuildDockItems();
    }

    function createPinnedEntry(appId) {
        return { appId: appId };
    }

    function pinApp(appId) {
        if (backend.pinnedApps.some(p => p.appId === appId)) return;
        const next = backend.pinnedApps.slice();
        next.push(backend.createPinnedEntry(appId));
        backend.setPinnedApps(next);
    }

    function pinAppAt(appId, targetIndex) {
        if (backend.pinnedApps.some(p => p.appId === appId)) return;
        targetIndex = backend.savedIndex(targetIndex);
        const next = backend.pinnedApps.slice();
        const item = backend.createPinnedEntry(appId);
        if (targetIndex >= 0 && targetIndex <= next.length) next.splice(targetIndex, 0, item);
        else next.push(item);
        backend.setPinnedApps(next);
    }

    // Posición visible en el dock -> posición en la lista guardada (las no instaladas no se ven)
    function savedIndex(visibleIdx) {
        const shown = backend.dockItems.filter(d => d.isPinned);
        if (visibleIdx < 0 || visibleIdx >= shown.length) return visibleIdx < 0 ? 0 : backend.pinnedApps.length;
        return backend.pinnedApps.findIndex(p => p.appId === shown[visibleIdx].appId);
    }

    function reorderPinned(fromVisible, toVisible) {
        const fromIdx = backend.savedIndex(fromVisible);
        let toIdx = backend.savedIndex(toVisible);
        if (fromIdx < 0 || fromIdx >= backend.pinnedApps.length) return;
        if (toIdx < 0) toIdx = 0;
        if (toIdx >= backend.pinnedApps.length) toIdx = backend.pinnedApps.length - 1;
        if (fromIdx === toIdx) return;
        const next = backend.pinnedApps.slice();
        const item = next.splice(fromIdx, 1)[0];
        next.splice(toIdx, 0, item);
        backend.setPinnedApps(next);
    }

    function unpinApp(appId) {
        backend.setPinnedApps(backend.pinnedApps.filter(p => p.appId !== appId));
    }

    // ---------- Acciones ----------
    function launchApp(cmd) {
        if (!cmd) return;
        const e = backend.entryFor(cmd);
        if (e) {
            Apps.runEntry(e);
            return;
        }
        Apps.run(["/bin/sh", "-lc", cmd], cmd.split(" ")[0].split("/").pop());
    }

    // Una ventana visible y activa se minimiza; si no, se trae al frente.
    // Con varias ventanas de la misma app, el clic pasa a la siguiente.
    function focusWindow(windowId) {
        const wins = Overview.windows || [];
        const w = wins.find(x => x.id === windowId);
        if (!w) return;
        if (w.act && !w.min) {
            const group = wins.filter(x => backend.appKey(x) === backend.appKey(w));
            if (group.length > 1) {
                const i = group.findIndex(x => x.id === w.id);
                Overview.act("activate", group[(i + 1) % group.length].id, 0);
            } else {
                Overview.act("minimize", w.id, 0);
            }
        } else {
            Overview.act("activate", w.id, 0);
        }
    }

    function closeWindow(windowId) {
        Overview.act("close", windowId, 0);
    }

    // ---------- Arranque ----------
    FileView {
        id: store
        path: backend.stateFile
        printErrors: false
        blockLoading: true
        onLoaded: backend.loadPinned(text())
        onLoadFailed: {
            backend.pinnedApps = backend.defaultPinned.map(id => ({ appId: id }));
            backend.savePinnedApps();
            backend.rebuildDockItems();
        }
    }

    // Carga el script de KWin en modo vivo (una sola vez)
    Process {
        running: true
        command: ["sh", "-c", backend.kwin + "unloadScript s ryu-dock-vivo >/dev/null 2>&1; "
            + backend.kwin + "loadScript ss " + backend.scriptPath + " ryu-dock-vivo >/dev/null; "
            + backend.kwin + "start >/dev/null"]
    }

    Connections {
        target: Overview
        function onWindowsChanged() { backend.refresh(); }
    }

    // Las apps de DesktopEntries pueden tardar en estar listas
    Timer {
        interval: 1500
        running: true
        onTriggered: backend.rebuildDockItems()
    }

    // Area real de las ventanas segun KWin, por pantalla (alinea el dock con sus marcos)
    property var areas: ({})
    readonly property string areaKey: Theme.barDesign + "|" + Theme.barPosition + "|" + Theme.size.barHeight + "|" + Theme.size.barGap + "|" + Theme.size.frame + "|" + BarPanels.barHidden + "|" + GamingMode.active + "|" + Quickshell.screens.length
    onAreaKeyChanged: areaTimer.restart()
    Timer {
        id: areaTimer
        interval: 700
        running: true
        onTriggered: areaProc.running = true
    }
    Process {
        id: areaProc
        command: ["sh", "-c", "q=qdbus6; f=" + Quickshell.shellDir + "/sistema/kwin/ryu-area.js; $q org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript ryu-area >/dev/null 2>&1; id=$($q org.kde.KWin /Scripting org.kde.kwin.Scripting.loadScript $f ryu-area); $q org.kde.KWin /Scripting/Script$id org.kde.kwin.Script.run >/dev/null; sleep 0.4; $q org.kde.KWin /Scripting org.kde.kwin.Scripting.unloadScript ryu-area >/dev/null 2>&1; journalctl --user --since -5s -o cat SYSLOG_IDENTIFIER=kwin_wayland | grep ^RYU_AREA"]
        stdout: StdioCollector {
            onStreamFinished: {
                var n = {};
                for (const line of text.split("
")) {
                    var p = line.trim().split(" ");
                    if (p.length === 6) n[p[1]] = { x: +p[2], y: +p[3], w: +p[4], h: +p[5] };
                }
                if (Object.keys(n).length > 0) backend.areas = n;
            }
        }
    }
}
