pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

// Estado de la rueda de ajustes (Ryu 4.20k)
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
        onTriggered: if (!root.shown && !root.waitingShow) root.needed = false
    }
    property string screenName: ""
    property int selected: 0
    property string wantedScreen: ""
    property bool restoreWindows: false
    readonly property bool onRight: Theme.barPosition === "left"

    // true si el fondo detrás de la rueda es claro
    property bool bgLight: false
    property string lastSrc: ""        // última imagen medida (con el lado)
    property string pendingSrc: ""     // imagen que se está midiendo
    property bool measureAgain: false  // el fondo cambió mientras se medía
    property bool waitingShow: false   // la rueda espera la medida para aparecer
    property bool blockDock: root.shown || dockTimer.running

    readonly property var sections: [
        { id: "appearance", label: "Apariencia", icon: 0xF03D8 },
        { id: "bar", label: "Ryubar", icon: 0xF05B0 },
        { id: "texts", label: "Textos", icon: 0xF0284 },
        { id: "time", label: "Tiempo", icon: 0xF0150 },
        { id: "desktop", label: "Escritorio", icon: 0xF0379 },
        { id: "dock", label: "Tana Dock", icon: 0xF14DE },
        { id: "windows", label: "Ventanas y avisos", icon: 0xF009A },
        { id: "toggles", label: "Interruptores", icon: 0xF0521 },
        { id: "gaming", label: "Modo Gaming", icon: 0xF0297 },
        { id: "kde", label: "Preferencias KDE", icon: 0xF062E },
        { id: "all", label: "Todos los ajustes", icon: 0xF0493 }
    ]
    readonly property int count: root.sections.length
    readonly property string toggleDesktop: "qdbus6 org.kde.kglobalaccel /component/kwin invokeShortcut 'Show Desktop'"

    function open(screen) {
        if (root.shown || root.waitingShow || query.running) return;
        root.wantedScreen = screen;
        root.selected = 0;
        query.running = true;
        root.prepare();
    }

    function close() {
        if (!root.shown) return;
        dockTimer.restart(); root.shown = false;
        if (root.restoreWindows)
            Quickshell.execDetached(["sh", "-c", "[ \"$(qdbus6 org.kde.KWin /KWin org.kde.KWin.showingDesktop)\" = true ] && " + root.toggleDesktop]);
        root.restoreWindows = false;
    }

    function toggle(screen) {
        if (root.shown) root.close();
        else root.open(screen);
    }

    // Muestra la rueda si estaba esperando la medida del fondo.
    function releaseShow() {
        if (!root.waitingShow) return;
        root.waitingShow = false;
        showFallback.stop();
        root.shown = true;
    }

    // Mide el brillo de la franja del fondo donde sale la rueda.
    // De los videos se usa su miniatura. Devuelve true si hay que esperar
    // una medida (en curso o recién lanzada); false si ya está medido.
    function measureBg() {
        const cur = Wallpapers.current;
        if (!cur) return false;
        const src = Wallpapers.thumbs[cur] || (Wallpapers.isVideo(cur) ? "" : cur);
        if (!src) return false;
        const side = root.onRight ? "East" : "West";
        const key = src + "|" + side;
        if (measure.running) {
            root.measureAgain = true;
            return true;
        }
        if (key === root.lastSrc) return false;
        root.pendingSrc = key;
        measure.command = ["sh", "-c",
        "magick -define jpeg:size=240x240 \"$1\" -gravity \"$2\" -crop 25%x100%+0+0 +repage -resize '1x1!' -colorspace Gray -format '%[fx:mean]' info:",
        "sh", src, side];
        measure.running = true;
        return true;
    }

    Process {
        id: measure
        stdout: StdioCollector {
            onStreamFinished: {
                const v = parseFloat(text);
                if (!isNaN(v)) {
                    root.bgLight = v > 0.6;
                    root.lastSrc = root.pendingSrc;
                }
                if (root.measureAgain) {
                    root.measureAgain = false;
                    if (root.measureBg()) return;
                }
                root.releaseShow();
            }
        }
    }

    // Si el fondo cambia, se vuelve a medir (con una pequeña espera
    // para que la miniatura alcance a generarse).
    Timer {
        id: debounce
        interval: 300
        onTriggered: root.measureBg()
    }
    Connections {
        target: Wallpapers
        function onCurrentChanged() { debounce.restart(); }
        function onThumbsChanged() { debounce.restart(); }
    }
    Component.onCompleted: debounce.restart()

    // Tope de espera por la medida: a los 2 segundos aparece igual.
    Timer {
        id: showFallback
        interval: 2000
        onTriggered: root.releaseShow()
    }

    Process {
        id: query
        command: ["sh", "-c", "qdbus6 org.kde.KWin /KWin org.kde.KWin.activeOutputName; "
        + "if [ \"$(qdbus6 org.kde.KWin /KWin org.kde.KWin.showingDesktop)\" = false ]; then "
        + root.toggleDesktop + " >/dev/null; echo restore; fi"]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n");
                root.screenName = root.wantedScreen !== "" ? root.wantedScreen : (lines[0] || "").trim();
                root.restoreWindows = (lines[1] || "").trim() === "restore";
                root.waitingShow = true;
                if (root.measureBg()) showFallback.restart();
                else root.releaseShow();
            }
        }
    }

    // --- Ventanas de ajustes (botones Preferencias KDE y Todos los ajustes) ---
    // La rueda se cierra sin devolver las ventanas; vuelven al cerrar la de ajustes.
    property bool restoreAfterApp: false

    function keepHidden() { if (root.shown && root.restoreWindows) rehideTimer.restart(); }
    Timer {
        id: rehideTimer
        interval: 300
        onTriggered: Quickshell.execDetached(["sh", "-c", "[ $(qdbus6 org.kde.KWin /KWin org.kde.KWin.showingDesktop) = false ] && " + root.toggleDesktop])
    }

    function restoreNow() {
        Quickshell.execDetached(["sh", "-c", "[ \"$(qdbus6 org.kde.KWin /KWin org.kde.KWin.showingDesktop)\" = true ] && " + root.toggleDesktop]);
    }

    function openSettings(kind, x, y, w, h) {
        root.restoreAfterApp = root.restoreWindows;
        root.restoreWindows = false;
        root.close();
        if (kind === "kde") {
            kdeProc.command = [Quickshell.shellDir + "/scripts/ryu-kde-open", String(x), String(y), String(w), String(h), "systemsettings"];
            kdeProc.running = true;
        } else {
            SettingsPanel.open(root.screenName);
        }
    }

    Process {
        id: kdeProc
        onRunningChanged: {
            if (!running && root.restoreAfterApp) {
                root.restoreAfterApp = false;
                root.restoreNow();
            }
        }
    }
    Connections {
        target: SettingsPanel
        function onShownChanged() {
            if (!SettingsPanel.shown && root.restoreAfterApp && !kdeProc.running) {
                root.restoreAfterApp = false;
                root.restoreNow();
            }
        }
    }

    Timer { id: dockTimer; interval: 800 }
    IpcHandler {
        target: "wheel"
        function toggle(): void { root.toggle(""); }
    }
}
