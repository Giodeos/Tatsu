pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

// ============================================================
//  Tatsu · Tema central
//  Colores (matugen + respaldo Obsidiana), fuentes, medidas,
//  radios, espaciado y animaciones. Todo sale de aquí.
//  Uso:  import qs.theme   →   Theme.primary, Theme.font.ui …
//  Todas las medidas son píxeles lógicos: se adaptan solas a
//  la escala de cada pantalla (KTC, TV 4K…).
// ============================================================

Singleton {
    id: root

    // ---------- Rutas ----------
    readonly property string colorsPath: Quickshell.env("HOME") + "/.config/tatsu/colors.json"
    readonly property string settingsPath: Quickshell.env("HOME") + "/.config/tatsu/settings.json"
    readonly property string defaultsPath: Quickshell.shellDir + "/config/settings.json"

    // Ajustes del dock (seccion Dock del panel)
    readonly property var dockSettings: settings.dock

    // ---------- Ajustes (settings.json) ----------
    FileView {
        id: settingsFile
        path: root.settingsPath
        watchChanges: true
        printErrors: false
        blockLoading: true
        onFileChanged: reload()
        // Primera vez: se copia el settings.json del repositorio
        onLoadFailed: if (!seed.running) seed.running = true

        JsonAdapter {
            id: settings

            property JsonObject wallpaper: JsonObject {
                property int colorIndex: 0
            }

            property JsonObject appearance: JsonObject {
                property string matugenScheme: "vibrant"
                property string surfaceStyle: "glass"      // glass | modern | transparent
                property string motif: "ryu"               // ryu | pacman | dragon
                property int barTintPercent: 30
                property int barOpacity: -1                // -1 = la del estilo (%)
                property int panelOpacity: 97              // opacidad de paneles y menús (%)
                property bool clockFullColor: false
                property int blurStrength: 50
                property string performanceMode: "auto"
                property string levelBarStyle: "flame"     // flame / pulsar / comet / standard (barras de nivel)
            }

            property JsonObject fonts: JsonObject {
                property string ui: "Space Grotesk"
                property string clock: "Outfit"
                property string icons: "Symbols Nerd Font"
                property string titleDragon: "Cinzel"
                property string titlePacman: "Press Start 2P"
                property string mode: "ryu"            // ryu | kde (seguir a KDE)
                property int scale: 100                // % del tamano (80-130)
                property bool bold: false              // sube un nivel de grosor
                property bool italic: false
                property real spacing: 0               // espaciado entre letras (px)
            }

            property JsonObject clock: JsonObject {
                property string format: "12h"          // 12h | 24h
                property bool leadingZero: true        // 09:47 (true) o 9:47 (false)
                property string suffix: "a.m."         // off | a.m. | am | AM (solo en 12 h)
                property bool showYear: false          // Dom 22 Nov 2026
                property string longDate: "hover"      // hover | click | never
            }

            property JsonObject weather: JsonObject {
                property string city: "Cúcuta"
                property real latitude: 7.90745
                property real longitude: -72.5049
                property string timezone: "America/Bogota"
            }

            property JsonObject notifications: JsonObject {
                property int timeout: 6                // segundos que dura el globo
                property bool dnd: false               // No molestar (se recuerda al reiniciar)
            }

            property JsonObject osd: JsonObject {
                property int hideDelay: 2              // segundos que dura el aviso de volumen y brillo
            }

            property JsonObject windows: JsonObject {
                property int borderWidth: 3            // borde de la ventana activa (px; lo dibuja KWin)
            }

            property JsonObject bar: JsonObject {
                property string design: "ryuketsu"            // ryuketsu | nagare | shima | tama
                property string position: "top"            // top | bottom | left | right
                property int frameThickness: 6
                property int gap: 8                        // separación de Nagare, Shima y Tama con el borde
                property int height: 45
                property int motifIconSize: 26
                property int systemIconSize: 25
            }

            property JsonObject workspaces: JsonObject {
                property int alwaysVisible: 5              // con una sola pantalla
                property var screenRanges: ({ "DP-3": [1, 5], "HDMI-A-1": [6, 10] })
            }

            property JsonObject dock: JsonObject {
        property bool settingsButton: true
        property int magnify: 145
                property bool show: true
                property string position: "left"            // top | bottom | left | right
                property string alignment: "center"         // left | center | right
                property int iconSize: 40
                property int itemSpacing: 6
                property int padding: 8
                property int margin: 0                      // extra sobre la distancia de las ventanas
                property bool showBackground: true
                property bool showBorder: true
                property string indicator: "line"           // circle | line
                property string launchStyle: "wiggle"       // bounce | pulse | wiggle | none
                property bool poof: true
                property bool showLabels: false
                property bool autoHide: true
                property bool hideInGaming: true
                property bool reserveSpace: false           // true = las ventanas no pasan por debajo
            }

            property JsonObject sizes: JsonObject {
                property int trayIcon: 18
                property int panelIcon: 22
                property int launcherIcon: 48
                property int dockIcon: 48
            }
        }
    }

    Process {
        id: seed
        command: ["sh", "-c", "mkdir -p \"${2%/*}\" && cp -n \"$1\" \"$2\"", "sh", root.defaultsPath, root.settingsPath]
        onExited: code => { if (code === 0) settingsFile.reload(); }
    }

    // Guarda opciones { "seccion.clave": valor } sin tocar el resto
    function setMany(changes) {
        let data;
        try {
            data = JSON.parse(settingsFile.text());
        } catch (e) {
            console.warn("Tatsu: settings.json no se pudo leer; no se guarda.", e);
            return false;
        }
        for (const name in changes) {
            const [section, key] = name.split(".");
            if (!data[section]) data[section] = {};
            data[section][key] = changes[name];
        }
        settingsFile.setText(JSON.stringify(data, null, 2) + "\n");
        settingsFile.reload();
        if ("bar.design" in changes) root.designOverride = "";
        if ("bar.position" in changes) root.positionOverride = "";
        return true;
    }

    // ---------- Fuente de KDE (modo Seguir a KDE) ----------
    // Si KDE no guarda la clave es que usa su fuente por defecto (Noto Sans).
    property string kdeFamily: ""

    Process {
        id: kdeFont
        command: ["kreadconfig6", "--file", "kdeglobals", "--group", "General", "--key", "font", "--default", "Noto Sans,10"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: root.kdeFamily = text.trim().split(",")[0]
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/kdeglobals"
        watchChanges: true
        printErrors: false
        onFileChanged: kdeFont.running = true
    }

    // ---------- Colores de matugen (colors.json) ----------
    // Si el archivo no existe o falla, quedan los valores de
    // respaldo "Obsidiana" (violeta / cian).
    FileView {
        id: colorsFile
        path: root.colorsPath
        watchChanges: true
        printErrors: false
        onFileChanged: reload()

        JsonAdapter {
            id: mat
            property string primary: "#C77DFF"
            property string primaryText: "#2A0A45"
            property string primaryContainer: "#4B1D72"
            property string primaryContainerText: "#F0DBFF"
            property string secondary: "#22D3EE"
            property string secondaryText: "#00363F"
            property string secondaryContainer: "#004E5A"
            property string tertiary: "#F0A8D0"
            property string tertiaryText: "#4A1035"
            property string error: "#FFB4AB"
            property string errorText: "#690005"
            property string background: "#121016"
            property string backgroundText: "#E7E0EB"
            property string surface: "#121016"
            property string surfaceDim: "#121016"
            property string surfaceContainerLow: "#1A171F"
            property string surfaceContainer: "#1E1B23"
            property string surfaceContainerHigh: "#29252E"
            property string surfaceContainerHighest: "#343039"
            property string surfaceText: "#E7E0EB"
            property string surfaceVariantText: "#CBC3D2"
            property string outline: "#958E9C"
            property string outlineVariant: "#4A4550"
            property string shadow: "#000000"
        }
    }

    // ---------- Colores finales, sin transición ----------
    // Para dibujos SVG: con los animados se crea una imagen por cuadro (5.7)
    readonly property color finalPrimary: mat.primary
    readonly property color finalPrimaryContainer: mat.primaryContainer
    readonly property color finalBackground: mat.background

    // ---------- Paleta pública (animada al cambiar wallpaper) ----------
    property color primary: mat.primary
    property color primaryText: mat.primaryText
    property color primaryContainer: mat.primaryContainer
    property color primaryContainerText: mat.primaryContainerText
    property color secondary: mat.secondary
    property color secondaryText: mat.secondaryText
    property color secondaryContainer: mat.secondaryContainer
    property color tertiary: mat.tertiary
    property color tertiaryText: mat.tertiaryText
    property color error: mat.error
    property color errorText: mat.errorText
    property color background: mat.background
    property color backgroundText: mat.backgroundText
    property color surface: mat.surface
    property color surfaceDim: mat.surfaceDim
    property color surfaceContainerLow: mat.surfaceContainerLow
    property color surfaceContainer: mat.surfaceContainer
    property color surfaceContainerHigh: mat.surfaceContainerHigh
    property color surfaceContainerHighest: mat.surfaceContainerHighest
    property color surfaceText: mat.surfaceText
    property color surfaceVariantText: mat.surfaceVariantText
    property color outline: mat.outline
    property color outlineVariant: mat.outlineVariant
    property color shadow: mat.shadow

    Behavior on primary { ColorAnimation { duration: root.anim.slow; easing.type: root.anim.easing } }
    Behavior on secondary { ColorAnimation { duration: root.anim.slow; easing.type: root.anim.easing } }
    Behavior on tertiary { ColorAnimation { duration: root.anim.slow; easing.type: root.anim.easing } }
    Behavior on background { ColorAnimation { duration: root.anim.slow; easing.type: root.anim.easing } }
    Behavior on surface { ColorAnimation { duration: root.anim.slow; easing.type: root.anim.easing } }
    Behavior on surfaceText { ColorAnimation { duration: root.anim.slow; easing.type: root.anim.easing } }

    // Capa fija Pac-Man (no sigue a matugen)
    readonly property QtObject pacman: QtObject {
        readonly property color yellow: "#FFD400"
        readonly property color pink: "#FFB8FF"
        readonly property color cyan: "#00FFFF"
        readonly property color orange: "#FFB852"
        readonly property color red: "#FF0000"
        readonly property color eaten: "#2121FF"
    }

    // ---------- Colores derivados ----------
    // Texto del reloj: blanco casi neutro
    readonly property color clockText: "#F2F0F5"

    // Fondo de la barra: oscuro translúcido teñido con primary
    readonly property real barTint: settings.appearance.barTintPercent / 100
    readonly property color barBase: Qt.tint(root.background, root.alpha(root.primary, root.barTint))
    readonly property int barOpacityPercent: settings.appearance.barOpacity >= 0
    ? Math.min(100, settings.appearance.barOpacity)
    : (root.surfaceStyle === "modern" ? 95 : (root.surfaceStyle === "transparent" ? 0 : 72))
    readonly property color barBackground: root.alpha(root.barBase, root.barOpacityPercent / 100)
    readonly property color barBorder: root.primary

    // Paneles y menús: casi sólidos para que se lean bien
    // (se ajusta con appearance.panelOpacity en settings.json)
    readonly property real panelOpacity: Math.max(0, Math.min(100, settings.appearance.panelOpacity)) / 100
    readonly property color panelBackground: root.alpha(root.surfaceContainer, root.panelOpacity)   // paneles flotantes
    readonly property color barSolid: root.alpha(root.barBase, root.panelOpacity)                  // Ryūketsu con el menú abierto

    // Estados de interacción (capa de primary)
    readonly property QtObject state: QtObject {
        readonly property real hover: 0.08
        readonly property real pressed: 0.12
        readonly property real focus: 0.16
    }

    // ---------- Superficie ----------
    readonly property string matugenScheme: settings.appearance.matugenScheme
    readonly property int colorIndex: settings.wallpaper.colorIndex
    readonly property int barTintPercent: settings.appearance.barTintPercent
    readonly property int barOpacitySetting: settings.appearance.barOpacity
    readonly property int panelOpacityPercent: settings.appearance.panelOpacity
    readonly property string surfaceStyle: settings.appearance.surfaceStyle
    readonly property int borderWidth: surfaceStyle === "modern" ? 2 : 1
    readonly property string motif: settings.appearance.motif
    readonly property string levelBarStyle: settings.appearance.levelBarStyle
    readonly property int blurStrength: settings.appearance.blurStrength

    // ---------- Reloj ----------
    readonly property string clockFormat: settings.clock.format          // 12h | 24h
    readonly property bool clockLeadingZero: settings.clock.leadingZero
    readonly property string clockSuffix: settings.clock.suffix          // off | a.m. | am | AM
    readonly property bool clockShowYear: settings.clock.showYear
    readonly property string clockLongDate: settings.clock.longDate      // hover | click | never

    // ---------- Clima ----------
    readonly property string weatherCity: settings.weather.city
    readonly property real weatherLatitude: settings.weather.latitude
    readonly property real weatherLongitude: settings.weather.longitude
    readonly property string weatherTimezone: settings.weather.timezone

    // ---------- Avisos ----------
    readonly property int notifTimeout: settings.notifications.timeout
    readonly property bool notifDnd: settings.notifications.dnd
    readonly property int osdHideDelay: settings.osd.hideDelay
    readonly property int windowBorder: settings.windows.borderWidth

    // ---------- Barra: diseño y posición ----------
    // ryuketsu = Ryūketsu, nagare = Nagare,
    // shima = Shima, tama = Tama
    //
    // Pruebas temporales: el dragón de la barra puede cambiar el
    // diseño y la posición sin tocar settings.json. Al reiniciar
    // la shell se vuelve a lo guardado.
    property string designOverride: ""
    property string positionOverride: ""

    readonly property var designCycle: ["ryuketsu", "nagare", "shima", "tama"]
    readonly property var positionCycle: ["top", "right", "bottom", "left"]

    readonly property string barDesign: designOverride !== "" ? designOverride : settings.bar.design
    readonly property string barPosition: positionOverride !== "" ? positionOverride : settings.bar.position     // top | bottom | left | right
    readonly property bool barVertical: barPosition === "left" || barPosition === "right"

    function nextDesign() {
        const i = root.designCycle.indexOf(root.barDesign);
        root.designOverride = root.designCycle[(i + 1) % root.designCycle.length];
    }

    function nextPosition() {
        const i = root.positionCycle.indexOf(root.barPosition);
        root.positionOverride = root.positionCycle[(i + 1) % root.positionCycle.length];
    }

    // ---------- Escritorios (workspaces) ----------
    readonly property int wsAlwaysVisible: settings.workspaces.alwaysVisible
    readonly property var wsScreenRanges: settings.workspaces.screenRanges

    // ---------- Tipografía ----------
    readonly property QtObject font: QtObject {
        readonly property string ui: settings.fonts.mode === "kde" && root.kdeFamily !== "" ? root.kdeFamily : settings.fonts.ui
        readonly property string clock: settings.fonts.clock
        readonly property string icons: settings.fonts.icons
        readonly property string titleDragon: settings.fonts.titleDragon
        readonly property string titlePacman: settings.fonts.titlePacman
        readonly property string textMode: settings.fonts.mode
        readonly property real textScale: settings.fonts.scale / 100
        readonly property bool textBold: settings.fonts.bold
        readonly property bool textItalic: settings.fonts.italic
        readonly property real textSpacing: settings.fonts.spacing

        readonly property int xs: 11
        readonly property int sm: 13
        readonly property int md: 15
        readonly property int lg: 20
        readonly property int xl: 28

        readonly property int regular: Font.Normal    // 400
        readonly property int medium: Font.Medium     // 500
        readonly property int bold: Font.Bold         // 700
    }

    // ---------- Radios ----------
    readonly property QtObject radius: QtObject {
        readonly property int xs: 3
        readonly property int sm: 6
        readonly property int md: 8
        readonly property int lg: 12
        readonly property int xl: 15
        readonly property int full: 999
    }

    // ---------- Espaciado ----------
    readonly property QtObject spacing: QtObject {
        readonly property int xs: 4
        readonly property int sm: 8
        readonly property int md: 12
        readonly property int lg: 16
        readonly property int xl: 24
    }

    // ---------- Tamaños ----------
    readonly property QtObject size: QtObject {
        readonly property int barHeight: settings.bar.height
        readonly property int frame: settings.bar.frameThickness
        readonly property int barGap: settings.bar.gap
        readonly property int motifIcon: settings.bar.motifIconSize
        readonly property int systemIcon: settings.bar.systemIconSize
        readonly property int trayIcon: settings.sizes.trayIcon
        readonly property int panelIcon: settings.sizes.panelIcon
        readonly property int launcherIcon: settings.sizes.launcherIcon
        readonly property int dockIcon: settings.sizes.dockIcon
    }

    // ---------- Animaciones ----------
    readonly property QtObject anim: QtObject {
        readonly property int fast: 150
        readonly property int normal: 250
        readonly property int slow: 400
        readonly property int easing: Easing.OutCubic
    }

    // ---------- Utilidades ----------
    function alpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }
    // Mezcla un color con una capa de primary (hover/pressed/focus)
    function layer(base, amount) {
        return Qt.tint(base, alpha(root.primary, amount));
    }
    // Paso gradual de un color a otro (t = 0 → a, t = 1 → b)
    function mix(a, b, t) {
        return Qt.rgba(a.r + (b.r - a.r) * t,
                       a.g + (b.g - a.g) * t,
                       a.b + (b.b - a.b) * t,
                       a.a + (b.a - a.a) * t);
    }
}
