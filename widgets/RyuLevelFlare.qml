import QtQuick
import QtQuick.Shapes
import qs.theme

// ============================================================
//  Tatsu · RyuLevelFlare — punta del estilo "destello" (4.27)
//  Solo la usa RyuLevelBar. Se coloca en la punta del relleno;
//  todo se dibuja hacia atrás (x negativa). En vertical se gira
//  -90°: el haz queda hacia abajo y el destello hacia arriba.
//
//  · Destello alargado (lente) con rayos finos que titilan
//  · Haz de luz que nace ancho y se afina hacia atrás + hilo blanco
//  · Anillos en perspectiva que rodean el haz y viajan hacia atrás
//  · Puntitos de luz
//  Anillos y puntitos: solo con sparks (la barra se usa o cambia,
//  o siempre en el mouse). dim → todo apagado y quieto.
//  alarm → se aviva y se apaga (live 0.25–1).
// ============================================================

Item {
    id: root

    property color tint: Theme.primary
    property bool dim: false
    property bool alarm: false
    property bool sparks: false
    property bool still: false         // dibujada pero quieta (5.7)
    property bool vertical: false
    property real length: 130          // relleno disponible hacia atrás

    width: 1
    height: 1
    rotation: root.vertical ? -90 : 0
    transformOrigin: Item.TopLeft

    // ---------- Colores ----------
    readonly property color white: "#FFFFFF"
    function mixc(a, b, k) {
        return Qt.rgba(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, 1);
    }
    function withAlpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a); }
    readonly property color dimColor: root.mixc(Theme.surfaceContainer, root.tint, 0.4)
    readonly property color ink: root.dim ? root.dimColor : root.mixc(root.dimColor, root.white, root.live)
    readonly property color glow: root.mixc(root.tint, root.white, 0.4)

    // ---------- Estado ----------
    property real alarmLevel: 1
    property real flick: 1
    property real sway: 0
    readonly property real live: root.dim ? 0 : (root.alarm ? 0.25 + 0.75 * root.alarmLevel : 1)
    readonly property bool animating: !root.dim && !root.still && root.visible && !!Window.window && Window.window.visible
    readonly property bool busy: root.animating && root.sparks

    onAnimatingChanged: if (!root.animating) { root.flick = 1; root.sway = 0; }
    onAlarmChanged: if (!root.alarm) root.alarmLevel = 1

    SequentialAnimation on flick {
        running: root.animating
        loops: Animation.Infinite
        NumberAnimation { to: 0.70; duration: 110 }
        NumberAnimation { to: 1.00; duration: 160 }
        NumberAnimation { to: 0.85; duration: 90 }
        NumberAnimation { to: 0.95; duration: 140 }
        NumberAnimation { to: 0.75; duration: 120 }
        NumberAnimation { to: 1.00; duration: 230 }
    }
    SequentialAnimation on sway {
        running: root.animating
        loops: Animation.Infinite
        NumberAnimation { to: 3.4;  duration: 900; easing.type: Easing.InOutSine }
        NumberAnimation { to: -3.4; duration: 1800; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0;    duration: 900; easing.type: Easing.InOutSine }
    }
    SequentialAnimation on alarmLevel {
        running: root.animating && root.alarm
        loops: Animation.Infinite
        NumberAnimation { to: 0; duration: 650; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 650; easing.type: Easing.InOutSine }
    }

    // ---------- Haz ----------
    readonly property real beamLen: Math.min(root.length, 130 * (0.9 + 0.1 * root.flick))
    readonly property real beamHalf: 5.5 * (0.85 + 0.15 * root.flick)
    function half(dx) { return 1.2 + 4.3 * Math.max(0, 1 - dx / Math.max(root.beamLen, 1)); }

    Shape {
        width: 1
        height: 1
        visible: !root.dim && root.beamLen > 4
        opacity: 0.95 * root.live
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: -root.beamLen; y1: 0; x2: 0; y2: 0
                GradientStop { position: 0;   color: root.withAlpha(root.tint, 0) }
                GradientStop { position: 0.6; color: root.withAlpha(root.glow, 0.45) }
                GradientStop { position: 1;   color: root.withAlpha(root.white, 0.9) }
            }
            PathSvg {
                path: {
                    const L = root.beamLen, h = root.beamHalf;
                    return "M 0 " + (-h)
                    + " C " + (-L * 0.35) + " " + (-h * 0.75) + " " + (-L * 0.7) + " -1.6 " + (-L) + " 0"
                    + " C " + (-L * 0.7) + " 1.6 " + (-L * 0.35) + " " + (h * 0.75) + " 0 " + h + " Z";
                }
            }
        }
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: -root.beamLen * 0.85; y1: 0; x2: 0; y2: 0
                GradientStop { position: 0; color: root.withAlpha(root.white, 0) }
                GradientStop { position: 1; color: root.withAlpha(root.white, 0.9) }
            }
            PathSvg { path: "M 0 -1.3 L " + (-root.beamLen * 0.85) + " 0 L 0 1.3 Z" }
        }
    }

    // ---------- Anillos ----------
    Repeater {
        model: 4

        delegate: Shape {
            id: ring
            required property int index
            property real k: 0
            readonly property real dx: 2 + ring.k * Math.max(root.beamLen - 2, 1)
            readonly property real ry: root.half(ring.dx) + 3.5 * (1 - ring.k) + 1.5
            readonly property real rx: 2.2 + 0.8 * (1 - ring.k)
            readonly property color col: root.mixc(root.tint, root.white, 0.55 * (1 - ring.k))
            readonly property real op: Math.min(1, (1 - ring.k) * 1.3) * root.live

            width: 1
            height: 1
            visible: root.busy && ring.k > 0
            preferredRendererType: Shape.CurveRenderer

            ShapePath {          // mitad delantera (brillante)
                fillColor: "transparent"
                strokeWidth: 1.4
                capStyle: ShapePath.RoundCap
                strokeColor: root.withAlpha(ring.col, ring.op)
                PathSvg { path: "M " + (-ring.dx) + " " + (-ring.ry) + " A " + ring.rx + " " + ring.ry + " 0 0 1 " + (-ring.dx) + " " + ring.ry }
            }
            ShapePath {          // mitad trasera (tenue)
                fillColor: "transparent"
                strokeWidth: 1.1
                capStyle: ShapePath.RoundCap
                strokeColor: root.withAlpha(ring.col, ring.op * 0.45)
                PathSvg { path: "M " + (-ring.dx) + " " + (-ring.ry) + " A " + ring.rx + " " + ring.ry + " 0 0 0 " + (-ring.dx) + " " + ring.ry }
            }

            SequentialAnimation {
                running: root.busy
                onStopped: ring.k = 0
                PauseAnimation { duration: ring.index * 350 }
                SequentialAnimation {
                    loops: Animation.Infinite
                    NumberAnimation { target: ring; property: "k"; from: 0; to: 1; duration: 1400 }
                }
            }
        }
    }

    // ---------- Destello de la punta ----------
    readonly property real lensRx: (15 + 3 * root.flick) * (0.6 + 0.4 * root.live)
    readonly property real lensRy: (6 + 1.5 * root.flick) * (0.6 + 0.4 * root.live)

    Item {
        x: -2
        width: 1
        height: 1
        visible: !root.dim
        opacity: root.live
        transform: Scale { yScale: root.lensRy / Math.max(root.lensRx, 0.1) }

        Shape {
            width: 1
            height: 1
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: RadialGradient {
                    centerX: 0; centerY: 0; centerRadius: root.lensRx
                    focalX: 0; focalY: 0
                    GradientStop { position: 0;   color: root.withAlpha(root.white, 1) }
                    GradientStop { position: 0.3; color: root.withAlpha(root.glow, 0.75) }
                    GradientStop { position: 1;   color: root.withAlpha(root.tint, 0) }
                }
                PathSvg {
                    path: {
                        const r = root.lensRx;
                        return "M " + (-r) + " 0 A " + r + " " + r + " 0 1 0 " + r + " 0 A " + r + " " + r + " 0 1 0 " + (-r) + " 0 Z";
                    }
                }
            }
        }
    }

    // Rayos: [ángulo (grados), largo, medio grosor]
    Repeater {
        model: [[0, 26, 1.1], [180, 16, 1.0], [90, 13, 0.8], [-90, 13, 0.8],
        [24, 9, 0.6], [-24, 9, 0.6], [151, 7, 0.5], [209, 7, 0.5]]

        delegate: Rectangle {
            id: ray
            required property var modelData
            required property int index
            property real tw: 1
            readonly property real twMs: 160 + Math.random() * 160

            width: root.dim ? ray.modelData[1] * 0.35
            : ray.modelData[1] * ray.tw * (0.45 + 0.55 * root.live)
            height: ray.modelData[2] * 2
            radius: height / 2
            y: -height / 2
            transformOrigin: Item.Left
            rotation: ray.modelData[0] + root.sway
            opacity: root.dim ? 1 : 0.6 + 0.4 * ray.tw
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0;   color: root.ink }
                GradientStop { position: 0.7; color: root.withAlpha(root.ink, 0.8) }
                GradientStop { position: 1;   color: root.withAlpha(root.ink, 0.1) }
            }

            SequentialAnimation on tw {
                running: root.animating
                loops: Animation.Infinite
                NumberAnimation { to: 0.55; duration: ray.twMs; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.00; duration: ray.twMs * 1.3; easing.type: Easing.InOutSine }
                NumberAnimation { to: 0.80; duration: ray.twMs * 0.8; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1.00; duration: ray.twMs; easing.type: Easing.InOutSine }
            }
        }
    }

    // Núcleo
    Rectangle {
        width: 5
        height: 5
        radius: 2.5
        x: -2.5
        y: -2.5
        color: root.ink
    }

    // ---------- Puntitos de luz ----------
    Repeater {
        model: 8

        delegate: Rectangle {
            id: dot
            required property int index
            readonly property real life: 400 + Math.random() * 500
            readonly property real wait: Math.random() * 300
            property real t: 0
            property real vx: 0
            property real vy: 0
            property real x0: 0
            property real y0: 0

            function reset() {
                const a = (Math.random() - 0.5) * 0.9;
                const s = 20 + Math.random() * 40;
                dot.vx = Math.cos(a) * s * (Math.random() < 0.7 ? -1 : 1);
                dot.vy = Math.sin(a) * s;
                dot.x0 = 2;
                dot.y0 = (Math.random() - 0.5) * 4;
                dot.t = 0;
            }

            readonly property real sec: dot.t * dot.life / 1000
            readonly property real r: 0.5 + (dot.index % 3) * 0.4

            width: dot.r * 2
            height: dot.r * 2
            radius: dot.r
            color: root.white
            x: dot.x0 + dot.vx * dot.sec - dot.r
            y: dot.y0 + dot.vy * dot.sec - dot.r
            opacity: (1 - dot.t) * root.live
            visible: root.busy && dot.t > 0

            SequentialAnimation {
                running: root.busy
                loops: Animation.Infinite
                ScriptAction { script: dot.reset() }
                NumberAnimation { target: dot; property: "t"; from: 0; to: 1; duration: dot.life }
                PauseAnimation { duration: dot.wait }
            }
        }
    }
}
