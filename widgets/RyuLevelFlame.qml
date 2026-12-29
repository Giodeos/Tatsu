import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import qs.theme

// ============================================================
//  Tatsu · RyuLevelFlame — llama de la punta de RyuLevelBar
//  (estilo "mecha", tarea 4.27). Solo la usa RyuLevelBar.
//
//  Capas (todas opacas, nunca transparentes):
//    · silueta + hueco + llama grande, en el color de la barra
//    · llama interior (silueta exacta del hueco del SVG) en tono
//      claro, animada aparte: se encoge/estira desde la base
//    · punto incandescente y chispas en la base
//  dim   → silencio, valor 0 o dormido: color apagado, quieta,
//          sin chispas.
//  alarm → se aviva y se apaga oscureciéndose (live 0.25–1).
//  live y flick salen hacia la barra (degradado y estela).
// ============================================================

Item {
    id: root

    property int size: 20
    property color tint: Theme.primary
    property bool dim: false
    property bool alarm: false
    property bool sparks: false
    property bool still: false         // dibujada pero quieta (5.7)
    property bool vertical: false

    implicitWidth: root.size
    implicitHeight: root.size

    // ---------- Formas (de la llama de los escritorios) ----------
    FileView {
        id: tpl
        path: Quickshell.shellDir + "/assets/workspaces/ryu-flame.svg"
        blockLoading: true
        printErrors: false
    }

    // [0] = llama (relleno con hueco) · [1] = contorno exterior
    readonly property var paths: {
        const t = tpl.text();
        const out = [];
        if (t) {
            const re = /\sd="([^"]+)"/g;
            let m;
            while ((m = re.exec(t)) !== null) out.push(m[1]);
        }
        return [out[0] || "", out[1] || ""];
    }

    // Hueco interior del SVG (la llama pequeña), mismas coordenadas 24×24
    readonly property string notch: "M13.00 22.80 L13.11 22.53 L13.49 22.14 L13.81 21.68 L14.11 21.08 L14.35 20.59 L14.49 19.95 L14.57 19.26 L14.50 18.76 L14.32 18.02 L14.14 17.64 L13.95 17.29 L13.70 16.93 L13.42 16.57 L13.06 16.13 L12.80 15.80 L12.40 15.29 L12.10 14.82 L11.88 14.41 L11.67 12.82 L11.78 12.42 L11.79 12.26 L11.60 12.37 L11.34 12.68 L11.13 12.92 L10.92 13.31 L10.72 13.73 L10.60 14.29 L10.50 14.79 L10.49 15.09 L10.57 15.66 L10.76 16.42 L10.90 16.85 L10.96 17.21 L10.84 17.85 L10.59 18.16 L10.36 18.33 L9.98 18.38 L9.61 18.25 L9.19 17.97 L8.78 17.15 L8.68 16.64 L8.65 16.39 L8.56 16.39 L8.42 16.65 L8.33 16.90 L8.18 17.43 L8.08 17.77 L7.95 18.70 L8.09 19.76 L8.21 20.16 L8.35 20.60 L8.58 21.04 L8.83 21.42 L9.08 21.68 L9.13 21.88 L9.88 22.10 L11.29 22.42 L12.69 22.75 Z"

    // ---------- Colores (opacos) ----------
    readonly property color coreLight: "#FFF4E8"
    function mixc(a, b, k) {
        return Qt.rgba(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, 1);
    }
    readonly property color dimColor: root.mixc(Theme.surfaceContainer, root.tint, 0.35)
    readonly property color bodyColor: root.dim ? root.dimColor
    : root.mixc(root.mixc(Theme.surfaceContainer, root.tint, 0.4), root.tint, root.live)
    readonly property color coreColor: root.dim ? root.mixc(Theme.surfaceContainer, root.tint, 0.55)
    : root.mixc(root.mixc(Theme.surfaceContainer, root.tint, 0.6), root.coreLight, root.live)

    // ---------- Estado que también usa la barra ----------
    property real alarmLevel: 1
    property real flick: 1
    readonly property real live: root.dim ? 0 : (root.alarm ? 0.25 + 0.75 * root.alarmLevel : 1)

    // Punto donde se quema la barra (en coordenadas de la llama)
    readonly property real sparkX: root.vertical ? root.size / 2 : root.size / 2 - 2
    readonly property real sparkY: root.vertical ? root.size * 0.95 - 5 : root.size * 0.95 - 3

    // ---------- Movimiento ----------
    readonly property bool animating: !root.dim && !root.still && root.visible && !!Window.window && Window.window.visible
    property real rot: 0
    property real sx: 1
    property real sy: 1
    property real csx: 1
    property real csy: 1
    property real crot: 0

    readonly property real swayMs: 1100 + Math.random() * 900
    readonly property real lickMs: 550 + Math.random() * 350
    readonly property real coreMs: 450 + Math.random() * 300

    onAnimatingChanged: {
        if (!root.animating) {
            root.rot = 0; root.sx = 1; root.sy = 1;
            root.csx = 1; root.csy = 1; root.crot = 0; root.flick = 1;
        }
    }
    onAlarmChanged: if (!root.alarm) root.alarmLevel = 1

    // Llama grande: vaivén
    SequentialAnimation on rot {
        running: root.animating
        loops: Animation.Infinite
        NumberAnimation { to: 5;  duration: root.swayMs * 0.20; easing.type: Easing.InOutSine }
        NumberAnimation { to: -3; duration: root.swayMs * 0.25; easing.type: Easing.InOutSine }
        NumberAnimation { to: 6;  duration: root.swayMs * 0.15; easing.type: Easing.InOutSine }
        NumberAnimation { to: -5; duration: root.swayMs * 0.20; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0;  duration: root.swayMs * 0.20; easing.type: Easing.InOutSine }
    }
    // Llama grande: la punta se estira y encoge
    SequentialAnimation on sy {
        running: root.animating
        loops: Animation.Infinite
        NumberAnimation { to: 1.08; duration: root.lickMs * 0.15; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0.94; duration: root.lickMs * 0.15; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.12; duration: root.lickMs * 0.20; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0.97; duration: root.lickMs * 0.15; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.06; duration: root.lickMs * 0.20; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.00; duration: root.lickMs * 0.15; easing.type: Easing.InOutSine }
    }
    SequentialAnimation on sx {
        running: root.animating
        loops: Animation.Infinite
        NumberAnimation { to: 0.96; duration: root.lickMs * 0.15; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.03; duration: root.lickMs * 0.15; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0.95; duration: root.lickMs * 0.20; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.02; duration: root.lickMs * 0.15; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0.97; duration: root.lickMs * 0.20; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.00; duration: root.lickMs * 0.15; easing.type: Easing.InOutSine }
    }
    // Llama interior: late y se mece aparte
    SequentialAnimation on csy {
        running: root.animating
        loops: Animation.Infinite
        NumberAnimation { to: 0.84; duration: root.coreMs * 0.30; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0.98; duration: root.coreMs * 0.25; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0.88; duration: root.coreMs * 0.20; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.00; duration: root.coreMs * 0.25; easing.type: Easing.InOutSine }
    }
    SequentialAnimation on csx {
        running: root.animating
        loops: Animation.Infinite
        NumberAnimation { to: 0.90; duration: root.coreMs * 0.35; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0.98; duration: root.coreMs * 0.40; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.00; duration: root.coreMs * 0.25; easing.type: Easing.InOutSine }
    }
    SequentialAnimation on crot {
        running: root.animating
        loops: Animation.Infinite
        NumberAnimation { to: 3;  duration: root.coreMs * 0.5; easing.type: Easing.InOutSine }
        NumberAnimation { to: -3; duration: root.coreMs * 0.7; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0;  duration: root.coreMs * 0.4; easing.type: Easing.InOutSine }
    }
    // Parpadeo de la incandescencia
    SequentialAnimation on flick {
        running: root.animating
        loops: Animation.Infinite
        NumberAnimation { to: 0.62; duration: 90 }
        NumberAnimation { to: 1.00; duration: 150 }
        NumberAnimation { to: 0.80; duration: 70 }
        NumberAnimation { to: 0.95; duration: 120 }
        NumberAnimation { to: 0.70; duration: 110 }
        NumberAnimation { to: 1.00; duration: 220 }
    }
    // Alarma: se aviva y se apaga
    SequentialAnimation on alarmLevel {
        running: root.animating && root.alarm
        loops: Animation.Infinite
        NumberAnimation { to: 0; duration: 650; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 650; easing.type: Easing.InOutSine }
    }

    // ---------- Dibujo ----------
    Item {
        id: body
        anchors.fill: parent

        transform: [
            Scale {
                origin.x: root.width / 2
                origin.y: root.height * 0.95
                xScale: root.sx
                yScale: root.sy
            },
            Rotation {
                origin.x: root.width / 2
                origin.y: root.height * 0.95
                angle: root.rot
            }
        ]

        Item {
            width: 24
            height: 24
            scale: root.size / 24
            transformOrigin: Item.TopLeft

            // Silueta + hueco + llama grande (tapan la barra)
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: root.bodyColor
                    PathSvg { path: root.paths[1] }
                }
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: root.bodyColor
                    PathSvg { path: root.notch }
                }
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: root.bodyColor
                    fillRule: ShapePath.OddEvenFill
                    PathSvg { path: root.paths[0] }
                }
            }

            // Llama interior
            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                transform: [
                    Scale { origin.x: 11; origin.y: 22.8; xScale: root.csx; yScale: root.csy },
                    Rotation { origin.x: 11; origin.y: 22.8; angle: root.crot }
                ]
                ShapePath {
                    strokeColor: "transparent"
                    fillColor: root.coreColor
                    PathSvg { path: root.notch }
                }
            }
        }
    }

    // Punto incandescente en la base
    Rectangle {
        width: root.vertical ? 5 : 9
        height: root.vertical ? 9 : 5
        radius: 2.5
        x: root.sparkX - width / 2
        y: root.sparkY - height / 2
        color: "#FFFFFF"
        opacity: (0.45 + 0.3 * root.flick) * root.live
    }

    // ---------- Chispas ----------
    Repeater {
        model: 10

        delegate: Rectangle {
            id: sp
            required property int index

            readonly property real life: 250 + Math.random() * 500
            readonly property real wait: Math.random() * 250
            readonly property bool on: root.sparks && root.animating
            property real t: 0
            property real vx: 0
            property real vy: 0
            property color tone: "#FFFFFF"

            function reset() {
                let a;
                if (root.vertical) a = -Math.PI * (0.15 + 0.7 * Math.random());
                else if (Math.random() < 0.18) a = -Math.PI * (0.6 + 0.3 * Math.random());
                else a = -Math.PI * (0.04 + 0.42 * Math.random());
                const s = 40 + Math.random() * 75;
                sp.vx = Math.cos(a) * s;
                sp.vy = Math.sin(a) * s;
                const r = Math.random();
                sp.tone = r < 0.45 ? "#FFFFFF" : (r < 0.75 ? "#FFE2C4" : root.tint);
                sp.t = 0;
            }

            readonly property real sec: sp.t * sp.life / 1000
            readonly property real vyNow: sp.vy + 90 * sp.sec
            readonly property real px: root.sparkX + sp.vx * sp.sec
            readonly property real py: root.sparkY + sp.vy * sp.sec + 45 * sp.sec * sp.sec

            width: Math.max(2, Math.sqrt(sp.vx * sp.vx + sp.vyNow * sp.vyNow) * 0.07)
            height: 1.2
            radius: 0.6
            color: sp.tone
            x: sp.px - sp.width
            y: sp.py - sp.height / 2
            transformOrigin: Item.Right
            rotation: Math.atan2(sp.vyNow, sp.vx) * 180 / Math.PI
            opacity: (1 - sp.t) * root.live
            visible: sp.on && sp.t > 0

            SequentialAnimation {
                running: sp.on
                loops: Animation.Infinite
                ScriptAction { script: sp.reset() }
                NumberAnimation { target: sp; property: "t"; from: 0; to: 1; duration: sp.life }
                PauseAnimation { duration: sp.wait }
            }
        }
    }
}
