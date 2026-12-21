import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.widgets

// Rueda de ajustes de Ryu Shell (Ryu 4.20k)
// Giro continuo + hexágono central que se expande con los controles.
PanelWindow {
    id: win

    // --- Pantalla ---------------------------------------------------
    function pickScreen() {
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++) {
            if (list[i].name === Wheel.screenName) return list[i];
        }
        return list[0];
    }
    screen: pickScreen()

    // --- Medidas ----------------------------------------------------
    readonly property real u: (win.screen ? win.screen.height : 1080) / 1080
    readonly property real arcR: 308 * u
    readonly property real discA: 600 * u   // radio horizontal del disco
    readonly property real discB: 420 * u   // radio vertical del disco
    readonly property int labelSide: Wheel.onRight ? -1 : 1

    // Margen = grosor del marco de Ryūketsu en el lado de la rueda (0 en los flotantes).
    readonly property real edgeMargin: Theme.barDesign === "ryuketsu" ? Theme.size.frame : 0

    // Tablas para 9 posiciones: s = -4 ... 4 (los de ±4 están fuera del arco,
    // escondidos detrás del borde: de ahí entran y salen los hexágonos).
    readonly property var radii: [44, 52, 62, 72, 86, 72, 62, 52, 44]
    readonly property var opac: [0.3, 0.5, 0.65, 0.85, 1, 0.85, 0.65, 0.5, 0.3]
    readonly property var angles: {
        const R = 308, gap = 24;
        const step = (a, b) => 2 * Math.asin((a + b + gap) / (2 * R));
        const c1 = step(86, 72);
        const c2 = c1 + step(72, 62);
        const c3 = c2 + step(62, 52);
        const c4 = c3 + step(52, 44);
        const f = (Math.PI / 2) / c3;   // el polo (s = ±3) queda en 90°
        return [-c4 * f, -c3 * f, -c2 * f, -c1 * f, 0, c1 * f, c2 * f, c3 * f, c4 * f];
    }

    // --- Apertura (0 = cerrada, 1 = abierta) ------------------------
    property real p: 0
    Connections {
        target: Wheel
        function onShownChanged() {
            expandAnim.stop();
            collapseAnim.stop();
            win.expanded = false;
            win.ex = 0;
            win.cont = 0;
            win.hop = 0;
            win.spin = 0;
            anim.stop();
            if (Wheel.shown) {
                follow.enabled = false;
                win.target = 0;
                follow.enabled = true;
            }
            anim.to = Wheel.shown ? 1 : 0;
            anim.duration = Wheel.shown ? 450 : 300;
            anim.start();
        }
    }
    NumberAnimation {
        id: anim
        target: win
        property: "p"
        easing.type: Easing.OutCubic
    }

    // --- Giro -------------------------------------------------------
    // target = hacia dónde va la rueda (en pasos); pos = dónde está ahora.
    property real target: 0
    property real pos: target
    Behavior on pos {
        id: follow
        NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
    }
    onPosChanged: {
        const n = Wheel.count;
        Wheel.selected = ((Math.round(pos) % n) + n) % n;
    }

    // Al dejar de mover el scroll, se asienta en el hexágono más cercano.
    Timer {
        id: snap
        interval: 140
        onTriggered: win.target = Math.round(win.target)
    }

    readonly property int base: Math.round(pos)
    readonly property real frac: pos - base

    function lerp(arr, s) {
        const c = Math.max(-4, Math.min(4, s)) + 4;
        const i = Math.min(7, Math.floor(c));
        const t = c - i;
        return arr[i] * (1 - t) + arr[i + 1] * t;
    }
    function mix(a, b, t) { return a + (b - a) * t; }
    function sOf(k) { return k - frac; }
    function secOf(k) {
        const n = Wheel.count;
        return Wheel.sections[(((base + k) % n) + n) % n];
    }
    function secAt(t) {
        const n = Wheel.count;
        return Wheel.sections[(((Math.round(t) % n) + n) % n)];
    }
    function rOf(k) { return lerp(radii, sOf(k)) * u * (0.3 + 0.7 * p); }
    function cxOf(k) {
        const d = arcR * Math.cos(lerp(angles, sOf(k))) * p;
        return Wheel.onRight ? win.width - d : d;
    }
    function cyOf(k) { return win.height / 2 + arcR * Math.sin(lerp(angles, sOf(k))) * p; }
    function opOf(k) { return lerp(opac, sOf(k)) * p; }
    function labelOn(k) { return Math.abs(sOf(k)) < 2.5; }
    function isCenter(k) { return Math.abs(sOf(k)) < 0.5; }

    // --- Hexágono expandido -----------------------------------------
    property bool expanded: false
    property real ex: 0          // 0 = es el hexágono central, 1 = totalmente expandido
    property real cont: 0        // opacidad del contenido (aparece al terminar de girar)
    property var expSec: null
    // Vista de la sección expandida (null si todavía no tiene controles)
    readonly property var view: !expSec ? null : (expSec.id === "toggles" ? togglesView : (expSec.id === "gaming" ? gamingView : (expSec.id === "dock" ? dockView : (expSec.id === "appearance" ? appearanceView : (expSec.id === "bar" ? barView : (expSec.id === "texts" ? textsView : (expSec.id === "time" ? timeView : (expSec.id === "desktop" ? desktopView : (expSec.id === "windows" ? windowsView : null)))))))))
    property real spin: 0        // vueltas: 0 a 1 = 3 vueltas completas
    property real hop: 0         // salto de tamaño (rebote de pelota)
    readonly property real panelR: 300 * u
    // Radio mayor de un hexágono: a ese tamaño se dibujan y el giro solo los escala
    readonly property real rMax: { let m = 0; for (let i = 0; i < radii.length; i++) m = Math.max(m, radii[i]); return m * u; }
    readonly property real panelCx: Wheel.onRight ? win.width - 700 * u : 700 * u

    // Atenúa los demás hexágonos; el central queda como fantasma.
    function dimOf(k) {
        const e = Math.min(ex, 1);
        return k === 0 ? 1 - 0.85 * e : 1 - 0.6 * e;
    }

    // Preferencias KDE y Todos los ajustes: no se expanden, abren su ventana.
    function launch(kind) {
        Wheel.openSettings(kind, Theme.spacing.sm, 0, 0, 0);   // ancho 0 = area libre con el margen del panel
    }

    function expand() {
        if (expanded || p < 0.95) return;
        snap.stop();
        target = Math.round(target);
        const sec = secAt(target);
        if (sec.id === "kde" || sec.id === "all") { launch(sec.id); return; }
        expSec = sec;
        expanded = true;
        collapseAnim.stop();
        expandAnim.restart();
    }
    function collapse() {
        if (!expanded) return;
        expanded = false;
        expandAnim.stop();
        spin = 0;
        collapseAnim.restart();
    }
    function pick(k) {
        if (expanded) return;
        if (k === 0) expand();
        else target = Math.round(pos) + k;
    }

    // Entrada en dos tiempos: (1) crece de pequeño a grande mientras viaja y da
    // 3 vueltas; (2) al acomodarse salta como una pelota; (3) aparecen los controles.
    SequentialAnimation {
        id: expandAnim
        ParallelAnimation {
            NumberAnimation { target: win; property: "ex"; to: 1; duration: 1000; easing.type: Easing.InOutQuad }
            NumberAnimation { target: win; property: "spin"; to: 1; duration: 1000; easing.type: Easing.InOutSine }
        }
        ParallelAnimation {
            SequentialAnimation {
                NumberAnimation { target: win; property: "hop"; to: 0.25; duration: 170; easing.type: Easing.OutQuad }
                NumberAnimation { target: win; property: "hop"; to: -0.10; duration: 170; easing.type: Easing.InQuad }
                NumberAnimation { target: win; property: "hop"; to: 0.07; duration: 120; easing.type: Easing.OutQuad }
                NumberAnimation { target: win; property: "hop"; to: -0.03; duration: 100; easing.type: Easing.InQuad }
                NumberAnimation { target: win; property: "hop"; to: 0.02; duration: 80; easing.type: Easing.OutQuad }
                NumberAnimation { target: win; property: "hop"; to: 0; duration: 70; easing.type: Easing.InOutQuad }
            }
            SequentialAnimation {
                PauseAnimation { duration: 520 }
                NumberAnimation { target: win; property: "cont"; to: 1; duration: 200 }
            }
        }
    }
    SequentialAnimation {
        id: collapseAnim
        NumberAnimation { target: win; property: "cont"; to: 0; duration: 120 }
        ParallelAnimation {
            NumberAnimation { target: win; property: "ex"; to: 0; duration: 300; easing.type: Easing.OutCubic }
            NumberAnimation { target: win; property: "hop"; to: 0; duration: 300 }
        }
    }

    // --- Ventana ----------------------------------------------------
    visible: Wheel.shown || p > 0
    color: "transparent"
    implicitWidth: 1100 * u
    exclusionMode: ExclusionMode.Ignore

    anchors {
        top: true
        bottom: true
        left: !Wheel.onRight
        right: Wheel.onRight
    }
    margins {
        left: Wheel.onRight ? 0 : win.edgeMargin
        right: Wheel.onRight ? win.edgeMargin : 0
    }

    WlrLayershell.namespace: "dock"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: (Wheel.shown && !win.regrab) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    // Sin desenfoque detrás del disco (el disco es invisible)
    BackgroundEffect.blurRegion: null
    Region {
        id: discRegion
        shape: RegionShape.Ellipse
        item: disc
    }

    // El disco, los hexágonos y el panel reciben el mouse; el resto deja pasar los clics.
    mask: Region {
        Region { shape: RegionShape.Ellipse; item: disc }
        Region { item: h0 }
        Region { item: h1 }
        Region { item: h2 }
        Region { item: h3 }
        Region { item: h4 }
        Region { item: h5 }
        Region { item: h6 }
        Region { item: h7 }
        Region { item: h8 }
        Region { item: panel }
    }

    property bool regrab: false
    Timer { id: regrabTimer; interval: 120; onTriggered: { win.regrab = false; checkTimer.restart(); } }
    Timer { id: checkTimer; interval: 700; onTriggered: { if (Wheel.shown && !keys.activeFocus) Wheel.close(); } }

    // --- Teclado y scroll -------------------------------------------
    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: { if (win.expanded) win.collapse(); else Wheel.close(); }
        Keys.onReturnPressed: { if (win.expanded) { if (win.view) win.view.activate(); } else win.expand(); }
        Keys.onEnterPressed: { if (win.expanded) { if (win.view) win.view.activate(); } else win.expand(); }
        Keys.onSpacePressed: { if (win.expanded && win.view) win.view.activate(); }
        onActiveFocusChanged: {
            if (activeFocus || !Wheel.shown) return;
            if (Date.now() - SettingsPanel.lastLive < 2500) { win.regrab = true; regrabTimer.restart(); }
            else Wheel.close();
        }
        Keys.onUpPressed: { if (win.expanded) { if (win.view) win.view.move(-1); } else win.target = Math.round(win.target) - 1; }
        Keys.onLeftPressed: { if (win.expanded) { if (win.view) { if (win.view.moveH) win.view.moveH(-1); else win.view.move(-1); } } else win.target = Math.round(win.target) - 1; }
        Keys.onDownPressed: { if (win.expanded) { if (win.view) win.view.move(1); } else win.target = Math.round(win.target) + 1; }
        Keys.onRightPressed: { if (win.expanded) { if (win.view) { if (win.view.moveH) win.view.moveH(1); else win.view.move(1); } } else win.target = Math.round(win.target) + 1; }

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                if (win.expanded) {
                    if (win.view && win.view.scrollBy) win.view.scrollBy(-event.angleDelta.y / 120 * 60 * win.u);
                    return;
                }
                win.target += -event.angleDelta.y / 120;
                snap.restart();
            }
        }
    }

    // --- Disco de fondo (media elipse pegada al borde, invisible) ---
    Item {
        id: disc
        width: 2 * win.discA * win.p
        height: 2 * win.discB * win.p
        x: Wheel.onRight ? win.width - width / 2 : -width / 2
        y: win.height / 2 - height / 2

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            ShapePath {
                fillColor: "transparent"
                strokeColor: "transparent"
                strokeWidth: 1
                startX: disc.width
                startY: disc.height / 2

                PathAngleArc {
                    centerX: disc.width / 2
                    centerY: disc.height / 2
                    radiusX: disc.width / 2
                    radiusY: disc.height / 2
                    startAngle: 0
                    sweepAngle: 360
                }
            }
        }
    }

    // --- Los 9 hexágonos (k = -4 ... 4; el 0 es el central) ---------
    WheelHex {
        id: h0
        r: win.rOf(-4); rBase: win.rMax; cx: win.cxOf(-4); cy: win.cyOf(-4)
        icon: win.secOf(-4).icon; label: win.secOf(-4).label
        showLabel: win.labelOn(-4); selected: win.isCenter(-4)
        labelSide: win.labelSide; opacity: win.opOf(-4) * win.dimOf(-4)
        onActivated: win.pick(-4)
    }
    WheelHex {
        id: h1
        r: win.rOf(-3); rBase: win.rMax; cx: win.cxOf(-3); cy: win.cyOf(-3)
        icon: win.secOf(-3).icon; label: win.secOf(-3).label
        showLabel: win.labelOn(-3); selected: win.isCenter(-3)
        labelSide: win.labelSide; opacity: win.opOf(-3) * win.dimOf(-3)
        onActivated: win.pick(-3)
    }
    WheelHex {
        id: h2
        r: win.rOf(-2); rBase: win.rMax; cx: win.cxOf(-2); cy: win.cyOf(-2)
        icon: win.secOf(-2).icon; label: win.secOf(-2).label
        showLabel: win.labelOn(-2); selected: win.isCenter(-2)
        labelSide: win.labelSide; opacity: win.opOf(-2) * win.dimOf(-2)
        onActivated: win.pick(-2)
    }
    WheelHex {
        id: h3
        r: win.rOf(-1); rBase: win.rMax; cx: win.cxOf(-1); cy: win.cyOf(-1)
        icon: win.secOf(-1).icon; label: win.secOf(-1).label
        showLabel: win.labelOn(-1); selected: win.isCenter(-1)
        labelSide: win.labelSide; opacity: win.opOf(-1) * win.dimOf(-1)
        onActivated: win.pick(-1)
    }
    WheelHex {
        id: h4
        r: win.rOf(0); rBase: win.rMax; cx: win.cxOf(0); cy: win.cyOf(0)
        icon: win.secOf(0).icon; label: win.secOf(0).label
        showLabel: win.labelOn(0); selected: win.isCenter(0)
        labelSide: win.labelSide; opacity: win.opOf(0) * win.dimOf(0)
        onActivated: win.pick(0)
    }
    WheelHex {
        id: h5
        r: win.rOf(1); rBase: win.rMax; cx: win.cxOf(1); cy: win.cyOf(1)
        icon: win.secOf(1).icon; label: win.secOf(1).label
        showLabel: win.labelOn(1); selected: win.isCenter(1)
        labelSide: win.labelSide; opacity: win.opOf(1) * win.dimOf(1)
        onActivated: win.pick(1)
    }
    WheelHex {
        id: h6
        r: win.rOf(2); rBase: win.rMax; cx: win.cxOf(2); cy: win.cyOf(2)
        icon: win.secOf(2).icon; label: win.secOf(2).label
        showLabel: win.labelOn(2); selected: win.isCenter(2)
        labelSide: win.labelSide; opacity: win.opOf(2) * win.dimOf(2)
        onActivated: win.pick(2)
    }
    WheelHex {
        id: h7
        r: win.rOf(3); rBase: win.rMax; cx: win.cxOf(3); cy: win.cyOf(3)
        icon: win.secOf(3).icon; label: win.secOf(3).label
        showLabel: win.labelOn(3); selected: win.isCenter(3)
        labelSide: win.labelSide; opacity: win.opOf(3) * win.dimOf(3)
        onActivated: win.pick(3)
    }
    WheelHex {
        id: h8
        r: win.rOf(4); rBase: win.rMax; cx: win.cxOf(4); cy: win.cyOf(4)
        icon: win.secOf(4).icon; label: win.secOf(4).label
        showLabel: win.labelOn(4); selected: win.isCenter(4)
        labelSide: win.labelSide; opacity: win.opOf(4) * win.dimOf(4)
        onActivated: win.pick(4)
    }

    // --- Hexágono expandido (sale del central) ----------------------
    WheelPanel {
        id: panel
        visible: win.ex > 0.001
        r: win.mix(win.rOf(0), win.panelR, win.ex) * (1 + win.hop)
        cx: win.mix(win.cxOf(0), win.panelCx, win.ex)
        cy: win.mix(win.cyOf(0), win.height / 2, win.ex)
        rot: 30 * win.ex + 1080 * win.spin
        contentOpacity: win.cont
        title: win.expSec ? win.expSec.label : ""
        icon: win.expSec ? win.expSec.icon : 0

        WheelToggles {
            id: togglesView
            anchors.fill: parent
            unit: win.u
            active: win.expanded && win.expSec !== null && win.expSec.id === "toggles"
            visible: win.expSec !== null && win.expSec.id === "toggles"
        }

        WheelGaming {
            id: gamingView
            anchors.fill: parent
            unit: win.u
            active: win.expanded && win.expSec !== null && win.expSec.id === "gaming"
            visible: win.expSec !== null && win.expSec.id === "gaming"
        }

        WheelDock {
            id: dockView
            anchors.fill: parent
            unit: win.u
            active: win.expanded && win.expSec !== null && win.expSec.id === "dock"
            visible: win.expSec !== null && win.expSec.id === "dock"
        }

        WheelAppearance {
            id: appearanceView
            anchors.fill: parent
            unit: win.u
            active: win.expanded && win.expSec !== null && win.expSec.id === "appearance"
            visible: win.expSec !== null && win.expSec.id === "appearance"
        }

        WheelBar {
            id: barView
            anchors.fill: parent
            unit: win.u
            active: win.expanded && win.expSec !== null && win.expSec.id === "bar"
            visible: win.expSec !== null && win.expSec.id === "bar"
        }

        WheelTexts {
            id: textsView
            anchors.fill: parent
            unit: win.u
            active: win.expanded && win.expSec !== null && win.expSec.id === "texts"
            visible: win.expSec !== null && win.expSec.id === "texts"
        }

        WheelTime {
            id: timeView
            anchors.fill: parent
            unit: win.u
            active: win.expanded && win.expSec !== null && win.expSec.id === "time"
            visible: win.expSec !== null && win.expSec.id === "time"
        }

        WheelDesktop {
            id: desktopView
            anchors.fill: parent
            unit: win.u
            active: win.expanded && win.expSec !== null && win.expSec.id === "desktop"
            visible: win.expSec !== null && win.expSec.id === "desktop"
        }

        WheelWindows {
            id: windowsView
            anchors.fill: parent
            unit: win.u
            active: win.expanded && win.expSec !== null && win.expSec.id === "windows"
            visible: win.expSec !== null && win.expSec.id === "windows"
        }
    }
}
