pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Ajustes (estado del panel)
//  Se abre con el logo de la barra, con el engranaje del
//  selector de fondos o con:
//    qs -p <carpeta> ipc call settings toggle
//  Los cambios quedan en un borrador (draft) que solo ve la
//  vista previa. "Aplicar" los guarda en settings.json.
// ============================================================

Singleton {
    id: root

    property bool shown: false
    // La ventana se crea al abrir y se libera 15 s después de cerrarla (5.6).
    // Se prepara ANTES de poner shown = true: así su animación de entrada no cambia.
    property bool kdeOpen: false     // hay un módulo de KDE abierto desde Ajustes
    property bool needed: false
    function prepare() {
        root.needed = true;
        releaseTimer.restart();
    }
    onShownChanged: releaseTimer.restart()
    onKdeOpenChanged: releaseTimer.restart()
    Timer {
        id: releaseTimer
        interval: 15000
        onTriggered: if (!root.shown && !root.kdeOpen) root.needed = false
    }
    property string screenName: ""
    property string section: "appearance"
    property bool asking: false          // pregunta al cerrar con cambios
    property bool helping: false         // ventana de ayuda

    // ---------- Borrador ----------
    property var draft: ({})
    readonly property bool dirty: Object.keys(root.draft).length > 0

    function pick(name, saved) {
        return root.draft[name] !== undefined ? root.draft[name] : saved;
    }
    function savedValue(name) {
        return ({
            "appearance.motif": Theme.motif,
            "appearance.surfaceStyle": Theme.surfaceStyle,
            "appearance.matugenScheme": Theme.matugenScheme,
            "appearance.barOpacity": Theme.barOpacitySetting,
            "appearance.barTintPercent": Theme.barTintPercent,
            "appearance.panelOpacity": Theme.panelOpacityPercent,
            "appearance.levelBarStyle": Theme.levelBarStyle,
            "appearance.blurStrength": Theme.blurStrength,
            "windows.borderWidth": Theme.windowBorder,
            "bar.design": Theme.barDesign,
            "bar.position": Theme.barPosition,
            "bar.height": Theme.size.barHeight,
            "bar.motifIconSize": Theme.size.motifIcon,
            "bar.systemIconSize": Theme.size.systemIcon,
            "bar.frameThickness": Theme.size.frame,
            "bar.gap": Theme.size.barGap,
            "workspaces.alwaysVisible": Theme.wsAlwaysVisible,
            "workspaces.screenRanges": Theme.wsScreenRanges,
            "fonts.mode": Theme.font.textMode,
            "fonts.ui": Theme.font.ui,
            "fonts.scale": Math.round(Theme.font.textScale * 100),
                "fonts.bold": Theme.font.textBold,
                "fonts.italic": Theme.font.textItalic,
                "fonts.spacing": Theme.font.textSpacing,
                "clock.format": Theme.clockFormat,
                "clock.leadingZero": Theme.clockLeadingZero,
                "clock.suffix": Theme.clockSuffix,
                "clock.showYear": Theme.clockShowYear,
                "clock.longDate": Theme.clockLongDate,
                "weather.city": Theme.weatherCity,
                "weather.latitude": Theme.weatherLatitude,
                "weather.longitude": Theme.weatherLongitude,
                "weather.timezone": Theme.weatherTimezone,
                "notifications.timeout": Theme.notifTimeout,
                "osd.hideDelay": Theme.osdHideDelay,
                "desktop.launcherStyle": Launcher.style,
                "desktop.wallpaperDesign": Wallpapers.design,
                "dock.settingsButton": Theme.dockSettings.settingsButton,
                "dock.magnify": Theme.dockSettings.magnify,
                "dock.show": Theme.dockSettings.show,
                "dock.position": Theme.dockSettings.position,
                "dock.alignment": Theme.dockSettings.alignment,
                "dock.iconSize": Theme.dockSettings.iconSize,
                "dock.itemSpacing": Theme.dockSettings.itemSpacing,
                "dock.padding": Theme.dockSettings.padding,
                "dock.margin": Theme.dockSettings.margin,
                "dock.showBackground": Theme.dockSettings.showBackground,
                "dock.showBorder": Theme.dockSettings.showBorder,
                "dock.indicator": Theme.dockSettings.indicator,
                "dock.launchStyle": Theme.dockSettings.launchStyle,
                "dock.poof": Theme.dockSettings.poof,
                "dock.showLabels": Theme.dockSettings.showLabels,
                "dock.autoHide": Theme.dockSettings.autoHide,
                "dock.hideInGaming": Theme.dockSettings.hideInGaming,
                "dock.reserveSpace": Theme.dockSettings.reserveSpace
        })[name];
    }
    function same(a, b) {
        return (typeof a === "object" && a !== null) ? JSON.stringify(a) === JSON.stringify(b) : a === b;
    }
    function stage(name, value) {
        const next = Object.assign({}, root.draft);
        if (root.same(value, root.savedValue(name))) delete next[name];
        else next[name] = value;
        root.draft = next;
    }

    // Una ciudad del buscador: se guardan sus 4 datos juntos
    function stageCity(item) {
        root.stage("weather.city", item.name);
        root.stage("weather.latitude", item.latitude);
        root.stage("weather.longitude", item.longitude);
        root.stage("weather.timezone", item.timezone);
    }

    readonly property string motif: root.pick("appearance.motif", Theme.motif)
    readonly property string surfaceStyle: root.pick("appearance.surfaceStyle", Theme.surfaceStyle)
    readonly property string matugenScheme: root.pick("appearance.matugenScheme", Theme.matugenScheme)
    readonly property int barTintPercent: root.pick("appearance.barTintPercent", Theme.barTintPercent)
    readonly property int panelOpacityPercent: root.pick("appearance.panelOpacity", Theme.panelOpacityPercent)
    readonly property string levelBarStyle: root.pick("appearance.levelBarStyle", Theme.levelBarStyle)
    readonly property int blurStrength: root.pick("appearance.blurStrength", Theme.blurStrength)
    readonly property int windowBorder: root.pick("windows.borderWidth", Theme.windowBorder)
    readonly property string design: root.pick("bar.design", Theme.barDesign)
    readonly property string position: root.pick("bar.position", Theme.barPosition)
    readonly property int barHeight: root.pick("bar.height", Theme.size.barHeight)
    readonly property int motifIconSize: root.pick("bar.motifIconSize", Theme.size.motifIcon)
    readonly property int systemIconSize: root.pick("bar.systemIconSize", Theme.size.systemIcon)
    readonly property int frameThickness: root.pick("bar.frameThickness", Theme.size.frame)
    readonly property int barGap: root.pick("bar.gap", Theme.size.barGap)
    readonly property int wsAlwaysVisible: root.pick("workspaces.alwaysVisible", Theme.wsAlwaysVisible)
    readonly property var wsScreenRanges: root.pick("workspaces.screenRanges", Theme.wsScreenRanges)

    // Pantallas conectadas, en el orden en que empiezan sus escritorios
    readonly property var wsScreens: {
        const ranges = root.wsScreenRanges || ({});
        const list = [];
        for (let i = 0; i < Quickshell.screens.length; i++) {
            const n = Quickshell.screens[i].name;
            list.push({ name: n, start: ranges[n] ? ranges[n][0] : 1000 + i });
        }
        list.sort((a, b) => a.start - b.start);
        return list.map(o => o.name);
    }
    function wsCount(name) {
        const r = root.wsScreenRanges && root.wsScreenRanges[name];
        return r ? r[1] - r[0] + 1 : root.wsAlwaysVisible;
    }
    // Cambia cuántos escritorios tiene una pantalla; los rangos se encadenan
    function stageWsCount(name, n) {
        const ranges = Object.assign({}, root.wsScreenRanges);
        let start = 1;
        for (const s of root.wsScreens) {
            const c = s === name ? n : root.wsCount(s);
            ranges[s] = [start, start + c - 1];
            start += c;
        }
        root.stage("workspaces.screenRanges", ranges);
    }

    readonly property string textMode: root.pick("fonts.mode", Theme.font.textMode)
    readonly property string textFamily: root.pick("fonts.ui", Theme.font.ui)
    readonly property int textScale: root.pick("fonts.scale", Math.round(Theme.font.textScale * 100))
    readonly property bool textBold: root.pick("fonts.bold", Theme.font.textBold)
    readonly property bool textItalic: root.pick("fonts.italic", Theme.font.textItalic)
    readonly property real textSpacing: root.pick("fonts.spacing", Theme.font.textSpacing)

    readonly property string clockFormat: root.pick("clock.format", Theme.clockFormat)
    readonly property bool clockLeadingZero: root.pick("clock.leadingZero", Theme.clockLeadingZero)
    readonly property string clockSuffix: root.pick("clock.suffix", Theme.clockSuffix)
    readonly property bool clockShowYear: root.pick("clock.showYear", Theme.clockShowYear)
    readonly property string clockLongDate: root.pick("clock.longDate", Theme.clockLongDate)

    readonly property string weatherCity: root.pick("weather.city", Theme.weatherCity)
    readonly property real weatherLatitude: root.pick("weather.latitude", Theme.weatherLatitude)
    readonly property real weatherLongitude: root.pick("weather.longitude", Theme.weatherLongitude)
    readonly property string weatherTimezone: root.pick("weather.timezone", Theme.weatherTimezone)
    readonly property int notifTimeout: root.pick("notifications.timeout", Theme.notifTimeout)
    readonly property int osdHideDelay: root.pick("osd.hideDelay", Theme.osdHideDelay)
    readonly property string launcherStyle: root.pick("desktop.launcherStyle", Launcher.style)
    readonly property string wallpaperDesign: root.pick("desktop.wallpaperDesign", Wallpapers.design)
    readonly property bool dockShow: root.pick("dock.show", Theme.dockSettings.show)
    readonly property bool dockSettingsButton: root.pick("dock.settingsButton", Theme.dockSettings.settingsButton)
    readonly property int dockMagnify: root.pick("dock.magnify", Theme.dockSettings.magnify)
    // Alineacion valida segun la posicion: arriba/abajo solo Inicio; derecha Inicio o Final
    readonly property string dockAlignmentEff: {
        if (root.dockPosition === "top" || root.dockPosition === "bottom") return "start";
        if (root.dockPosition === "right" && root.dockAlignment === "center") return "start";
        return root.dockAlignment;
    }
    readonly property string dockPosition: root.pick("dock.position", Theme.dockSettings.position)
    readonly property string dockAlignment: root.pick("dock.alignment", Theme.dockSettings.alignment)
    readonly property int dockIconSize: root.pick("dock.iconSize", Theme.dockSettings.iconSize)
    readonly property int dockItemSpacing: root.pick("dock.itemSpacing", Theme.dockSettings.itemSpacing)
    readonly property int dockPadding: root.pick("dock.padding", Theme.dockSettings.padding)
    readonly property int dockMargin: root.pick("dock.margin", Theme.dockSettings.margin)
    readonly property bool dockShowBackground: root.pick("dock.showBackground", Theme.dockSettings.showBackground)
    readonly property bool dockShowBorder: root.pick("dock.showBorder", Theme.dockSettings.showBorder)
    readonly property string dockIndicator: root.pick("dock.indicator", Theme.dockSettings.indicator)
    readonly property string dockLaunchStyle: root.pick("dock.launchStyle", Theme.dockSettings.launchStyle)
    readonly property bool dockPoof: root.pick("dock.poof", Theme.dockSettings.poof)
    readonly property bool dockShowLabels: root.pick("dock.showLabels", Theme.dockSettings.showLabels)
    readonly property bool dockAutoHide: root.pick("dock.autoHide", Theme.dockSettings.autoHide)
    readonly property bool dockHideInGaming: root.pick("dock.hideInGaming", Theme.dockSettings.hideInGaming)
    readonly property bool dockReserveSpace: root.pick("dock.reserveSpace", Theme.dockSettings.reserveSpace)

    readonly property int barOpacitySetting: root.pick("appearance.barOpacity", Theme.barOpacitySetting)
    readonly property int barOpacityPercent: root.barOpacitySetting >= 0
    ? Math.min(100, root.barOpacitySetting)
    : (root.surfaceStyle === "modern" ? 95 : (root.surfaceStyle === "transparent" ? 0 : 72))
    readonly property color barColor: Theme.alpha(
        Qt.tint(Theme.background, Theme.alpha(Theme.primary, root.barTintPercent / 100)),
                                                  root.barOpacityPercent / 100)

    // Borde de la ventana activa: lo dibuja Rounded Corners (KWin)
    function applyWindowBorder(px) {
        Quickshell.execDetached(["sh", "-c", "kwriteconfig6 --file kwinrc --group Round-Corners --key OutlineThickness " + px + " && qdbus6 org.kde.KWin /Effects org.kde.kwin.Effects.reconfigureEffect kwin4_effect_shapecorners"]);
    }

    function apply() {
        const changes = root.draft;
        const own = {};
        for (const k in changes) { if (!k.startsWith("desktop.")) own[k] = changes[k]; }
        if (Object.keys(own).length > 0 && !Theme.setMany(own)) return false;
        if ("desktop.launcherStyle" in changes) Launcher.setStyle(changes["desktop.launcherStyle"]);
        if ("desktop.wallpaperDesign" in changes) Wallpapers.setDesign(changes["desktop.wallpaperDesign"]);
        root.draft = ({});
        if ("appearance.matugenScheme" in changes) Wallpapers.repaint();
        if ("windows.borderWidth" in changes) root.applyWindowBorder(changes["windows.borderWidth"]);
        if ("appearance.blurStrength" in changes && changes["appearance.blurStrength"] > 0)
            Quickshell.execDetached(["sh", "-c", "kwriteconfig6 --notify --file kwinrc --group Effect-blur --key BlurStrength " + Math.max(1, Math.round(changes["appearance.blurStrength"] * 15 / 100)) + " && qdbus6 org.kde.KWin /KWin reconfigure && qdbus6 org.kde.KWin /Effects reconfigureEffect blur"]);
        return true;
    }
    // Cambio en vivo (rueda): guarda y aplica al instante, sin Aplicar
    // Escritorios de una pantalla en vivo (los rangos se encadenan como en stageWsCount)
    function liveWsCount(name, n) {
        const ranges = Object.assign({}, root.wsScreenRanges);
        let start = 1;
        for (const s of root.wsScreens) {
            const c = s === name ? n : root.wsCount(s);
            ranges[s] = [start, start + c - 1];
            start += c;
        }
        return root.live("workspaces.screenRanges", ranges);
    }
    property double lastLive: 0
    function live(name, value) {
        root.lastLive = Date.now();
        if (name.indexOf("ws:") === 0) return root.liveWsCount(name.slice(3), value);
        if (name === "desktop.launcherStyle") { Launcher.setStyle(value); return true; }
        if (name === "desktop.wallpaperDesign") { Wallpapers.setDesign(value); return true; }
        if (name === "notif:dnd") { Notifications.setDnd(value); return true; }
        const one = {};
        one[name] = value;
        if (name === "appearance.surfaceStyle") one["appearance.barOpacity"] = -1;
        if (name in root.draft) { const next = Object.assign({}, root.draft); delete next[name]; root.draft = next; }
        const ok = Theme.setMany(one);
        if (!ok) return false;
        if (name === "bar.design") Wheel.keepHidden();
        if (name === "appearance.matugenScheme") Wallpapers.repaint();
        if (name === "windows.borderWidth") root.applyWindowBorder(value);
        if (name === "appearance.blurStrength" && value > 0)
            Quickshell.execDetached(["sh", "-c", "kwriteconfig6 --notify --file kwinrc --group Effect-blur --key BlurStrength " + Math.max(1, Math.round(value * 15 / 100)) + " && qdbus6 org.kde.KWin /KWin reconfigure && qdbus6 org.kde.KWin /Effects reconfigureEffect blur"]);
        return true;
    }
    function discard() { root.draft = ({}); }

    // Valores de fábrica de la sección abierta (se confirman con Aplicar)
    function defaults() {
        const factory = {
            "appearance": {
                "appearance.motif": "ryu", "appearance.surfaceStyle": "glass",
                "appearance.matugenScheme": "vibrant",
                "appearance.panelOpacity": 97, "appearance.levelBarStyle": "flame", "appearance.blurStrength": 50
            },
            "bar": {
                "bar.design": "ryuketsu", "bar.position": "top",
                "appearance.barOpacity": -1, "appearance.barTintPercent": 30,
                "bar.height": 45, "bar.motifIconSize": 26, "bar.systemIconSize": 25,
                "bar.frameThickness": 6, "bar.gap": 8,
                "workspaces.alwaysVisible": 5,
                "workspaces.screenRanges": { "DP-3": [1, 5], "HDMI-A-1": [6, 10] }
            },
            "dock": {
                "dock.settingsButton": true, "dock.magnify": 145, "dock.show": true, "dock.position": "left", "dock.alignment": "center",
                "dock.iconSize": 40, "dock.itemSpacing": 6, "dock.padding": 8, "dock.margin": 0,
                "dock.showBackground": true, "dock.showBorder": true, "dock.indicator": "line",
                "dock.launchStyle": "wiggle", "dock.poof": true, "dock.showLabels": false,
                "dock.autoHide": true, "dock.hideInGaming": true, "dock.reserveSpace": false
            },
            "fonts": {
                "fonts.mode": "ryu", "fonts.ui": "Space Grotesk", "fonts.scale": 100,
                "fonts.bold": false, "fonts.italic": false, "fonts.spacing": 0
            },
            "clock": {
                "clock.format": "12h", "clock.leadingZero": true, "clock.suffix": "a.m.",
                "clock.showYear": false, "clock.longDate": "hover",
                "weather.city": "Cúcuta", "weather.latitude": 7.90745,
                "weather.longitude": -72.5049, "weather.timezone": "America/Bogota"
            },
            "windows": {
                "notifications.timeout": 6, "osd.hideDelay": 2, "windows.borderWidth": 3
            },
            "desktop": {
                "desktop.launcherStyle": "rings", "desktop.wallpaperDesign": "hive"
            }
        }[root.section];
        for (const name in factory) root.stage(name, factory[name]);
    }

    // ---------- Abrir y cerrar ----------
    function open(screen) {
        if (root.shown) return;
        root.prepare();
        // Sin pantalla (atajo o barra): la que tiene el foco
        if (screen === "") {
            screenQuery.running = true;
            return;
        }
        root.screenName = screen;
        root.shown = true;
    }
    function close() {
        root.asking = false;
        root.helping = false;
        root.shown = false;
    }
    function requestClose() {
        if (root.dirty) root.asking = true;
        else root.close();
    }
    function toggle(screen) {
        if (root.shown) root.requestClose();
        else root.open(screen);
    }

    // Pregunta a KWin qué pantalla tiene el foco
    Process {
        id: screenQuery
        command: ["qdbus6", "org.kde.KWin", "/KWin", "org.kde.KWin.activeOutputName"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.screenName = this.text.trim();
                root.shown = true;
            }
        }
    }

    IpcHandler {
        target: "settings"
        function toggle(): void { root.toggle(""); }
    }
}
