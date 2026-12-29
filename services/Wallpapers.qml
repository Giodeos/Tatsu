pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

// ============================================================
//  Tatsu · Fondos de pantalla (estado y acciones)
//  Se abre con:  qs -p <carpeta> ipc call wallpaper toggle
//  Sin rutas fijas: las carpetas las agrega el usuario y se
//  recuerdan en ~/.local/state/tatsu/
//    sources  -> carpetas agregadas (una ruta por línea)
//    folders  -> carpetas marcadas
//    shuffle  -> 1 si el azar está activo
//    design   -> diseño elegido del selector
//    wallpaper-> último fondo aplicado
// ============================================================

Singleton {
    id: root

    property bool shown: false
    // El selector se crea al abrir y se libera 15 s después de cerrarlo (5.6).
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
    property bool pickerOpen: false     // explorador de carpetas abierto
    property string screenName: ""
    property bool restoreWindows: false
    property var allImages: []          // imágenes y videos de las carpetas marcadas
    property var weItems: []            // fondos de Wallpaper Engine (ruta de la vista previa de cada uno)
    property var weTitles: ({})         // vista previa -> título del fondo de Wallpaper Engine
    property bool weActive: false       // el escritorio ya tiene el plugin de Waywallen puesto por Ryu
    // Todo lo que tiene miniatura y color (normales y de Wallpaper Engine)
    readonly property var everything: root.allImages.concat(root.weItems)
    readonly property var weSet: {
        const map = {};
        root.weItems.forEach(path => map[path] = true);
        return map;
    }
    // Los del tipo elegido (ALL / PIC / VID / WE)
    readonly property var typed: root.typeFilter === "we" ? root.weItems
        : root.typeFilter === "all" ? root.allImages
        : root.allImages.filter(path => root.isVideo(path) === (root.typeFilter === "vid"))
    // Las que se ven: todas, o solo las del color elegido
    readonly property var images: {
        let list = root.typed;
        if (root.colorFilter !== "")
            list = list.filter(path => root.familyOf(root.colors[path]) === root.colorFilter);
        const q = root.searchText.trim().toLowerCase();
        if (q !== "")
            list = list.filter(path => root.nameOf(path).toLowerCase().indexOf(q) >= 0);
        if (root.favoriteOnly)
            list = list.filter(path => root.favorites.indexOf(path) >= 0);
        if (root.recentOnly) {
            const base = list;
            list = root.recents.filter(path => base.indexOf(path) >= 0);
        }
        return list;
    }
    property string current: ""
    property bool loading: false
    property string queued: ""
    property var folders: []            // [{ name, path, count }]
    property var sources: []            // rutas de las carpetas agregadas
    property var selected: []           // rutas marcadas
    property bool shuffle: false        // true = Super+W elige al azar
    property string design: "hive"      // diseño del selector

    // Diseños disponibles; el botón «Cambiar diseño» pasa al siguiente
    readonly property var designs: [
        { id: "hive", name: "Hachinosu" },
        { id: "gallery", name: "Garō" },
        { id: "slices", name: "Sensu" },
        { id: "film", name: "Emaki" }
    ]
    readonly property string designName: (root.designs.find(d => d.id === root.design) ?? root.designs[0]).name
    property string colorFilter: ""     // familia de color elegida ("" = todas)
    property var colors: ({})           // ruta -> color dominante (#rrggbb)
    property bool coloring: false       // analizando colores en segundo plano
    property string typeFilter: "all"   // all | pic | vid | we
    property bool favoriteOnly: false   // true = solo los favoritos
    property var favorites: []          // fondos marcados con corazón
    property string searchText: ""      // texto de la búsqueda por nombre
    property bool recentOnly: false     // true = solo los últimos fondos aplicados
    property var recents: []            // últimos fondos aplicados (el más nuevo primero)
    property var history: []            // para «fondo anterior» (el último es el más reciente)
    property var excluded: []           // fondos apagados: no entran en la rotación ni en Super+W

    // Rotación automática (corre aunque el selector esté cerrado)
    property bool rotating: false
    property double lastKdeScheme: 0
    property int intervalSeconds: 60    // entre 5 s y 1 h
    property real burn: 1               // 1 = recién empezó · 0 = toca cambiar
    property double lastChange: 0       // para detectar giro rápido o tecla mantenida
    readonly property string intervalLabel: {
        const t = root.intervalSeconds;
        if (t < 60) return t + " s";
        if (t === 3600) return "1 h";
        const m = Math.floor(t / 60);
        return t % 60 === 0 ? m + " min" : m + " min " + (t % 60) + " s";
    }

    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/tatsu"
    readonly property string cacheDir: Quickshell.env("HOME") + "/.cache/tatsu"

    // Familias de color para las franjas
    readonly property var families: [
        { id: "rojo", name: "Rojo", color: "#e5484d" },
        { id: "naranja", name: "Naranja", color: "#f08a24" },
        { id: "amarillo", name: "Amarillo", color: "#f2c94c" },
        { id: "verde", name: "Verde", color: "#3fb950" },
        { id: "turquesa", name: "Turquesa", color: "#22d3c5" },
        { id: "azul", name: "Azul", color: "#3b82f6" },
        { id: "violeta", name: "Violeta", color: "#8b5cf6" },
        { id: "rosa", name: "Rosa", color: "#ec6bb0" },
        { id: "blanco", name: "Blanco", color: "#f1f1f1" },
        { id: "gris", name: "Gris", color: "#8a8a8a" },
        { id: "negro", name: "Negro", color: "#1b1b1b" }
    ]

    // Cuántas imágenes tiene cada familia (entre las analizadas)
    readonly property var familyCounts: {
        const counts = {};
        root.typed.forEach(path => {
            const f = root.familyOf(root.colors[path]);
            if (f !== "") counts[f] = (counts[f] || 0) + 1;
        });
        return counts;
    }

    function familyOf(hex) {
        if (!hex || hex.length < 7) return "";
        const r = parseInt(hex.slice(1, 3), 16) / 255, g = parseInt(hex.slice(3, 5), 16) / 255, b = parseInt(hex.slice(5, 7), 16) / 255;
        const max = Math.max(r, g, b), min = Math.min(r, g, b), d = max - min;
        const l = (max + min) / 2;
        const s = d === 0 ? 0 : d / (1 - Math.abs(2 * l - 1));
        if (l < 0.09) return "negro";
        if (l > 0.92) return "blanco";
        if (s < 0.14) return l < 0.22 ? "negro" : l > 0.8 ? "blanco" : "gris";
        let h;
        if (d === 0) h = 0;
        else if (max === r) h = 60 * (((g - b) / d + 6) % 6);
        else if (max === g) h = 60 * ((b - r) / d + 2);
        else h = 60 * ((r - g) / d + 4);
        if (h < 15 || h >= 345) return "rojo";
        if (h < 40) return "naranja";
        if (h < 70) return "amarillo";
        if (h < 165) return "verde";
        if (h < 200) return "turquesa";
        if (h < 255) return "azul";
        if (h < 290) return "violeta";
        return "rosa";
    }

    function setDesign(id) {
        if (root.design === id || !root.designs.some(d => d.id === id)) return;
        root.design = id;
        root.save("design", id);
    }

    function nextDesign() {
        const at = root.designs.findIndex(d => d.id === root.design);
        root.setDesign(root.designs[(at + 1) % root.designs.length].id);
    }

    function setType(type) {
        root.typeFilter = type;
        root.save("typefilter", type);
        if (type === "we") root.ensureWe();
    }

    function toggleFavorite(path) {
        if (path === "") return;
        const at = root.favorites.indexOf(path);
        if (at >= 0) root.favorites = root.favorites.filter(p => p !== path);
        else root.favorites = root.favorites.concat([path]);
        root.save("favorites", root.favorites.join("\n"));
    }

    FileView {
        path: root.stateDir + "/favoriteonly"
        printErrors: false
        onLoaded: root.favoriteOnly = text().trim() === "1"
    }

    function toggleFavoriteOnly() {
        root.favoriteOnly = !root.favoriteOnly;
        root.save("favoriteonly", root.favoriteOnly ? "1" : "0");
    }

    FileView {
        path: root.stateDir + "/recentonly"
        printErrors: false
        onLoaded: root.recentOnly = text().trim() === "1"
    }

    function toggleRecent() {
        root.recentOnly = !root.recentOnly;
        root.save("recentonly", root.recentOnly ? "1" : "0");
    }

    function toggleColor(id) {
        root.colorFilter = root.colorFilter === id ? "" : id;
        root.save("colorfilter", root.colorFilter);
    }

    // Último fondo aplicado (para que Super+W siga desde ahí tras reiniciar)
    FileView {
        path: root.stateDir + "/wallpaper"
        printErrors: false
        onLoaded: {
            if (root.current === "") root.current = text().trim();
            // Fondo de Wallpaper Engine: Plasma no lo dibuja solo al iniciar sesión
            if (root.current.indexOf("/workshop/content/431960/") !== -1) {
                // El daemon arranca ya; mientras tanto Plasma termina de cargar
                Quickshell.execDetached(["sh", "-c",
                    "busctl --user status org.waywallen.waywallen.Daemon >/dev/null 2>&1 || "
                    + "{ command -v waywallen >/dev/null && nohup waywallen --no-ui --no-tray >/dev/null 2>&1 & }"]);
                weBoot.restart();
            }
        }
    }

    FileView {
        path: root.stateDir + "/colorfilter"
        printErrors: false
        onLoaded: root.colorFilter = text().trim()
    }

    // Colores ya calculados: una línea por imagen "ruta<TAB>#rrggbb"
    FileView {
        id: colorCache
        path: root.cacheDir + "/colors.tsv"
        printErrors: false
        onLoaded: {
            const map = {};
            text().split("\n").forEach(line => {
                const tab = line.lastIndexOf("\t");
                if (tab > 0) map[line.slice(0, tab)] = line.slice(tab + 1).trim();
            });
            root.colors = map;
            if (root.colorsPending) {
                root.colorsPending = false;
                root.analyze();
            }
        }
    }

    // Calcula el color dominante (matugen) de los fondos que faltan, una sola vez.
    // De los videos se analiza su miniatura.
    property bool colorsPending: false

    function analyze() {
        if (colorJob.running) {
            root.colorsPending = true;
            return;
        }
        const pairs = [];
        root.everything.forEach(path => {
            if (path in root.colors) return;
            const input = root.isVideo(path) ? root.thumbs[path] : path;
            if (input) pairs.push(path, input);
        });
        if (pairs.length === 0) return;
        root.coloring = true;
        colorJob.command = ["sh", "-c",
            "d=$1; shift; mkdir -p \"$d\"; export RYU_CACHE=\"$d/colors.tsv\"; "
            + "printf '%s\\0' \"$@\" | xargs -0 -n 2 -P 4 sh -c "
            + "'hex=$(matugen image \"$2\" --dry-run --json hex --source-color-index 0 2>/dev/null | grep -A3 \"\\\"source_color\\\"\" | grep -o \"#[0-9a-fA-F]\\{6\\}\" | head -n 1); "
            + "[ -n \"$hex\" ] && printf \"%s\\t%s\\n\" \"$1\" \"$hex\" >> \"$RYU_CACHE\"' sh",
            "sh", root.cacheDir].concat(pairs);
        colorJob.running = true;
    }

    Process {
        id: colorJob
        onExited: {
            root.coloring = false;
            colorCache.reload();
        }
    }

    // ---------- Miniaturas ----------
    // Se generan una sola vez en ~/.cache/tatsu/thumbs/ (se rehacen si la
    // imagen cambia). Mientras no estén, o sin vipsthumbnail, se usa la original.

    property var thumbs: ({})           // ruta original -> ruta de su miniatura
    property var thumbsFound: []        // [original, miniatura] aún sin publicar
    property var thumbNames: ({})       // miniatura -> original
    property bool thumbsPending: false  // hubo cambios mientras se generaban

    function isVideo(path) {
        return /\.(mp4|webm|mkv|mov)$/i.test(path || "");
    }

    // Fondo de Wallpaper Engine (la ruta es la de su vista previa)
    function isWe(path) {
        return root.weSet[path] === true;
    }

    // Nombre que se muestra y se busca: el título si es de Wallpaper Engine, si no el archivo
    function nameOf(path) {
        return root.weTitles[path] || (path || "").slice((path || "").lastIndexOf("/") + 1);
    }

    function fileUrl(path) {
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    // Lo que deben mostrar los diseños del selector
    // (un video sin miniatura todavía no muestra nada)
    function imageUrl(path) {
        if (!path) return "";
        const file = root.thumbs[path] || (root.isVideo(path) ? "" : path);
        return file === "" ? "" : root.fileUrl(file);
    }

    function thumbPath(path) {
        return root.cacheDir + "/thumbs/" + Qt.md5(path) + ".jpg";
    }

    // Crea la miniatura ($2) de $1: imagen con vipsthumbnail, video con ffmpeg
    // (cuadro del segundo 1, o el primero si el video es más corto)
    readonly property string makeOne: "if [ ! -s \"$2\" ] || [ \"$1\" -nt \"$2\" ]; then "
        + "case \"$1\" in *.[mM][pP]4|*.[wW][eE][bB][mM]|*.[mM][kK][vV]|*.[mM][oO][vV]) "
        + "for at in 1 0; do ffmpeg -nostdin -v error -y -ss $at -i \"$1\" -frames:v 1 "
        + "-vf \"scale=-2:'min(540,ih)'\" -q:v 3 \"$2.tmp.jpg\" 2>/dev/null; [ -s \"$2.tmp.jpg\" ] && break; done ;; "
        + "*) vipsthumbnail \"$1\" --size 'x540>' -o \"$2.tmp.jpg[Q=85]\" 2>/dev/null ;; esac; "
        + "[ -s \"$2.tmp.jpg\" ] && mv -f \"$2.tmp.jpg\" \"$2\" || exit 0; fi; printf '%s\\n' \"$2\""

    function makeThumbs() {
        if (thumbJob.running) {
            root.thumbsPending = true;
            return;
        }
        if (root.everything.length === 0) return;
        const dir = root.cacheDir + "/thumbs";
        const names = {};
        const pairs = [];
        root.everything.forEach(path => {
            const thumb = root.thumbPath(path);
            names[thumb] = path;
            pairs.push(path, thumb);
        });
        root.thumbNames = names;
        thumbJob.command = ["sh", "-c",
            "d=$1; one=$2; shift 2; mkdir -p \"$d\"; "
            + "printf '%s\\0' \"$@\" | xargs -0 -n 2 -P 4 sh -c \"$one\" sh",
            "sh", dir, root.makeOne].concat(pairs);
        thumbJob.running = true;
    }

    // Publica por tandas para no redibujar con cada archivo
    function publishThumbs() {
        if (root.thumbsFound.length === 0) return;
        const map = Object.assign({}, root.thumbs);
        root.thumbsFound.forEach(pair => map[pair[0]] = pair[1]);
        root.thumbsFound = [];
        root.thumbs = map;
    }

    Timer {
        id: thumbBatch
        interval: 400
        onTriggered: root.publishThumbs()
    }

    Process {
        id: thumbJob
        stdout: SplitParser {
            onRead: line => {
                const path = root.thumbNames[line];
                if (!path || root.thumbs[path] === line) return;
                root.thumbsFound.push([path, line]);
                if (!thumbBatch.running) thumbBatch.start();
            }
        }
        onExited: {
            root.publishThumbs();
            root.analyze();     // los videos se analizan cuando ya tienen miniatura
            if (root.thumbsPending) {
                root.thumbsPending = false;
                root.makeThumbs();
            }
        }
    }

    // Al arrancar lee las carpetas para que Super+W y la rotación funcionen sin abrir el selector
    Timer {
        running: true
        interval: 700
        onTriggered: root.refresh()
    }


    // Carpetas en uso: las marcadas que siguen en la lista (si no hay, la primera)
    readonly property var activeFolders: {
        const marked = root.selected.filter(path => root.sources.indexOf(path) >= 0);
        if (marked.length > 0) return marked;
        return root.sources.length > 0 ? [root.sources[0]] : [];
    }
    readonly property var folderPaths: root.activeFolders

    // Tipos de archivo que reconoce: imágenes y videos
    readonly property string fileTypes: "\\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' "
        + "-o -iname '*.mp4' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.mov' \\)"
    readonly property string findFiles: "find -L \"$@\" -type f " + root.fileTypes

    readonly property string toggleDesktop: "qdbus6 org.kde.kglobalaccel /component/kwin invokeShortcut 'Show Desktop'"
    FileView {
        path: root.stateDir + "/sources"
        printErrors: false
        onLoaded: root.sources = text().split("\n").filter(line => line !== "")
    }

    FileView {
        path: root.stateDir + "/folders"
        printErrors: false
        onLoaded: root.selected = text().split("\n").filter(line => line !== "")
    }

    FileView {
        path: root.stateDir + "/favorites"
        printErrors: false
        onLoaded: root.favorites = text().split("\n").filter(line => line !== "")
    }

    FileView {
        path: root.stateDir + "/typefilter"
        printErrors: false
        onLoaded: {
            const type = text().trim();
            root.typeFilter = type === "pic" || type === "vid" || type === "we" ? type : "all";
        }
    }

    FileView {
        path: root.stateDir + "/recents"
        printErrors: false
        onLoaded: {
            root.recents = text().split("\n").filter(line => line !== "");
            root.history = root.recents.slice(1).reverse();
        }
    }

    FileView {
        path: root.stateDir + "/excluded"
        printErrors: false
        onLoaded: root.excluded = text().split("\n").filter(line => line !== "")
    }

    FileView {
        path: root.stateDir + "/design"
        printErrors: false
        onLoaded: {
            const id = text().trim();
            if (root.designs.some(d => d.id === id)) root.design = id;
        }
    }

    FileView {
        path: root.stateDir + "/shuffle"
        printErrors: false
        onLoaded: root.shuffle = text().trim() === "1"
    }

    FileView {
        path: root.stateDir + "/rotation"
        printErrors: false
        onLoaded: {
            const parts = text().trim().split(" ");
            root.rotating = parts[0] === "1";
            const seconds = parseInt(parts[1]);
            if (seconds >= 5 && seconds <= 3600) root.intervalSeconds = seconds;
            root.restartBurn();
        }
    }

    function save(file, content) {
        Quickshell.execDetached(["sh", "-c", "mkdir -p \"$1\"; printf '%s' \"$3\" > \"$1/$2\"", "sh", root.stateDir, file, content]);
    }

    // Engranaje del selector: abre Waywallen y al cerrarlo vuelve al selector.
    // Sin Waywallen abre los Ajustes de Tatsu.
    function openWaywallen() {
        if (waywallenProc.running) return;
        root.close();
        waywallenProc.running = true;
    }
    Process {
        id: waywallenProc
        command: ["bash", Quickshell.shellPath("scripts/ryu-waywallen")]
        onExited: (code, status) => {
            if (code === 0) root.open();
            else SettingsPanel.open("");
        }
    }

    function toggle() {
        if (root.shown) root.close();
        else root.open();
    }

    function open() {
        if (root.shown || query.running) return;
        root.weTried = false;
        root.refresh();
        query.running = true;
        root.prepare();
    }

    // Vuelve a leer imágenes y carpetas
    function refresh() {
        if (scan.running) return;
        folderScan.running = root.sources.length > 0;
        if (root.folderPaths.length === 0) {
            root.allImages = [];
            root.weItems = [];
            root.weTitles = {};
            root.folders = [];
            root.loading = false;
            root.seekWe();
            return;
        }
        root.loading = true;
        scan.running = true;
    }

    function close() {
        if (!root.shown) return;
        root.shown = false;
        root.pickerOpen = false;
        if (root.restoreWindows)
            Quickshell.execDetached(["sh", "-c", "[ \"$(qdbus6 org.kde.KWin /KWin org.kde.KWin.showingDesktop)\" = true ] && " + root.toggleDesktop]);
        root.restoreWindows = false;
    }

    // ---------- Carpetas ----------

    // Marca o desmarca una carpeta (siempre queda al menos una)
    function toggleFolder(path) {
        const list = root.activeFolders.slice();
        const at = list.indexOf(path);
        if (at >= 0) {
            if (list.length === 1) return;
            list.splice(at, 1);
        } else {
            list.push(path);
        }
        root.selected = list;
        root.save("folders", list.join("\n"));
        root.refresh();
    }

    // Quita una carpeta de la lista (no borra nada del disco)
    function removeFolder(path) {
        root.sources = root.sources.filter(p => p !== path);
        root.selected = root.selected.filter(p => p !== path);
        root.save("sources", root.sources.join("\n"));
        root.save("folders", root.selected.join("\n"));
        root.refresh();
    }

    function addFolder() {
        root.pickerOpen = true;
    }

    function closePicker() {
        root.pickerOpen = false;
    }

    // Agrega la carpeta elegida en el explorador
    function addSource(path) {
        if (path === "") return;
        if (root.sources.indexOf(path) < 0) {
            root.sources = root.sources.concat([path]);
            root.save("sources", root.sources.join("\n"));
        }
        // La carpeta nueva queda marcada junto a las que ya lo estaban
        if (root.selected.indexOf(path) < 0) {
            root.selected = root.activeFolders.filter(p => p !== path).concat([path]);
            root.save("folders", root.selected.join("\n"));
        }
        root.refresh();
    }

    // ---------- Rotación ----------

    function saveRotation() {
        root.save("rotation", (root.rotating ? "1" : "0") + " " + root.intervalSeconds);
    }

    function toggleRotation() {
        root.rotating = !root.rotating;
        root.saveRotation();
        root.restartBurn();
    }

    // Paso según el tiempo: 1 s hasta 1 min · 10 s hasta 10 min · 1 min después
    function stepFor(seconds) {
        return seconds < 60 ? 1 : seconds < 600 ? 10 : 60;
    }

    // Cambia el tiempo: delta > 0 = más. Si se repite rápido, avanza de a 5 pasos
    function changeInterval(delta) {
        const now = Date.now();
        const steps = now - root.lastChange < 160 ? 5 : 1;
        root.lastChange = now;
        let t = root.intervalSeconds;
        for (let i = 0; i < steps; i++) {
            if (delta > 0) t = Math.min(3600, t + root.stepFor(t));
            else t = Math.max(5, t - root.stepFor(t - 1));
        }
        if (t === root.intervalSeconds) return;
        root.intervalSeconds = t;
        root.saveRotation();
        root.restartBurn();
    }

    function restartBurn() {
        burner.stop();
        root.burn = 1;
        if (root.rotating) burner.start();
    }

    // La mecha: baja de 1 a 0 y al llegar cambia el fondo
    NumberAnimation {
        id: burner
        target: root
        property: "burn"
        from: 1
        to: 0
        duration: root.intervalSeconds * 1000
        onFinished: {
            root.next();
            burner.restart();
        }
    }

    // Apaga o vuelve a activar un fondo para la rotación
    function toggleExcluded(path) {
        if (path === "") return;
        const at = root.excluded.indexOf(path);
        if (at >= 0) root.excluded = root.excluded.filter(p => p !== path);
        else root.excluded = root.excluded.concat([path]);
        root.save("excluded", root.excluded.join("\n"));
    }

    function toggleShuffle() {
        root.shuffle = !root.shuffle;
        root.save("shuffle", root.shuffle ? "1" : "0");
    }

    // ---------- Aplicar fondo ----------

    // Videos: los reproduce el complemento Smart Video Wallpaper Reborn
    readonly property string videoPlugin: "luisbocanegra.smart.video.wallpaper.reborn"

    // Guion para Plasma: pone ese único video, en bucle, en todos los escritorios
    function videoScript(path) {
        const url = "file://" + path.replace(/%/g, "%25").replace(/#/g, "%23").replace(/\?/g, "%3F");
        const list = JSON.stringify([{ filename: url, enabled: true }]);
        return "desktops().forEach(function (d) {"
            + " d.wallpaperPlugin = " + JSON.stringify(root.videoPlugin) + ";"
            + " d.currentConfigGroup = ['Wallpaper', " + JSON.stringify(root.videoPlugin) + ", 'General'];"
            + " d.writeConfig('VideoUrls', " + JSON.stringify(list) + ");"
            + " d.writeConfig('ChangeWallpaperMode', 0);"
            + " d.reloadConfig();"
            + " });";
    }

    // Cada fondo deja restos de los colores viejos: se limpian 3 s después de
    // aplicar los colores nuevos, en vez de esperar a que se acumulen (5.7)
    Timer {
        id: cleanTimer
        interval: 3000
        onTriggered: gc()
    }

    // Si se elige otro fondo mientras se aplica uno, queda en espera
    function apply(path, goingBack) {
        // Se recuerda el que estaba, para poder volver
        if (!goingBack && root.current !== "" && root.current !== path)
            root.history = root.history.concat([root.current]).slice(-50);
        root.current = path;
        // Recientes: máximo 20. Si se está viendo la lista, no se reordena al elegir
        if (!root.recentOnly || root.recents.indexOf(path) < 0) {
            root.recents = [path].concat(root.recents.filter(p => p !== path)).slice(0, 20);
            root.save("recents", root.recents.join("\n"));
        }
        if (root.rotating) root.restartBurn();
        if (setter.running) {
            root.queued = path;
            return;
        }
        const remember = "mkdir -p \"$HOME/.local/state/tatsu\"; printf '%s' \"$1\" > \"$HOME/.local/state/tatsu/wallpaper\"; ";
        const weTool = Quickshell.shellDir + "/sistema/sync-fondo/ryu-we-aplicar.sh";
        setter.command = root.isWe(path)
            // Wallpaper Engine: lo dibuja Waywallen (el plugin de Plasma se pone solo la primera vez)
            ? ["sh", "-c", remember + "sh \"$2\" \"$1\" \"$3\"", "sh", path, weTool, root.weActive ? "" : root.weScript()]
            : root.isVideo(path)
            ? ["sh", "-c", remember
                // El complemento a veces no se entera de un cambio estando activo (p. ej.
                // tras usar la ventana de KDE). Por eso se arranca de nuevo: primero un
                // cuadro del video como imagen y enseguida el video.
                + "id=" + root.videoPlugin + "; "
                + "if [ -d \"$HOME/.local/share/plasma/wallpapers/$id\" ] || [ -d \"/usr/share/plasma/wallpapers/$id\" ]; then "
                + "mkdir -p \"${3%/*}\"; sh -c \"$4\" sh \"$1\" \"$3\" >/dev/null; "
                + "[ -s \"$3\" ] && plasma-apply-wallpaperimage \"$3\" >/dev/null && sleep 0.5; "
                + "qdbus6 org.kde.plasmashell /PlasmaShell org.kde.PlasmaShell.evaluateScript \"$2\" >/dev/null; "
                + "else notify-send 'Tatsu' 'Para fondos de video instala el complemento Smart Video Wallpaper Reborn'; fi",
                "sh", path, root.videoScript(path), root.thumbPath(path), root.makeOne]
            : ["sh", "-c", remember + "plasma-apply-wallpaperimage \"$1\" >/dev/null", "sh", path];
        root.weActive = root.isWe(path);
        setter.running = true;
        colorDelay.restart();
    }

    // Guion para Plasma: pone el plugin de Waywallen en todos los escritorios
    readonly property string wePlugin: "org.waywallen.kde"
    function weScript() {
        return "desktops().forEach(function (d) {"
            + " d.wallpaperPlugin = " + JSON.stringify(root.wePlugin) + ";"
            + " d.reloadConfig();"
            + " });";
    }

    // ---------- Wallpaper Engine: carpetas de Steam ----------

    // Al activar el filtro WE sin ningún fondo, busca el Workshop de Steam y lo agrega solo
    function ensureWe() {
        if (root.weItems.length > 0 || weDetect.running) return;
        root.weQuiet = false;
        weDetect.running = true;
    }

    // Lo mismo cada vez que se abre el selector con WE puesto: así aparecen solos
    // cuando Steam termina de bajarlos. Una vez por apertura y sin aviso.
    property bool weQuiet: false
    property bool weTried: false
    function seekWe() {
        if (root.typeFilter !== "we" || root.weItems.length > 0 || root.weTried || weDetect.running) return;
        root.weTried = true;
        root.weQuiet = true;
        weDetect.running = true;
    }

    // Agrega varias carpetas de una vez (una sola lectura al final)
    function addSources(paths) {
        let sources = root.sources.slice();
        let selected = root.activeFolders.slice();
        paths.forEach(path => {
            if (path === "") return;
            if (sources.indexOf(path) < 0) sources.push(path);
            if (selected.indexOf(path) < 0) selected.push(path);
        });
        root.sources = sources;
        root.selected = selected;
        root.save("sources", sources.join("\n"));
        root.save("folders", selected.join("\n"));
        root.refresh();
    }

    // Al iniciar sesión: vuelve a poner el fondo de WE (arranca Waywallen y lo aplica)
    Timer {
        id: weBoot
        interval: 500
        repeat: false
        onTriggered: {
            // Plasma ya conserva el plugin de Waywallen: sin guion no hay pausa de 1,2 s
            Quickshell.execDetached(["sh", Quickshell.shellDir + "/sistema/sync-fondo/ryu-we-aplicar.sh",
                root.current, ""]);
            root.weActive = true;
        }
    }

    Process {
        id: weDetect
        command: ["sh", Quickshell.shellDir + "/sistema/sync-fondo/ryu-we-buscar.sh"]
        stdout: StdioCollector {
            onStreamFinished: {
                const found = text.split("\n").filter(line => line !== "");
                if (found.length > 0) root.addSources(found);
                else if (!root.weQuiet) Quickshell.execDetached(["notify-send", "Tatsu",
                    "Steam todavía no tiene fondos de Wallpaper Engine. Cuando los baje, aparecerán solos."]);
            }
        }
    }

    Process {
        id: setter
        onExited: {
            const next = root.queued;
            root.queued = "";
            if (next !== "") root.apply(next);
        }
    }

    // Vuelve a sacar los colores (al cambiar el esquema en Ajustes)
    function repaint() {
        if (root.current !== "") colorDelay.restart();
    }

    // Los colores cambian cuando termina el fundido del fondo
    // (si se pasan varios seguidos, solo se calcula el último)
    Timer {
        id: colorDelay
        interval: 1100
        onTriggered: {
            if (painter.running) {
                colorDelay.restart();
                return;
            }
            // matugen con respaldo de índice (si la imagen tiene pocos colores)
            const tool = Quickshell.shellDir + "/sistema/sync-fondo/ryu-matugen.sh";
            const options = [Theme.matugenScheme, String(Theme.colorIndex)];
            // De un video, los colores salen de su miniatura (se crea si falta)
            painter.command = root.isVideo(root.current)
                ? ["sh", "-c", "mkdir -p \"${2%/*}\"; sh -c \"$3\" sh \"$1\" \"$2\" >/dev/null; "
                    + "img=$2; tool=$4; shift 4; exec \"$tool\" \"$img\" \"$@\"",
                    "sh", root.current, root.thumbPath(root.current), root.makeOne, tool].concat(options)
                : [tool, root.current].concat(options);
            painter.running = true;
        }
    }

    Process {
        id: painter
        onExited: {
            cleanTimer.restart();
            // Sin rotación se aplica siempre; con rotación, como máximo una vez por minuto
            // (cada cambio de esquema repinta las apps y causa un destello)
            const ahora = Date.now();
            if (!root.rotating || ahora - root.lastKdeScheme >= 60000) {
                root.lastKdeScheme = ahora;
                kdeScheme.command = [Quickshell.shellDir + "/sistema/sync-fondo/ryu-esquema-kde.sh"];
                kdeScheme.running = true;
            }
        }
    }

    Process {
        id: kdeScheme
    }

    // Pasa al siguiente fondo (en orden o al azar), sin abrir el selector
    function next() {
        const list = root.images;
        const pool = list.filter(path => root.excluded.indexOf(path) < 0);
        if (pool.length === 0) return;
        if (root.shuffle) {
            const others = pool.filter(path => path !== root.current);
            const from = others.length > 0 ? others : pool;
            root.apply(from[Math.floor(Math.random() * from.length)]);
            return;
        }
        const n = list.length;
        const at = list.indexOf(root.current);
        for (let i = 1; i <= n; i++) {
            const path = list[((at + i) % n + n) % n];
            if (root.excluded.indexOf(path) < 0) {
                root.apply(path);
                return;
            }
        }
    }

    // Vuelve al fondo que estaba antes; cada vez retrocede uno más
    function previous() {
        const list = root.history.slice();
        while (list.length > 0) {
            const path = list.pop();
            if (path === root.current || root.everything.indexOf(path) < 0) continue;
            root.history = list;
            root.apply(path, true);
            return;
        }
        root.history = list;
    }

    // Rotación desde el teclado, con aviso
    function rotationKey() {
        root.toggleRotation();
        Quickshell.execDetached(["notify-send", "Tatsu", root.rotating
            ? "Rotación de fondos encendida · cada " + root.intervalLabel
            : "Rotación de fondos apagada"]);
    }

    // ---------- Lectura de imágenes ----------

    Process {
        id: scan
        command: ["sh", Quickshell.shellDir + "/sistema/sync-fondo/ryu-we-escanear.sh"].concat(root.folderPaths)
        stdout: StdioCollector {
            onStreamFinished: {
                // «I<tab>ruta» = imagen o video · «W<tab>vista previa<tab>título» = fondo de Wallpaper Engine
                const images = [];
                const we = [];
                const titles = {};
                text.split("\n").forEach(line => {
                    if (line.startsWith("I\t")) {
                        images.push(line.slice(2));
                    } else if (line.startsWith("W\t")) {
                        const parts = line.slice(2).split("\t");
                        we.push(parts[0]);
                        if (parts[1]) titles[parts[0]] = parts[1];
                    }
                });
                root.allImages = images;
                root.weItems = we;
                root.weTitles = titles;
                root.loading = false;
                root.analyze();
                root.makeThumbs();
                root.seekWe();
            }
        }
    }

    // Cuántas imágenes tiene cada carpeta agregada
    Process {
        id: folderScan
        command: ["sh", "-c",
            "for d in \"$@\"; do n=$(find -L \"$d\" -type f " + root.fileTypes + " 2>/dev/null | wc -l); "
            + "printf '%s\\t%s\\n' \"$n\" \"$d\"; done",
            "sh"].concat(root.sources)
        stdout: StdioCollector {
            onStreamFinished: {
                root.folders = text.split("\n").filter(line => line !== "").map(line => {
                    const tab = line.indexOf("\t");
                    const path = line.slice(tab + 1);
                    return { count: parseInt(line.slice(0, tab)), path: path, name: path.split("/").filter(x => x !== "").pop() };
                });
            }
        }
    }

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

    IpcHandler {
        target: "wallpaper"
        function toggle(): void { root.toggle(); }
        function next(): void { root.next(); }
        function previous(): void { root.previous(); }
        function rotation(): void { root.rotationKey(); }
    }
}
