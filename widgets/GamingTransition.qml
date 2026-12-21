import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.services

// ============================================================
//  Tatsu · Transición del Modo Gaming (4.21)
//  Un panal cubre la pantalla con ~/.config/tatsu/gaming.png
//  (si no existe, color liso) y muestra Game Mode + botón.
// ============================================================

Variants {
    model: Quickshell.screens

    PanelWindow {
        id: win

        required property var modelData
        screen: modelData

        property real t: 0
        readonly property bool on: GamingMode.transitionOn
        readonly property string art: "file://" + Quickshell.env("HOME") + "/.config/tatsu/gaming.png"
        readonly property bool hasArt: probe.status === Image.Ready

        visible: anim.running
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        mask: Region {}

        function clamp(v) { return Math.max(0, Math.min(1, v)); }
        function ease(v) { return 1 - Math.pow(1 - v, 3); }

        Connections {
            target: GamingMode
            function onTransitionSerialChanged() { anim.restart(); }
        }

        NumberAnimation {
            id: anim
            target: win
            property: "t"
            from: 0
            to: 2.2
            duration: 3300
        }

        onTChanged: canvas.requestPaint()

        Image {
            id: probe
            source: win.art
            visible: false
            onStatusChanged: if (status === Image.Ready) canvas.loadImage(win.art)
        }

        // ---------- Panal ----------
        Canvas {
            id: canvas
            anchors.fill: parent
            onImageLoaded: requestPaint()

            function hexagon(ctx, x, y, r) {
                for (let k = 0; k < 6; k++) {
                    const a = Math.PI / 180 * (60 * k - 90);
                    const px = x + r * Math.cos(a), py = y + r * Math.sin(a);
                    if (k === 0) ctx.moveTo(px, py);
                    else ctx.lineTo(px, py);
                }
                ctx.closePath();
            }

            onPaint: {
                const ctx = getContext("2d");
                const w = width, h = height, t = win.t;
                ctx.reset();
                ctx.fillRule = Qt.WindingFill;

                const R = 58 * w / 1280, W = Math.sqrt(3) * R;
                const far = Math.hypot(w / 2, h / 2);
                const cells = [];
                for (let r = -1; r * R * 1.5 < h + R; r++) {
                    for (let i = -1; i * W < w + W; i++) {
                        const x = i * W + ((r & 1) ? W / 2 : 0), y = r * R * 1.5;
                        const d = Math.hypot(x - w / 2, y - h / 2) / far;
                        const s = win.ease(win.clamp((t - d * 0.4) / 0.25))
                            * (1 - win.clamp((t - 1.4 - d * 0.4) / 0.3));
                        if (s > 0) cells.push([x, y, s]);
                    }
                }
                if (cells.length === 0) return;

                ctx.save();
                ctx.beginPath();
                for (const c of cells) hexagon(ctx, c[0], c[1], R * c[2]);
                ctx.clip();
                if (win.hasArt && isImageLoaded(win.art)) {
                    const iw = probe.sourceSize.width, ih = probe.sourceSize.height;
                    const k = Math.max(w / iw, h / ih);
                    const sw = w / k, sh = h / k;
                    ctx.drawImage(win.art, (iw - sw) / 2, (ih - sh) / 2, sw, sh, 0, 0, w, h);
                } else {
                    ctx.fillStyle = "#14102a";
                    ctx.fillRect(0, 0, w, h);
                }
                ctx.restore();

                ctx.strokeStyle = "#8a6bff";
                ctx.lineWidth = 2;
                ctx.beginPath();
                for (const c of cells)
                    if (c[2] < 0.99) hexagon(ctx, c[0], c[1], R * c[2]);
                ctx.stroke();
            }
        }

        // ---------- Game Mode + teclas + botón ----------
        FontLoader {
            id: outfit
            source: Quickshell.shellPath("assets/fonts/Outfit.ttf")
        }

        Item {
            id: board
            width: 1280
            height: 720
            anchors.centerIn: parent
            scale: Math.min(win.width / 1280, win.height / 720)
            opacity: win.clamp((win.t - 0.6) / 0.25) * (1 - win.clamp((win.t - 1.35) / 0.2))

            readonly property real knob: {
                const k = win.ease(win.clamp((win.t - 0.8) / 0.3));
                return win.on ? k : 1 - k;
            }
            readonly property real block: Math.max(title.implicitWidth, keys.width)
            // El castillo de la imagen está un poco a la derecha del centro
            readonly property real axis: win.hasArt ? 671 : 640
            readonly property real start: axis - (block + 24 + 58) / 2

            Text {
                id: title
                text: "Game Mode"
                x: board.start + (board.block - width) / 2
                y: 628 - height / 2
                color: "#d6d0f2"
                style: Text.Raised
                styleColor: "#000000"
                font.family: outfit.name
                font.pixelSize: 28
                font.weight: Font.Medium
                font.letterSpacing: 1
            }

            Row {
                id: keys
                x: board.start + (board.block - width) / 2
                y: 652
                spacing: 4

                Repeater {
                    model: [
                        { label: "Super", w: 50 }, { label: "+", w: 8 },
                        { label: "Ctrl", w: 34 }, { label: "+", w: 8 },
                        { label: "G", w: 28 }
                    ]

                    Item {
                        id: key
                        required property var modelData
                        readonly property bool plus: modelData.label === "+"
                        width: modelData.w
                        height: 30

                        Rectangle {      // base de la tecla (relieve)
                            visible: !key.plus
                            width: parent.width
                            height: 30
                            radius: 7
                            color: "#1c1735"
                        }
                        Rectangle {      // cara de la tecla
                            visible: !key.plus
                            x: 2
                            y: 1
                            width: parent.width - 4
                            height: 23
                            radius: 5
                            border.color: "#59d2c8ff"
                            gradient: Gradient {
                                GradientStop { position: 0; color: "#5a5188" }
                                GradientStop { position: 1; color: "#38315e" }
                            }
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 12 - height / 2
                            text: key.modelData.label
                            color: key.plus ? "#b9b2da" : "#f0ecff"
                            font.family: outfit.name
                            font.pixelSize: 14
                        }
                    }
                }
            }

            Rectangle {
                x: board.start + board.block + 24
                y: 636
                width: 58
                height: 26
                radius: 13
                color: "#c00c0a1e"
                border.color: "#8f86b8"
                border.width: 1.5

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "#7a55e8"
                    opacity: board.knob
                }
                Rectangle {
                    x: 4 + 32 * board.knob
                    y: 4
                    width: 18
                    height: 18
                    radius: 9
                    color: board.knob > 0.5 ? "#ffffff" : "#8f86b8"
                }
            }
        }
    }
}