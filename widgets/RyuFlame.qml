import QtQuick
import Quickshell
import Quickshell.Io
import qs.theme

// ============================================================
//  Tatsu · Llama del motivo Ryu que flamea (4.6)
//  Usa assets/workspaces/ryu-flame.svg (la misma de los
//  escritorios): rellena (filled) o solo la silueta exterior.
//
//  flicker → flamea de verdad, no late: se mece de lado
//            (rotación desde la base), estira y encoge la punta
//            de forma desigual y varía un poco su brillo. Cada
//            llama tiene sus propios ritmos al azar, así nunca
//            se mueven todas iguales.
//  alarm   → batería baja: sigue flameando, pero se aviva y se
//            apaga a ratos (como sin combustible).
//  El color debe ser opaco (el SVG no acepta transparencia):
//  para atenuar se usa opacity.
// ============================================================

Item {
    id: root

    property bool filled: true
    property color color: Theme.primary
    property bool flicker: true
    property bool alarm: false
    property int size: 20

    implicitWidth: root.size
    implicitHeight: root.size

    // ---------- Plantilla (la llama de los escritorios) ----------
    FileView {
        id: tpl
        path: Quickshell.shellDir + "/assets/workspaces/ryu-flame.svg"
        blockLoading: true
        printErrors: false
    }

    readonly property string svgText: {
        const t = tpl.text();
        if (!t) return "";
        const c = String(root.color);
        return t.split("#FILL00").join(root.filled ? c : "none")
                .split("#LINE00").join(root.filled ? "none" : c);
    }

    // ---------- Movimiento ----------
    readonly property bool animating: root.flicker && root.visible && !!Window.window && Window.window.visible
    property real rot: 0          // vaivén (grados)
    property real sx: 1           // ancho
    property real sy: 1           // alto (la punta)
    property real glow: 1         // brillo

    // Ritmos propios de esta llama (se eligen una vez, al azar)
    readonly property real swayMs: 1100 + Math.random() * 900
    readonly property real lickMs: 550 + Math.random() * 350
    readonly property real glowMs: 700 + Math.random() * 600

    onAnimatingChanged: {
        if (!root.animating) {
            root.rot = 0; root.sx = 1; root.sy = 1; root.glow = 1;
        }
    }

    // Vaivén de lado
    SequentialAnimation on rot {
        running: root.animating
        loops: Animation.Infinite
        NumberAnimation { to: 5;  duration: root.swayMs * 0.20; easing.type: Easing.InOutSine }
        NumberAnimation { to: -3; duration: root.swayMs * 0.25; easing.type: Easing.InOutSine }
        NumberAnimation { to: 6;  duration: root.swayMs * 0.15; easing.type: Easing.InOutSine }
        NumberAnimation { to: -5; duration: root.swayMs * 0.20; easing.type: Easing.InOutSine }
        NumberAnimation { to: 0;  duration: root.swayMs * 0.20; easing.type: Easing.InOutSine }
    }

    // La punta se estira y encoge, desigual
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

    // Brillo: leve titileo normal · se aviva y se apaga con alarma
    SequentialAnimation on glow {
        running: root.animating && !root.alarm
        loops: Animation.Infinite
        NumberAnimation { to: 0.82; duration: root.glowMs * 0.23 }
        NumberAnimation { to: 0.97; duration: root.glowMs * 0.18 }
        NumberAnimation { to: 0.86; duration: root.glowMs * 0.17 }
        NumberAnimation { to: 1.00; duration: root.glowMs * 0.42 }
    }
    SequentialAnimation on glow {
        running: root.animating && root.alarm
        loops: Animation.Infinite
        NumberAnimation { to: 0.35; duration: 600; easing.type: Easing.InOutSine }
        NumberAnimation { to: 1.00; duration: 600; easing.type: Easing.InOutSine }
    }

    Image {
        anchors.fill: parent
        sourceSize.width: root.size * 2
        sourceSize.height: root.size * 2
        fillMode: Image.PreserveAspectFit
        smooth: true
        visible: root.svgText !== ""
        source: root.svgText === "" ? ""
              : "data:image/svg+xml;charset=utf-8," + encodeURIComponent(root.svgText)
        opacity: root.glow

        // Todo se mueve desde la base de la llama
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
    }
}