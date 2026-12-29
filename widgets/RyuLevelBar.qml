import QtQuick
import qs.theme
import qs.widgets

// ============================================================
//  Tatsu · RyuLevelBar — ÚNICA barra de nivel de todo el shell
//  Volumen, micrófono, brillo, reproductor, batería, etc.
//  Cualquier barra nueva usa este componente. No se dibujan
//  barras en otro sitio.
//
//  Estilos (appearance.levelBarStyle en settings.json):
//    flame (por defecto) · llama en la punta, relleno quemado con
//                          punta incandescente, estela y chispas
//    pulsar              · destello con rayos, haz de luz y anillos
//    comet               · orbe luminoso con filamentos ondulantes
//    standard                · barra de color pleno, sin efectos
//
//  Uso:
//    value        0 a 1
//    vertical     false = horizontal · true = de abajo hacia arriba
//    tint         color (Brillo = tertiary, Volumen = primary,
//                 Micrófono = secondary)
//    muted        silencio (o dormido): todo apagado
//    alarm        batería baja: la punta se aviva y se apaga
//    interactive  false = solo muestra (sin clic, arrastre ni rueda)
//    wheelEnabled rueda ± 5 %
//    flame        false = sin efectos aunque el estilo los tenga
//    alwaysSparks true = chispas/anillos siempre (mouse); si no,
//                 solo mientras se usa o cambia el valor
//
//    calm         true = quieta; solo se mueve con el mouse encima, al
//                 usarla o si engaged es true (Ajustes, 5.7)
//
//  Señales: dragged(v) mientras se mueve · committed(v) al soltar
//  y con la rueda.
// ============================================================

Item {
    id: root

    // ---------------- ESTILO ESTÁNDAR ----------------
    // Se cambia aquí y se aplica en todo el shell.
    readonly property int styleLine: 5            // grosor de la barra (px)
    readonly property real styleTrackAlpha: 0.18  // transparencia de la pista
    readonly property real styleMutedAlpha: 0.35  // relleno en silencio (estilo lisa)
    readonly property int styleFlameSize: 20      // tamaño de la llama (px)
    readonly property int styleTailLength: 22     // estela de la mecha (px, + parpadeo)
    readonly property int styleHotLength: 22      // tramo incandescente (px)
    readonly property int styleVividLength: 46    // tramo de color vivo (px)
    readonly property int styleSparkHoldMs: 1500  // chispas tras un cambio
    // --------------------------------------------------

    property real value: 0
    property bool vertical: false
    property bool interactive: true
    property bool wheelEnabled: true
    property bool muted: false
    property bool alarm: false
    property color tint: Theme.primary
    property bool flame: true
    property bool alwaysSparks: false
    property bool calm: false
    property bool engaged: false
    readonly property bool still: root.calm && !root.engaged && !calmHover.hovered && !root.active && !area.pressed
    property int flameSize: root.styleFlameSize
    readonly property bool pressed: area.pressed
    signal dragged(real v)
    signal committed(real v)

    implicitWidth: root.vertical ? 28 : 200
    implicitHeight: root.vertical ? 120 : 24

    // Mientras se arrastra manda el mouse
    property real dragValue: 0
    readonly property real shownValue: Math.max(0, Math.min(1, area.pressed ? root.dragValue : root.value))

    // ---------- Estilo activo ----------
    property string styleOverride: ""
    readonly property string barStyle: root.styleOverride !== "" ? root.styleOverride : Theme.levelBarStyle
    readonly property bool showFlame: root.flame && root.barStyle !== "standard" && root.barStyle !== "pulsar" && root.barStyle !== "comet"
    readonly property bool showFlare: root.flame && root.barStyle === "pulsar"
    readonly property bool showCurrent: root.flame && root.barStyle === "comet"
    readonly property bool fx: root.showFlame || root.showFlare || root.showCurrent
    readonly property bool dim: root.muted || root.shownValue <= 0

    // Actividad (para chispas y anillos)
    property bool active: false
    onValueChanged: { root.active = true; activeTimer.restart(); }
    Timer {
        id: activeTimer
        interval: root.styleSparkHoldMs
        onTriggered: root.active = false
    }
    readonly property bool sparksOn: root.alwaysSparks || root.active || area.pressed

    // ---------- Medidas ----------
    readonly property int line: root.styleLine
    readonly property int padLow: root.vertical ? 0 : (root.fx ? Math.round(root.flameSize / 2) : 0)
    readonly property int padHigh: root.vertical ? (root.fx ? root.flameSize : 0)
    : (root.fx ? Math.round(root.flameSize / 2) : 0)
    readonly property real span: (root.vertical ? root.height : root.width) - root.padLow - root.padHigh
    readonly property real fillLength: Math.max(root.line, root.span * root.shownValue)
    readonly property real lineX: Math.round((root.width - root.line) / 2)
    readonly property real lineY: Math.round((root.height - root.line) / 2)
    // Punta del relleno
    readonly property real tipX: root.padLow + root.span * root.shownValue
    readonly property real tipY: root.height - root.padLow - root.span * root.shownValue

    // ---------- Colores de los estilos con efectos ----------
    readonly property color white: "#FFFFFF"
    function mixc(a, b, k) {
        return Qt.rgba(a.r + (b.r - a.r) * k, a.g + (b.g - a.g) * k, a.b + (b.b - a.b) * k, 1);
    }
    readonly property real live: root.showCurrent ? fx3.live : (root.showFlare ? fx2.live : fl.live)
    readonly property real flick: root.showCurrent ? fx3.flick : (root.showFlare ? fx2.flick : fl.flick)
    readonly property color burnt0: Qt.darker(root.tint, 1.9)
    readonly property color burnt1: Qt.darker(root.tint, 1.45)
    readonly property color vivid: root.mixc(root.burnt1, root.tint, root.live)
    readonly property color hot: root.mixc(root.burnt1, root.mixc(root.tint, root.white, 0.2 * root.flick), root.live)
    readonly property real o1: Math.max(0, (root.fillLength - root.styleVividLength) / root.fillLength)
    readonly property real o2: Math.max(0, (root.fillLength - root.styleHotLength) / root.fillLength)
    // Posición dentro del relleno, contada desde el inicio de la barra
    function gpos(f) { return root.vertical ? 1 - f : f; }

    // Pista
    Rectangle {
        x: root.vertical ? root.lineX : root.padLow
        y: root.vertical ? root.padHigh : root.lineY
        width: root.vertical ? root.line : root.span
        height: root.vertical ? root.span : root.line
        radius: root.line / 2
        color: Theme.alpha(root.tint, root.styleTrackAlpha)
    }

    // Relleno
    Rectangle {
        x: root.vertical ? root.lineX : root.padLow
        y: root.vertical ? root.height - root.padLow - height : root.lineY
        width: root.vertical ? root.line : root.fillLength
        height: root.vertical ? root.fillLength : root.line
        radius: root.line / 2
        visible: root.shownValue > 0
        color: root.fx ? fl.dimColor
        : (root.muted ? Theme.alpha(root.tint, root.styleMutedAlpha) : root.tint)
        gradient: root.fx && !root.dim ? fire : null

        Behavior on width {
            enabled: !root.vertical && !area.pressed
            NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
        }
        Behavior on height {
            enabled: root.vertical && !area.pressed
            NumberAnimation { duration: Theme.anim.fast; easing.type: Theme.anim.easing }
        }
    }

    // Degradado: quemado → color vivo → incandescente junto a la punta
    Gradient {
        id: fire
        orientation: root.vertical ? Gradient.Vertical : Gradient.Horizontal
        GradientStop { position: root.gpos(0);       color: root.burnt0 }
        GradientStop { position: root.gpos(root.o1); color: root.burnt1 }
        GradientStop { position: root.gpos(root.o2); color: root.vivid }
        GradientStop { position: root.gpos(1);       color: root.hot }
    }

    // Estela de la mecha (dentro del ancho de la barra)
    Rectangle {
        readonly property real len: Math.min(root.fillLength, root.styleTailLength + 8 * root.flick)
        visible: root.showFlame && !root.dim
        x: root.vertical ? root.lineX : root.tipX - 2 - len
        y: root.vertical ? root.tipY + 2 : root.lineY
        width: root.vertical ? root.line : len
        height: root.vertical ? len : root.line
        radius: root.line / 2
        opacity: (0.3 + 0.2 * root.flick) * root.live
        gradient: Gradient {
            orientation: root.vertical ? Gradient.Vertical : Gradient.Horizontal
            GradientStop { position: root.vertical ? 0 : 1;     color: Qt.rgba(1, 1, 1, 1) }
            GradientStop { position: root.vertical ? 0.3 : 0.7; color: Qt.rgba(1, 0.886, 0.839, 0.6) }
            GradientStop { position: root.vertical ? 1 : 0;     color: Qt.rgba(root.tint.r, root.tint.g, root.tint.b, 0) }
        }
    }

    // Estilo mecha: llama asentada en la punta
    RyuLevelFlame {
        id: fl
        visible: root.showFlame
        size: root.flameSize
        tint: root.tint
        dim: root.dim
        alarm: root.alarm
        vertical: root.vertical
        sparks: root.sparksOn
        still: root.still
        x: root.vertical ? Math.round((root.width - width) / 2)
        : Math.round(root.tipX - width / 2)
        y: root.vertical ? Math.round(root.tipY + 5 - root.flameSize * 0.95)
        : Math.round(root.lineY + root.line + 0.5 - root.flameSize * 0.95)
    }

    // Estilo destello: punta con rayos, haz y anillos
    RyuLevelFlare {
        id: fx2
        visible: root.showFlare
        tint: root.tint
        dim: root.dim
        alarm: root.alarm
        vertical: root.vertical
        sparks: root.sparksOn
        still: root.still
        length: root.fillLength
        x: root.vertical ? root.width / 2 : root.tipX
        y: root.vertical ? root.tipY : root.lineY + root.line / 2
    }

    // Estilo corriente: orbe luminoso con filamentos ondulantes
    RyuLevelCurrent {
        id: fx3
        visible: root.showCurrent
        tint: root.tint
        dim: root.dim
        alarm: root.alarm
        vertical: root.vertical
        sparks: root.sparksOn
        still: root.still
        length: root.fillLength
        x: root.vertical ? root.width / 2 : root.tipX
        y: root.vertical ? root.tipY : root.lineY + root.line / 2
    }

    HoverHandler {
        id: calmHover
        enabled: root.calm
    }

    MouseArea {
        id: area
        anchors.fill: parent
        enabled: root.interactive
        cursorShape: Qt.PointingHandCursor
        preventStealing: true

        function valueAt(mouse) {
            const v = root.vertical ? (root.height - root.padLow - mouse.y) / root.span
            : (mouse.x - root.padLow) / root.span;
            return Math.max(0, Math.min(1, v));
        }

        onPressed: mouse => { root.dragValue = valueAt(mouse); root.dragged(root.dragValue); }
        onPositionChanged: mouse => {
            if (!pressed) return;
            root.dragValue = valueAt(mouse);
            root.dragged(root.dragValue);
        }
        onReleased: root.committed(root.dragValue)
        onWheel: wheel => {
            if (!root.wheelEnabled) { wheel.accepted = false; return; }
            const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
            root.committed(Math.max(0, Math.min(1, root.value + step)));
        }
    }
}
