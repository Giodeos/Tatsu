import QtQuick
import qs.theme
import qs.services

// ============================================================
//  Tatsu · Ícono de un escritorio
//  Motivo (settings.json → appearance.motif):
//  · "ryu" (por defecto): activo = cabeza del dragón;
//    detrás con ventanas = escama hexagonal, detrás vacío =
//    calavera; delante = llamas (con ventanas = rellena,
//    vacía = solo la silueta exterior). Sigue a matugen.
//  · "pacman": activo = Pac-Man, detrás = fantasma comido,
//    delante = fantasmas (1–5) y frutas (6–10). Colores fijos.
//  · "dragon": activo = dragón, detrás = calavera, delante =
//    espadas, escudo, arco, poción… (como en RyuBar).
//  En Pac-Man y Dragón, vacío = ícono atenuado.
// ============================================================

Item {
    id: root

    property int number: 1
    property string role: "after"          // before | active | after
    property bool occupied: false
    property string headTemplate: ""        // assets/workspaces/ryu-dragon-head.svg
    property string flameTemplate: ""       // assets/workspaces/ryu-flame.svg
    property string skullTemplate: ""       // assets/workspaces/ryu-skull.svg

    property string motif: Theme.motif
    readonly property bool glyphMotif: root.motif === "pacman" || root.motif === "dragon"

    property int size: Theme.size.motifIcon
    // Proporción ancho/alto de la cabeza, leída del propio SVG
    readonly property real headRatio: {
        const m = root.headTemplate.match(/viewBox="0 0 ([0-9.]+) ([0-9.]+)"/);
        return m ? Number(m[1]) / Number(m[2]) : 1.36;
    }

    implicitWidth: root.glyphMotif ? Math.max(root.size, glyph.implicitWidth)
                 : (root.role === "active" ? Math.round(root.size * root.headRatio) : root.size)
    implicitHeight: root.size

    // ---------- Motivos de íconos Nerd Font (Pac-Man y Dragón) ----------
    // Se escriben por código (String.fromCodePoint) para que no se
    // pierdan al copiar y pegar.
    function g(code) { return String.fromCodePoint(code); }

    readonly property var glyphThemes: ({
        "pacman": {
            "active": [0xF0BAF, String(Theme.pacman.yellow)],
            "passed": [0xF02A0, String(Theme.pacman.eaten)],
            "icons": {
                1: [0xF02A0, String(Theme.pacman.red)],
                2: [0xF02A0, String(Theme.pacman.pink)],
                3: [0xF02A0, String(Theme.pacman.cyan)],
                4: [0xF02A0, String(Theme.pacman.orange)],
                5: [0xF02A0, String(Theme.pacman.red)],
                6: [0xF1042, "#FF3B3B"],      // cerezas
                7: [0xF1043, "#FFA500"],      // naranja
                8: [0xF025B, "#FF4C4C"],      // manzana
                9: [0xF1044, "#C77DFF"],      // uvas
                10: [0xF1046, "#FFD400"]      // piña
            }
        },
        "dragon": {
            "active": [0xEEF8, "#C77DFF"],
            "passed": [0xF068C, "#5A6A85"],
            "icons": {
                1: [0xF0787, "#C0C8D8"],
                2: [0xF0787, "#C0C8D8"],
                3: [0xF18BE, "#5AA9E6"],
                4: [0xF1841, "#7BC96F"],
                5: [0xF08C8, "#E5484D"],
                6: [0xF112E, "#22D3EE"],
                7: [0xF01C8, "#B26BFF"],
                8: [0xF0726, "#FFC43D"],
                9: [0xF01A5, "#FFD400"],
                10: [0xF011A, "#A0AEC0"]
            }
        }
    })

    readonly property var glyphInfo: {
        if (!root.glyphMotif)
            return [0, "#FFFFFF"];
        const t = root.glyphThemes[root.motif];
        if (root.role === "active")
            return t.active;
        if (root.role === "before")
            return t.passed;
        return t.icons[root.number] || t.passed;
    }

    Text {
        id: glyph
        visible: root.glyphMotif
        anchors.centerIn: parent
        text: root.glyphMotif ? root.g(root.glyphInfo[0]) : ""
        color: root.glyphInfo[1]
        opacity: root.role === "active" || root.occupied ? 1.0 : 0.45
        font.family: Theme.font.icons
        font.pixelSize: root.size
        scale: mouse.containsMouse && root.role !== "active" ? 1.15 : 1.0

        Behavior on scale {
            NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
        }
    }

    Behavior on implicitWidth {
        NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing }
    }

    // ---------- Colores (#rrggbb) ----------
    readonly property string cAccent: String(Theme.finalPrimary)
    readonly property string cLight: String(Theme.clockText)
    readonly property string cDark: String(Theme.finalBackground)
    // Partes oscuras de la cabeza: tono de acento profundo, para que
    // no se pierdan contra el fondo oscuro de la barra
    readonly property string cHeadDark: String(Theme.finalPrimaryContainer)

    // ---------- Escama hexagonal (cuadro de 24 × 24) ----------
    readonly property string hexOuter: "M12 1.8 L20.8 6.9 L20.8 17.1 L12 22.2 L3.2 17.1 L3.2 6.9 Z"
    readonly property string hexInner: "M12 7.6 L16 9.9 L16 14.1 L12 16.4 L8 14.1 L8 9.9 Z"

    readonly property string hexSvg: '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24">'
        + '<path d="' + root.hexOuter + '" fill="' + root.cAccent + '"/>'
        + '<path d="' + root.hexInner + '" fill="' + root.cDark + '"/></svg>'

    // Calavera: rellena con el color de acento
    readonly property string skullSvg: root.skullTemplate.split("#ACCENT").join(root.cAccent)

    // Llama: rellena (con ventanas) o solo la silueta exterior (vacía)
    function flameSvg(filled) {
        return root.flameTemplate
            .split("#FILL00").join(filled ? root.cAccent : "none")
            .split("#LINE00").join(filled ? "none" : root.cAccent);
    }

    readonly property string svgText: {
        if (root.glyphMotif)
            return "";
        if (root.role === "active") {
            return root.headTemplate
                .split("#LIGHT0").join(root.cLight)
                .split("#ACCENT").join(root.cAccent)
                .split("#DARK00").join(root.cHeadDark);
        }
        if (root.role === "before")
            return root.occupied ? root.hexSvg : root.skullSvg;
        return root.flameSvg(root.occupied);
    }

    Image {
        id: icon
        anchors.centerIn: parent
        width: root.implicitWidth
        height: root.implicitHeight
        sourceSize.width: width
        sourceSize.height: height
        fillMode: Image.PreserveAspectFit
        smooth: true
        cache: false   // no guardar las imágenes de colores viejos (5.7)
        visible: root.svgText !== ""
        source: root.svgText === "" ? "" : "data:image/svg+xml;charset=utf-8," + encodeURIComponent(root.svgText)
        scale: mouse.containsMouse && root.role !== "active" ? 1.15 : 1.0

        Behavior on scale {
            NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: KWinDesktops.activate(root.number)
    }
}