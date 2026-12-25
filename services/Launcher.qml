pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Lanzador (estado, apps, favoritas y carpetas)
//  Se abre con:  qs -p <carpeta> ipc call launcher toggle
//  Recuerda en ~/.local/state/tatsu/launcher.json:
//    usage   -> cuántas veces se abrió cada app desde aquí
//    pinned  -> favoritas marcadas a mano (corazón)
//    blocked -> apps a las que se les quitó el corazón
//    folders -> carpetas de «Carpetas» (vacío = las básicas)
//  Al abrir oculta las ventanas (solo el fondo) y al cerrar
//  las devuelve. No deja procesos corriendo.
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
    property bool restoreWindows: false
    property var pending: null          // lo que se abre al cerrar

    property var usage: ({})
    property var pinned: []
    property var blocked: []
    property var folders: []
    property string style: "rings"      // "rings" (Anillos), "grid" (Cuadrícula) o "wheel" (Rueda): el último usado
    property var defaultFolders: []
    property var subfolders: ({})       // ruta -> [rutas hijas]
    property var queue: []

    readonly property int maxFavorites: 6
    readonly property var basics: ["org.kde.dolphin", "kitty", "com.opera.opera-gx", "firefox", "org.kde.kate", "systemsettings"]
    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/tatsu"

    // ---------- Aplicaciones ----------
    readonly property var apps: [...DesktopEntries.applications.values]
        .filter(e => !e.noDisplay)
        .sort((a, b) => a.name.localeCompare(b.name))

    // Primero las fijadas, luego las más usadas, luego las básicas
    readonly property var favoriteIds: {
        const known = {};
        root.apps.forEach(e => known[e.id] = true);
        const list = [];
        const add = id => {
            if (known[id] && list.length < root.maxFavorites && list.indexOf(id) < 0)
                list.push(id);
        };
        root.pinned.forEach(add);
        const free = id => root.blocked.indexOf(id) < 0;
        Object.keys(root.usage).sort((a, b) => root.usage[b] - root.usage[a]).filter(free).forEach(add);
        root.basics.filter(free).forEach(add);
        return list;
    }

    function isFavorite(id) {
        return root.favoriteIds.indexOf(id) >= 0;
    }

    // Corazón: lleno -> se quita (y no vuelve solo); vacío -> queda fija
    function toggleFavorite(id) {
        if (root.isFavorite(id)) {
            root.pinned = root.pinned.filter(x => x !== id);
            root.blocked = root.blocked.concat([id]);
        } else {
            root.blocked = root.blocked.filter(x => x !== id);
            // Si ya hay 6 fijadas, sale la más antigua
            root.pinned = root.pinned.concat([id]).slice(-root.maxFavorites);
        }
        root.save();
    }

    // ---------- Elementos de la rueda ----------
    function appItem(e) {
        return { key: "app:" + e.id, type: "app", name: root.shortNames[e.id] ?? e.name, icon: e.icon, entry: e, id: e.id };
    }

    // Nombres que no caben bien en un hexágono
    readonly property var shortNames: ({
        "systemsettings": "Preferencias",
        "org.kde.systemsettings": "Preferencias"
    })


    function folderItem(path) {
        const name = path.slice(path.lastIndexOf("/") + 1) || path;
        return { key: "dir:" + path, type: "folder", name: name, icon: "folder", path: path };
    }

    readonly property var folderPaths: root.folders.length > 0 ? root.folders : root.defaultFolders

    readonly property var groups: [
        { id: "net", name: "Internet", icon: "applications-internet", match: ["Network"] },
        { id: "office", name: "Oficina", icon: "applications-office", match: ["Office"] },
        { id: "media", name: "Multimedia", icon: "applications-multimedia", match: ["AudioVideo", "Audio", "Video"] },
        { id: "gfx", name: "Gráficos", icon: "applications-graphics", match: ["Graphics"] },
        { id: "game", name: "Juegos", icon: "applications-games", match: ["Game"] },
        { id: "dev", name: "Desarrollo", icon: "applications-development", match: ["Development"] },
        { id: "system", name: "Sistema", icon: "applications-system", match: ["System", "Settings"] },
        { id: "util", name: "Utilidades", icon: "applications-utilities", match: ["Utility"] },
        { id: "other", name: "Otros", icon: "applications-other", match: [] }
    ]

    function groupOf(entry) {
        const found = root.groups.find(g => g.match.some(c => entry.categories.indexOf(c) >= 0));
        return found ? found.id : "other";
    }

    readonly property var rootItems: {
        const list = root.favoriteIds.map(id => root.appItem(root.apps.find(e => e.id === id)));
        list.push({ key: "folders", type: "folders", name: "Carpetas", icon: "folder" });
        list.push({ key: "all", type: "all", name: "Todas", icon: "applications-all" });
        return list;
    }

    // Ramas que salen de un elemento
    function childrenOf(item) {
        if (!item) return [];
        if (item.type === "folders")
            return root.folderPaths.map(p => root.folderItem(p));
        if (item.type === "folder") {
            const kids = root.subfolders[item.path];
            if (kids === undefined) { root.scan(item.path); return []; }
            return kids.map(p => root.folderItem(p));
        }
        if (item.type === "all")
            return root.groups.filter(g => root.apps.some(e => root.groupOf(e) === g.id))
                .map(g => ({ key: "group:" + g.id, type: "group", name: g.name, icon: g.icon, group: g.id }));
        if (item.type === "group")
            return root.apps.filter(e => root.groupOf(e) === item.group).map(e => root.appItem(e));
        if (item.type === "app")
            return [...item.entry.actions].map(a => ({
                key: "action:" + item.id + ":" + a.name, type: "action", name: a.name,
                icon: a.icon || item.icon, action: a, id: item.id }));
        return [];
    }

    // Cuadrícula: favoritas, carpetas y luego todas las demás apps
    readonly property var gridItems: {
        const fav = root.favoriteIds.map(id => root.apps.find(e => e.id === id)).filter(e => e).map(e => root.appItem(e));
        const dirs = root.folderPaths.map(p => root.folderItem(p));
        const rest = root.apps.filter(e => root.favoriteIds.indexOf(e.id) < 0).map(e => root.appItem(e));
        return fav.concat(dirs, rest);
    }

    function setStyle(name) {
        if (root.style === name) return;
        root.style = name;
        root.save();
    }

    // Búsqueda: primero los nombres que empiezan igual
    function search(text, max) {
        const norm = s => String(s).toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "");
        const q = norm(text.trim());
        if (q === "") return [];
        const rank = name => norm(name).startsWith(q) ? 0 : norm(name).indexOf(q) >= 0 ? 1 : 9;
        const found = [];
        root.apps.forEach(e => {
            let r = rank(e.name);
            if (r === 9 && norm(e.genericName + " " + [...e.keywords].join(" ")).indexOf(q) >= 0) r = 2;
            if (r < 9) found.push({ r: r, item: root.appItem(e) });
        });
        const dirs = [];
        root.folderPaths.forEach(p => {
            dirs.push(p);
            (root.subfolders[p] || []).forEach(c => dirs.push(c));
        });
        dirs.forEach(p => {
            const item = root.folderItem(p);
            const r = rank(item.name);
            if (r < 9) found.push({ r: r, item: item });
        });
        return found.sort((a, b) => a.r - b.r).slice(0, max ?? 8).map(f => f.item);
    }

    // ---------- Abrir ----------
    function count(id) {
        const next = Object.assign({}, root.usage);
        next[id] = (next[id] || 0) + 1;
        root.usage = next;
        root.save();
    }

    function activate(item) {
        if (item.type !== "app" && item.type !== "action" && item.type !== "folder")
            return false;       // categorías: solo se despliegan
        root.close();           // primero vuelven las ventanas y luego se abre
        root.pending = item;
        later.restart();
        return true;
    }

    Timer {
        id: later
        interval: 250
        onTriggered: root.launch(root.pending)
    }

    function launch(item) {
        if (!item) return;
        root.pending = null;
        if (item.type === "app") {
            const e = item.entry;
            if (e.runInTerminal)
                Quickshell.execDetached({ command: ["kitty", "-e"].concat([...e.command]), workingDirectory: e.workingDirectory });
            else
                e.execute();
            root.count(item.id);
        } else if (item.type === "action") {
            item.action.execute();
            root.count(item.id);
        } else {
            Quickshell.execDetached(["xdg-open", item.path]);
        }
    }

    // ---------- Abrir y cerrar el lanzador ----------
    function toggle() {
        if (root.shown) root.close();
        else root.open();
    }

    function open() {
        if (root.shown || query.running) return;
        root.subfolders = ({});
        root.queue = [];
        root.folderPaths.forEach(p => root.scan(p));
        query.running = true;
        root.prepare();
    }

    function close() {
        if (!root.shown) return;
        root.shown = false;
        if (root.restoreWindows)
            Quickshell.execDetached(["sh", "-c", "[ \"$(qdbus6 org.kde.KWin /KWin org.kde.KWin.showingDesktop)\" = true ] && " + root.toggleDesktop]);
        root.restoreWindows = false;
    }

    // Misma acción que Super+D (igual que en el menú de apagado)
    readonly property string toggleDesktop: "qdbus6 org.kde.kglobalaccel /component/kwin invokeShortcut 'Show Desktop'"

    Process {
        id: query
        command: ["sh", "-c", "qdbus6 org.kde.KWin /KWin org.kde.KWin.activeOutputName; "
            + "if [ \"$(qdbus6 org.kde.KWin /KWin org.kde.KWin.showingDesktop)\" = false ]; then "
            + root.toggleDesktop + " >/dev/null; echo restore; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                root.screenName = (lines[0] || "").trim();
                root.restoreWindows = (lines[1] || "").trim() === "restore";
                root.shown = true;
            }
        }
    }

    // ---------- Subcarpetas (una consulta a la vez) ----------
    function scan(path) {
        if (root.queue.indexOf(path) >= 0 || root.subfolders[path] !== undefined) return;
        root.queue.push(path);
        root.next();
    }

    function next() {
        if (lister.running || root.queue.length === 0) return;
        lister.path = root.queue[0];
        // -L: tus carpetas pueden ser enlaces al disco de datos
        lister.command = ["find", "-L", lister.path, "-mindepth", "1", "-maxdepth", "1",
                          "-type", "d", "-not", "-name", ".*"];
        lister.running = true;
    }

    Process {
        id: lister
        property string path: ""
        stdout: StdioCollector { id: listed }
        onExited: {
            const map = Object.assign({}, root.subfolders);
            map[lister.path] = listed.text.split("\n").filter(l => l !== "")
                .sort((a, b) => a.localeCompare(b));
            root.queue.shift();
            root.subfolders = map;
            Qt.callLater(root.next);
        }
    }

    // ---------- Carpetas básicas del sistema ----------
    Process {
        running: true
        command: ["sh", "-c", "for d in DOCUMENTS DOWNLOAD PICTURES MUSIC VIDEOS; do p=$(xdg-user-dir $d); p=${p%/}; "
            + "[ -d \"$p\" ] && [ \"$p\" != \"$HOME\" ] && echo \"$p\"; done"]
        stdout: StdioCollector {
            onStreamFinished: root.defaultFolders = text.split("\n").filter(l => l !== "")
        }
    }

    // ---------- Memoria ----------
    function save() {
        const data = JSON.stringify({ usage: root.usage, pinned: root.pinned,
                                      blocked: root.blocked, folders: root.folders, style: root.style });
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$1\"; printf '%s' \"$2\" > \"$1/launcher.json\"",
                                 "sh", root.stateDir, data]);
    }

    FileView {
        path: root.stateDir + "/launcher.json"
        printErrors: false
        onLoaded: {
            try {
                const d = JSON.parse(text());
                root.usage = d.usage || {};
                root.pinned = d.pinned || [];
                root.blocked = d.blocked || [];
                root.folders = d.folders || [];
                root.style = d.style === "grid" || d.style === "wheel" ? d.style : "rings";
            } catch (e) {
                console.warn("Lanzador: launcher.json ilegible, se empieza de cero");
            }
        }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggle(); }
    }
}
