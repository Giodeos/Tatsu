import QtQuick
import QtQuick.Shapes
import qs.theme

// ============================================================
//  Tatsu · RyuLevelCurrent — punta del estilo "corriente" (4.27)
//  Solo la usa RyuLevelBar. Se coloca en la punta del relleno;
//  todo se dibuja hacia atrás (x negativa). En vertical se gira
//  -90°: la estela queda hacia abajo y el orbe hacia arriba.
//
//  · Orbe luminoso (núcleo blanco + halo) en la punta
//  · Resplandor de la estela con borde redondeado que sigue al orbe
//  · 4 filamentos ondulantes que viajan hacia atrás
//  · Puntitos de luz que corren por los filamentos (solo con sparks)
//  dim → orbe apagado y quieto, sin estela.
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
    property real length: 140          // relleno disponible hacia atrás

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
    readonly property color glow: root.mixc(root.tint, root.white, 0.4)

    // ---------- Estado ----------
    property real alarmLevel: 1
    property real flick: 1
    property real ph: 0                // fase global 0 → 2π
    readonly property real live: root.dim ? 0 : (root.alarm ? 0.25 + 0.75 * root.alarmLevel : 1)
    readonly property bool animating: !root.dim && !root.still && root.visible && !!Window.window && Window.window.visible
    readonly property bool busy: root.animating && root.sparks

    onAnimatingChanged: if (!root.animating) { root.flick = 1; root.ph = 0; }
    onAlarmChanged: if (!root.alarm) root.alarmLevel = 1

    SequentialAnimation on flick {
        running: root.animating
        loops: Animation.Infinite
        NumberAnimation { to: 0.80; duration: 140 }
        NumberAnimation { to: 1.00; duration: 190 }
        NumberAnimation { to: 0.90; duration: 110 }
        NumberAnimation { to: 1.00; duration: 220 }
    }
    NumberAnimation on ph {
        running: root.animating
        loops: Animation.Infinite
        from: 0
        to: Math.PI * 2
        duration: 2200
    }
    SequentialAnimation on alarmLevel {
        running: root.animating && root.alarm
        loops: Animation.Infinite
        NumberAnimation { to: 0; duration: 650; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1; duration: 650; easing.type: Easing.InOutSine }
    }

    // ---------- Filamentos ----------
    readonly property real beamLen: Math.min(root.length, 140)
    readonly property real glowHalf: 4 * (0.9 + 0.1 * root.flick)
    readonly property int steps: 28
    readonly property var amps: [4.5, 3.6, 3.0, 2.4]
    readonly property var freqs: [0.11, 0.16, 0.09, 0.20]
    readonly property var speeds: [1, -1, 2, 1]
    readonly property var offs: [0, 1.7, 3.1, 4.6]

    // Altura de un filamento a distancia dx de la punta
    function wave(dx, i) {
        const L = Math.max(root.beamLen, 1);
        const u = Math.min(dx / L, 1);
        const env = Math.pow(u, 0.6) * Math.pow(1 - u, 0.4) * 1.6;
        return root.amps[i] * env * Math.sin(dx * root.freqs[i] - root.ph * root.speeds[i] + root.offs[i]);
    }
    // Tramo del filamento i entre los puntos a y b
    function pathFor(i, a, b) {
        const step = root.beamLen / root.steps;
        let s = "";
        for (let k = a; k <= b; k++) {
            const dx = 2 + k * step;
            s += (k === a ? "M " : " L ") + (-dx) + " " + root.wave(dx, i);
        }
        return s;
    }

    // Resplandor de la estela (nace con borde redondeado)
    Shape {
        width: 1
        height: 1
        visible: !root.dim && root.beamLen > 6
        opacity: 0.9 * root.live
        preferredRendererType: Shape.CurveRenderer

        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: -root.beamLen; y1: 0; x2: 0; y2: 0
                GradientStop { position: 0;   color: root.withAlpha(root.tint, 0) }
                GradientStop { position: 0.6; color: root.withAlpha(root.glow, 0.28) }
                GradientStop { position: 1;   color: root.withAlpha(root.white, 0.55) }
            }
            PathSvg {
                path: {
                    const L = root.beamLen, h = root.glowHalf;
                    return "M 0 " + (-h) + " A " + h + " " + h + " 0 0 1 0 " + h
                    + " C " + (-L * 0.35) + " " + h + " " + (-L * 0.7) + " 1.2 " + (-L) + " 0"
                    + " C " + (-L * 0.7) + " -1.2 " + (-L * 0.35) + " " + (-h) + " 0 " + (-h) + " Z";
                }
            }
        }
    }

    // 4 filamentos, cada uno en 3 tramos que se desvanecen hacia atrás
    Repeater {
        model: 4

        delegate: Shape {
            id: fil
            required property int index
            width: 1
            height: 1
            visible: !root.dim && root.beamLen > 6
            opacity: root.live
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeWidth: 1.4
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeColor: root.withAlpha(root.mixc(root.tint, root.white, 0.7), 0.95)
                PathSvg { path: root.pathFor(fil.index, 0, 10) }
            }
            ShapePath {
                fillColor: "transparent"
                strokeWidth: 1.1
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeColor: root.withAlpha(root.mixc(root.tint, root.white, 0.35), 0.6)
                PathSvg { path: root.pathFor(fil.index, 10, 19) }
            }
            ShapePath {
                fillColor: "transparent"
                strokeWidth: 0.9
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                strokeColor: root.withAlpha(root.tint, 0.25)
                PathSvg { path: root.pathFor(fil.index, 19, root.steps) }
            }
        }
    }

    // ---------- Puntitos de luz que corren por los filamentos ----------
    Repeater {
        model: 6

        delegate: Rectangle {
            id: dot
            required property int index
            readonly property int fi: dot.index % 4
            readonly property real life: 900 + Math.random() * 600
            readonly property real wait: Math.random() * 400
            property real t: 0
            readonly property real dx: 4 + dot.t * (root.beamLen - 8)
            readonly property real r: 0.6 + (dot.index % 3) * 0.4

            width: dot.r * 2
            height: dot.r * 2
            radius: dot.r
            color: root.white
            x: -dot.dx - dot.r
            y: root.wave(dot.dx, dot.fi) - dot.r
            opacity: (1 - dot.t) * root.live
            visible: root.busy && dot.t > 0

            SequentialAnimation {
                running: root.busy
                loops: Animation.Infinite
                PauseAnimation { duration: dot.wait }
                NumberAnimation { target: dot; property: "t"; from: 0; to: 1; duration: dot.life }
            }
        }
    }

    // ---------- Orbe de la punta ----------
    readonly property real haloR: (11 + 2 * root.flick) * (0.6 + 0.4 * root.live)
    readonly property real coreR: 3.2 * (0.7 + 0.3 * root.live)

    Shape {
        x: -1
        width: 1
        height: 1
        visible: !root.dim
        opacity: root.live
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: 0; centerY: 0; centerRadius: root.haloR
                focalX: 0; focalY: 0
                GradientStop { position: 0;   color: root.withAlpha(root.white, 0.95) }
                GradientStop { position: 0.35; color: root.withAlpha(root.glow, 0.6) }
                GradientStop { position: 1;   color: root.withAlpha(root.tint, 0) }
            }
            PathSvg {
                path: {
                    const r = root.haloR;
                    return "M " + (-r) + " 0 A " + r + " " + r + " 0 1 0 " + r + " 0 A " + r + " " + r + " 0 1 0 " + (-r) + " 0 Z";
                }
            }
        }
    }

    // Núcleo (apagado: punto del color apagado)
    Rectangle {
        width: root.coreR * 2
        height: root.coreR * 2
        radius: root.coreR
        x: -1 - root.coreR
        y: -root.coreR
        color: root.dim ? root.dimColor : root.mixc(root.dimColor, root.white, root.live)
    }
}
