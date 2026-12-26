import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.theme
import qs.services
import qs.widgets

// ============================================================
//  Tatsu · Diseño Ryūketsu (por defecto)
//  Una capa del tamaño de la pantalla que dibuja el marco:
//  la barra en el borde elegido y bordes finos en los otros
//  tres, con esquinas internas curvas y borde de color.
//
//  Menú del sistema: al pasar el mouse por pulso, volumen,
//  Bluetooth o red, los íconos se esconden, las pestañas se
//  dibujan en la barra (creciendo hacia el lado contrario al
//  logo) y el panel se estira desde la barra hacia el
//  escritorio. Todo es UNA sola forma: sin uniones ni líneas.
//  Bandeja y campana no se esconden: las pestañas las empujan
//  y quedan justo antes de la primera pestaña.
//  Se recoge 350 ms después de sacar el mouse de la zona de
//  pestañas y del panel.
//
//  Calendario (4.7): al pasar el mouse por el reloj sale otra
//  bolsa del marco, centrada bajo el reloj, que crece desde el
//  centro. Clic en el reloj → queda fijo hasta otro clic.
//  Calendario y menú del sistema no se abren a la vez.
//
//  Notificaciones (4.17): bolsa de un borde FINO del marco,
//  cerca de la esquina de arriba, solo en la pantalla principal:
//    · borde derecho (barra arriba, abajo o a la izquierda)
//    · borde izquierdo (barra a la derecha)
//  Se estira desde el marco hacia el escritorio con los globos
//  y, si está abierto, el historial de la campana (el mouse
//  sobre el historial lo mantiene abierto).
//  Mientras el menú del sistema está abierto se recoge (y el
//  tiempo de los globos se pausa) para no pisarse en esa esquina.
//
//  Avisos de volumen/brillo (4.9): bolsa del MISMO borde fino
//  lateral que las notificaciones, centrada en alto, solo en la
//  pantalla principal. Se estira desde el marco (desde el
//  centro) y el contenido entra deslizándose y aparece. Si hay
//  globos de notificación, se corre hacia abajo para no pisarlos.
//  Mouse encima → se queda; rueda/clic ajustan.
//
//  Reproductor (4.12): bolsa centrada del borde contrario a la
//  barra (con la barra a un lado, el de abajo). Se abre con el
//  mouse en ese borde, al centro; clic en zona libre → fijo.
//
//  El borde es una franja rellena entre dos contornos
//  paralelos (no un trazo): mismo grosor en rectas y curvas.
//
//  Solo la barra y los paneles abiertos reciben clics; el
//  resto deja pasar el mouse a las ventanas.
// ============================================================

PanelWindow {
    id: root

    required property var modelData
    screen: modelData

    // ---------- Medidas (salen del tema) ----------
    readonly property string pos: Theme.barPosition
    readonly property bool vertical: Theme.barVertical
    readonly property int barSize: BarPanels.barHidden ? root.thin : Theme.size.barHeight
    readonly property int thin: Theme.size.frame
    readonly property int innerRadius: Theme.radius.xl
    readonly property int margin: Theme.spacing.lg

    readonly property int edgeTop: pos === "top" ? barSize : thin
    readonly property int edgeBottom: pos === "bottom" ? barSize : thin
    readonly property int edgeLeft: pos === "left" ? barSize : thin
    readonly property int edgeRight: pos === "right" ? barSize : thin

    // ---------- Menú del sistema: estado ----------
    property bool menuShown: false
    property string menuTab: "pul"
    property real progress: root.menuShown ? 1 : 0
    Behavior on progress {
        NumberAnimation { duration: Theme.anim.slow; easing.type: Theme.anim.easing }
    }

    // Panel abierto con el teclado (solo en el monitor del mouse)
    readonly property string keyTab: BarPanels.screenName === root.modelData.name ? BarPanels.tab : ""
    onKeyTabChanged: if (root.keyTab !== "") root.openMenu(root.keyTab)
    Connections {
        target: root
        function onMenuShownChanged() {
            if (!root.menuShown && root.keyTab !== "") BarPanels.close();
        }
    }

    // Apuntes para el vigía (5.7)
    function logMenu() { if (root.menuShown) PanelLog.noteTab(root.menuTab); }
    Connections {
        target: root
        function onMenuShownChanged() { Qt.callLater(root.logMenu); }
        function onMenuTabChanged() { Qt.callLater(root.logMenu); }
        function onCalShownChanged() { if (root.calShown) PanelLog.note("Calendario"); }
        function onPlayerShownChanged() { if (root.playerShown) PanelLog.note("Reproductor"); }
    }
    readonly property bool menuWanted: !root.ovShown
        && (zoneHover.hovered || drawerHover.hovered || root.keyTab !== "")

    function openMenu(key) {
        if (root.ovShown) return;
        closeTimer.stop();
        // El calendario se cierra (y se suelta si estaba fijo)
        calCloseTimer.stop();
        clock.pinned = false;
        root.calShown = false;
        root.menuTab = key;
        root.menuShown = true;
    }

    onMenuWantedChanged: {
        if (root.menuWanted) closeTimer.stop();
        else if (root.menuShown) closeTimer.restart();
    }

    Timer {
        id: closeTimer
        interval: 350
        onTriggered: root.menuShown = false
    }

    // ---------- Calendario: estado ----------
    property bool calShown: false
    property real calProgress: root.calShown ? 1 : 0
    Behavior on calProgress {
        NumberAnimation { duration: Theme.anim.slow; easing.type: Theme.anim.easing }
    }

    readonly property bool calWanted: !root.ovShown && (clock.hovered || calHover.hovered || clock.pinned)

    onCalWantedChanged: {
        if (root.calWanted) {
            calCloseTimer.stop();
            // El menú del sistema se cierra
            closeTimer.stop();
            root.menuShown = false;
            root.calShown = true;
        } else if (root.calShown) {
            calCloseTimer.restart();
        }
    }

    Timer {
        id: calCloseTimer
        interval: 350
        onTriggered: root.calShown = false
    }

    // ---------- Reproductor: estado ----------
    readonly property bool playerOnTop: root.pos === "bottom"
    property bool playerShown: false
    property bool playerPinned: false
    property real playerProgress: root.playerShown ? 1 : 0
    Behavior on playerProgress {
        NumberAnimation { duration: Theme.anim.slow; easing.type: Theme.anim.easing }
    }

    readonly property bool playerWanted: playerEdgeHover.hovered || playerHover.hovered
                                         || root.playerPinned || playerPage.dragging

    onPlayerWantedChanged: {
        if (root.playerWanted) {
            playerCloseTimer.stop();
            if (!root.playerShown) playerOpenTimer.restart();
        } else {
            playerOpenTimer.stop();
            playerCloseTimer.restart();
        }
    }

    // Espera corta: evita abrirlo al pasar de largo
    Timer {
        id: playerOpenTimer
        interval: 150
        onTriggered: root.playerShown = true
    }
    Timer {
        id: playerCloseTimer
        interval: 350
        onTriggered: root.playerShown = false
    }

    // ---------- Overview (Super+Tab): estado y medidas ----------
    readonly property bool ovHere: root.modelData.name === Overview.screenName
    readonly property bool ovShown: root.ovHere && Overview.shown
    property real ovProgress: root.ovShown ? 1 : 0
    Behavior on ovProgress {
        NumberAnimation { duration: Theme.anim.slow; easing.type: Theme.anim.easing }
    }

    readonly property real ovUnit: Math.min(frame.width, frame.height) / 1440
    // Con la barra vertical la bolsa del overview cuelga del borde superior
    readonly property string ovPos: root.vertical ? "top" : root.pos
    readonly property real ovCenter: (root.edgeLeft + frame.width - root.edgeRight) / 2
    readonly property real ovAlong: ovPage.implicitWidth + root.pad * 2
    readonly property real ovDepth: ovPage.implicitHeight + root.pad * 2
    readonly property real ovDepthNow: root.ovProgress * root.ovDepth
    readonly property real ovA0: root.ovCenter - root.ovProgress * root.ovAlong / 2
    readonly property real ovA1: root.ovCenter + root.ovProgress * root.ovAlong / 2

    // ---------- Notificaciones: estado ----------
    readonly property bool notifHere: Notifications.isMainScreen(root.modelData)
    readonly property bool notifLeft: root.pos === "right"          // barra a la derecha → borde izquierdo
    readonly property bool notifBlocked: root.progress > 0.01       // menú del sistema abierto
    readonly property bool notifWanted: root.notifHere && !root.notifBlocked
                                        && (notifColumn.height > 2 || Notifications.historyOpen)
    property real notifProgress: root.notifWanted ? 1 : 0
    Behavior on notifProgress {
        NumberAnimation { duration: Theme.anim.slow; easing.type: Theme.anim.easing }
    }

    // ---------- Avisos de volumen/brillo: estado ----------
    readonly property bool osdWanted: root.notifHere && Osd.shown
    property real osdProgress: root.osdWanted ? 1 : 0
    Behavior on osdProgress {
        NumberAnimation { duration: Theme.anim.slow; easing.type: Theme.anim.easing }
    }

    Component.onDestruction: {
        if (root.notifHere) {
            Notifications.historyHovered = false;
            Osd.hovered = false;
        }
    }

    // ---------- Menú del sistema: medidas ----------
    readonly property int pad: Theme.spacing.lg
    readonly property int logoGap: 40

    // Inicio del logo, medido a lo largo de la barra
    readonly property real logoStart: root.vertical
        ? endSection.y + indicators.y + indicators.powerItem.y
        : endSection.x + indicators.x + indicators.powerItem.x

    readonly property real tabsLength: root.vertical ? tabs.implicitHeight : tabs.implicitWidth
    readonly property real menuEnd: root.logoStart - root.logoGap

    // Inicio de las pestañas (crece con el menú) y final de la campana
    readonly property real tabsStart: root.menuEnd - root.progress * root.tabsLength
    readonly property real leadEnd: root.vertical
        ? endSection.y + indicators.y + indicators.leadEnd
        : endSection.x + indicators.x + indicators.leadEnd

    // Largo (a lo largo de la barra) y fondo (hacia el escritorio) del panel
    readonly property real targetAlong: root.vertical
        ? Math.max(root.tabsLength, page.implicitHeight + root.pad * 2)
        : Math.max(root.tabsLength, page.implicitWidth + root.pad * 2)
    readonly property real targetDepth: root.vertical
        ? page.implicitWidth + root.pad * 2
        : page.implicitHeight + root.pad * 2

    property real along: root.targetAlong
    property real depth: root.targetDepth
    Behavior on along { NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing } }
    Behavior on depth { NumberAnimation { duration: Theme.anim.normal; easing.type: Theme.anim.easing } }

    readonly property real drawerDepth: root.progress * root.depth
    readonly property real drawerA1: root.menuEnd
    readonly property real drawerA0: root.menuEnd - root.progress * root.along

    // ---------- Calendario: medidas ----------
    // Centro del reloj a lo largo de la barra
    readonly property real calCenter: root.vertical ? clock.y + clock.height / 2
                                                    : clock.x + clock.width / 2
    readonly property real calAlong: root.vertical ? calPage.implicitHeight + root.pad * 2
                                                   : calPage.implicitWidth + root.pad * 2
    readonly property real calDepth: root.vertical ? calPage.implicitWidth + root.pad * 2
                                                   : calPage.implicitHeight + root.pad * 2

    readonly property real calDepthNow: root.calProgress * root.calDepth
    readonly property real calA0: root.calCenter - root.calProgress * root.calAlong / 2
    readonly property real calA1: root.calCenter + root.calProgress * root.calAlong / 2

    // ---------- Reproductor: medidas ----------
    readonly property real playerCenter: (root.edgeLeft + frame.width - root.edgeRight) / 2
    readonly property real playerAlong: playerPage.implicitWidth + root.pad * 2
    readonly property real playerDepth: playerPage.implicitHeight + root.pad * 2
    readonly property real playerDepthNow: root.playerProgress * root.playerDepth
    readonly property real playerA0: root.playerCenter - root.playerProgress * root.playerAlong / 2
    readonly property real playerA1: root.playerCenter + root.playerProgress * root.playerAlong / 2

    // ---------- Notificaciones: medidas (borde fino lateral) ----------
    readonly property int notifPad: Theme.spacing.sm
    readonly property real notifDepth: Notifications.cardWidth + root.notifPad * 2
    readonly property real notifDepthNow: root.notifProgress * root.notifDepth
    readonly property real notifA0: root.edgeTop + 30
    readonly property real notifAlong: notifColumn.height + root.notifPad * 2
    readonly property real notifA1: root.notifA0 + root.notifAlong

    // ---------- Avisos: medidas (mismo borde que las notificaciones) ----------
    readonly property real osdAlong: osdPage.implicitHeight + root.pad * 2
    readonly property real osdDepth: osdPage.implicitWidth + root.pad * 2
    readonly property real osdDepthNow: root.osdProgress * root.osdDepth
    // Centro del borde lateral; más abajo si los globos llegan hasta ahí
    readonly property real osdCenter: {
        const top = root.edgeTop, bottom = frame.height - root.edgeBottom;
        let c = (top + bottom) / 2;
        if (root.notifProgress > 0.01) c = Math.max(c, root.notifA1 + 24 + root.osdAlong / 2);
        return Math.min(c, bottom - root.innerRadius - 24 - root.osdAlong / 2);
    }
    readonly property real osdA0: root.osdCenter - root.osdProgress * root.osdAlong / 2
    readonly property real osdA1: root.osdCenter + root.osdProgress * root.osdAlong / 2

    // Opacidad del relleno: pasa a sólido con cualquier panel abierto
    readonly property real solidness: Math.max(root.progress, root.calProgress, root.notifProgress, root.osdProgress, root.playerProgress, root.ovProgress)

    // ---------- Ventana ----------
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {
        Region { item: barArea }
        Region { item: drawerBox }
        Region { item: calBox }
        Region { item: notifBox }
        Region { item: osdBox }
        Region { item: playerEdge }
        Region { item: playerBox }
        Region { item: ovBox }
        Region { item: ovCatcher }
    }

    WlrLayershell.namespace: "dock"
    WlrLayershell.layer: root.progress > 0 || root.calProgress > 0 || root.playerProgress > 0 || root.ovProgress > 0 || root.notifProgress > 0 || root.osdProgress > 0 ? WlrLayer.Top : WlrLayer.Bottom

    // Desenfoque detrás del marco y la barra, sin el centro (ajuste Desenfoque)
    BackgroundEffect.blurRegion: Theme.blurStrength > 0 && Theme.surfaceStyle !== "transparent" ? frameRegion : null
    Region {
        id: frameRegion
        width: root.width
        height: root.height
        Region {
            intersection: Intersection.Subtract
            radius: root.innerRadius
            x: root.edgeLeft
            y: root.edgeTop
            width: root.width - root.edgeLeft - root.edgeRight
            height: root.height - root.edgeTop - root.edgeBottom
        }
    }
    WlrLayershell.keyboardFocus: root.ovShown ? WlrKeyboardFocus.Exclusive : root.menuShown && root.menuTab === "net" ? WlrKeyboardFocus.OnDemand : root.calShown && calPage.wantsKeyboard ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    // ---------- Contorno del hueco interior (con las bolsas) ----------
    // inset = cuánto se mete el contorno hacia dentro del hueco.
    //   0      → borde exterior del hueco (relleno de la barra)
    //   grosor → contorno paralelo; entre los dos queda el borde.
    // Cada curva ajusta su radio para que la franja sea pareja.
    // En el borde de la barra puede haber dos bolsas (menú del
    // sistema y calendario) y en un borde fino lateral la de las
    // notificaciones; se dibujan en orden y sin pisarse.
    function innerPath(inset) {
        const W = frame.width, H = frame.height;
        const L = root.edgeLeft + inset, T = root.edgeTop + inset;
        const R = W - root.edgeRight - inset, B = H - root.edgeBottom - inset;
        const r = root.innerRadius - inset;
        const n = v => v.toFixed(2);

        // Una bolsa (s = distancia desde el inicio del borde, d = fondo)
        function bump(S, e, nv, s0, s1, d, len, minS) {
            d = Math.round(d);
            s0 = Math.round(s0);
            s1 = Math.round(s1);
            if (d < 0.5 || s1 - s0 < 1) return { p: "", end: minS };
            const f0 = Math.min(12, d / 2);
            const rb0 = Math.min(12, d / 2, (s1 - s0) / 2);
            const f = Math.max(0.01, f0 - inset);     // curva de unión (se cierra hacia el hueco)
            const rb = rb0 + inset;                   // esquinas del fondo (se abren hacia el hueco)
            s0 -= inset;
            s1 += inset;
            s0 = Math.max(s0, r + f, minS + f);
            s1 = Math.min(s1, len - r - f);
            if (s1 <= s0) return { p: "", end: minS };
            const Q = (s, t) => n(S[0] + e[0] * s + nv[0] * t) + "," + n(S[1] + e[1] * s + nv[1] * t);
            const p = " L" + Q(s0 - f, 0)
                    + " A" + n(f) + "," + n(f) + " 0 0 1 " + Q(s0, f)
                    + " L" + Q(s0, d - rb)
                    + " A" + n(rb) + "," + n(rb) + " 0 0 0 " + Q(s0 + rb, d)
                    + " L" + Q(s1 - rb, d)
                    + " A" + n(rb) + "," + n(rb) + " 0 0 0 " + Q(s1, d - rb)
                    + " L" + Q(s1, f)
                    + " A" + n(f) + "," + n(f) + " 0 0 1 " + Q(s1 + f, 0);
            return { p: p, end: s1 + f };
        }

        // Todas las bolsas de un borde, en el orden en que se recorre
        // base = punto donde empieza el borde; rev = se recorre al revés
        function bumps(S, e, nv, len, base, rev, items) {
            const list = items.map(o => rev ? { s0: base - o.a1, s1: base - o.a0, d: o.d }
                                            : { s0: o.a0 - base, s1: o.a1 - base, d: o.d });
            list.sort((p, q) => p.s0 - q.s0);
            let out = "", minS = -1e9;
            for (let i = 0; i < list.length; i++) {
                const b = bump(S, e, nv, list[i].s0, list[i].s1, list[i].d, len, minS);
                out += b.p;
                minS = b.end;
            }
            return out;
        }

        const ovItems = [
            { a0: root.ovA0, a1: root.ovA1, d: root.ovDepthNow }
        ];
        const barItems = root.vertical ? [
            { a0: root.drawerA0, a1: root.drawerA1, d: root.drawerDepth },
            { a0: root.calA0, a1: root.calA1, d: root.calDepthNow }
        ] : [
            { a0: root.drawerA0, a1: root.drawerA1, d: root.drawerDepth },
            { a0: root.calA0, a1: root.calA1, d: root.calDepthNow },
            { a0: root.ovA0, a1: root.ovA1, d: root.ovDepthNow }
        ];
        const sideItems = [
            { a0: root.notifA0, a1: root.notifA1, d: root.notifDepthNow },
            { a0: root.osdA0, a1: root.osdA1, d: root.osdDepthNow }
        ];
        const playerItems = [
            { a0: root.playerA0, a1: root.playerA1, d: root.playerDepthNow }
        ];
        const rightItems = root.pos === "right" ? barItems : sideItems;
        const leftItems = root.pos === "left" ? barItems
                        : root.notifLeft ? sideItems
                        : [];

        let p = "M" + n(L + r) + "," + n(T);
        if (root.pos === "top" || root.playerOnTop || root.vertical)
            p += bumps([L, T], [1, 0], [0, 1], R - L, L, false,
                       (root.playerOnTop ? playerItems : root.pos === "top" ? barItems : [])
                       .concat(root.vertical ? ovItems : []));
        p += " L" + n(R - r) + "," + n(T) + " A" + n(r) + "," + n(r) + " 0 0 1 " + n(R) + "," + n(T + r);
        p += bumps([R, T], [0, 1], [-1, 0], B - T, T, false, rightItems);
        p += " L" + n(R) + "," + n(B - r) + " A" + n(r) + "," + n(r) + " 0 0 1 " + n(R - r) + "," + n(B);
        p += bumps([R, B], [-1, 0], [0, -1], R - L, R, true, root.pos === "bottom" ? barItems : playerItems);
        p += " L" + n(L + r) + "," + n(B) + " A" + n(r) + "," + n(r) + " 0 0 1 " + n(L) + "," + n(B - r);
        p += bumps([L, B], [0, -1], [1, 0], B - T, B, true, leftItems);
        p += " L" + n(L) + "," + n(T + r) + " A" + n(r) + "," + n(r) + " 0 0 1 " + n(L + r) + "," + n(T) + " Z";
        return p;
    }

    // ---------- Marco ----------
    Shape {
        id: frame
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer

        readonly property string outerHole: root.innerPath(0)
        readonly property string innerHole: root.innerPath(Theme.borderWidth)

        // Relleno: toda la pantalla menos el hueco interior
        ShapePath {
            fillColor: Theme.mix(Theme.barBackground, Theme.barSolid, root.solidness)
            strokeColor: "transparent"
            fillRule: ShapePath.OddEvenFill
            PathSvg {
                path: "M0,0 L" + frame.width + ",0 L" + frame.width + "," + frame.height
                      + " L0," + frame.height + " Z " + frame.outerHole
            }
        }

        // Borde de color: franja rellena entre los dos contornos
        ShapePath {
            fillColor: Theme.barBorder
            strokeColor: "transparent"
            fillRule: ShapePath.OddEvenFill
            PathSvg { path: frame.outerHole + " " + frame.innerHole }
        }
    }

    // ---------- Barra (zona que recibe clics) ----------
    Item {
        id: barArea
        opacity: BarPanels.barHidden ? 0 : 1
        enabled: !BarPanels.barHidden
        x: root.pos === "right" ? frame.width - root.barSize : 0
        y: root.pos === "bottom" ? frame.height - root.barSize : 0
        width: root.vertical ? root.barSize : frame.width
        height: root.vertical ? frame.height : root.barSize

        // Inicio (izquierda o arriba): escritorios
        BarSection {
            id: startSection
            vertical: root.vertical

            x: root.vertical ? Math.round((barArea.width - width) / 2) : root.margin
            y: root.vertical ? root.margin : Math.round((barArea.height - height) / 2)

            LauncherButton {}

            Workspaces {
                screenName: root.modelData.name
                vertical: root.vertical
            }
        }

        // Centro: reloj (hover → calendario, clic → fijo)
        Clock {
            id: clock
            open: root.calShown
            anchors.centerIn: parent
            vertical: root.vertical
        }

        // Final (derecha o abajo): indicadores del sistema
        BarSection {
            id: endSection
            vertical: root.vertical

            x: root.vertical ? Math.round((barArea.width - width) / 2) : barArea.width - width - root.margin
            y: root.vertical ? barArea.height - height - root.margin : Math.round((barArea.height - height) / 2)

            SystemIndicators {
                id: indicators
                vertical: root.vertical
                collapsed: root.menuShown || root.progress > 0.01
                // Bandeja y campana: justo antes de la primera pestaña
                leadShift: Math.min(0, root.tabsStart - Theme.spacing.md - root.leadEnd)
                onIconHovered: key => root.openMenu(key)
            }
        }

        // Zona del menú en la barra: desde la primera pestaña hasta el logo.
        // Las pestañas van DENTRO, así el mouse sobre ellas cuenta como zona.
        Item {
            id: zone
            enabled: root.menuShown
            visible: root.progress > 0.01

            readonly property real a0: root.tabsStart
            x: root.vertical ? 0 : zone.a0
            y: root.vertical ? zone.a0 : 0
            width: root.vertical ? barArea.width : root.logoStart - zone.a0
            height: root.vertical ? root.logoStart - zone.a0 : barArea.height

            HoverHandler { id: zoneHover }

            // Pestañas: crecen desde el logo hacia el otro lado
            Item {
                id: tabsBox
                clip: true
                opacity: root.progress

                readonly property real len: root.progress * root.tabsLength
                x: root.vertical ? Math.round((zone.width - tabs.width) / 2) : 0
                y: root.vertical ? 0 : Math.round((zone.height - tabs.height) / 2)
                width: root.vertical ? tabs.width : tabsBox.len
                height: root.vertical ? tabsBox.len : tabs.height

                SystemMenuTabs {
                    id: tabs
                    vertical: root.vertical
                    current: root.menuTab
                    onSelected: key => root.menuTab = key
                    // Pegadas al final (lado del logo)
                    x: root.vertical ? 0 : tabsBox.width - width
                    y: root.vertical ? tabsBox.height - height : 0
                }
            }
        }
    }

    // ---------- Panel del sistema (bolsa del marco) ----------
    Item {
        id: drawerBox
        clip: true
        visible: root.progress > 0.01

        readonly property real alongLen: root.drawerA1 - root.drawerA0
        x: root.pos === "left" ? root.edgeLeft
         : root.pos === "right" ? frame.width - root.edgeRight - root.drawerDepth
         : root.drawerA0
        y: root.pos === "top" ? root.edgeTop
         : root.pos === "bottom" ? frame.height - root.edgeBottom - root.drawerDepth
         : root.drawerA0
        width: root.vertical ? root.drawerDepth : drawerBox.alongLen
        height: root.vertical ? drawerBox.alongLen : root.drawerDepth

        HoverHandler { id: drawerHover }

        SystemMenuPage {
            id: page
            current: root.menuTab
            contentWidth: root.vertical ? 358 : root.tabsLength - root.pad * 2
            opacity: root.progress

            // Pegada al lado de la barra y al lado del logo
            x: root.pos === "right" ? drawerBox.width - root.pad - width
             : root.vertical ? root.pad
             : drawerBox.width - root.pad - width
            y: root.pos === "bottom" ? drawerBox.height - root.pad - height
             : root.vertical ? drawerBox.height - root.pad - height
             : root.pad
        }
    }

    // ---------- Calendario (bolsa del marco, centrada en el reloj) ----------
    Item {
        id: calBox
        clip: true
        visible: root.calProgress > 0.01

        readonly property real alongLen: root.calA1 - root.calA0
        x: root.pos === "left" ? root.edgeLeft
         : root.pos === "right" ? frame.width - root.edgeRight - root.calDepthNow
         : root.calA0
        y: root.pos === "top" ? root.edgeTop
         : root.pos === "bottom" ? frame.height - root.edgeBottom - root.calDepthNow
         : root.calA0
        width: root.vertical ? root.calDepthNow : calBox.alongLen
        height: root.vertical ? calBox.alongLen : root.calDepthNow

        HoverHandler { id: calHover }

        CalendarPage {
            id: calPage
            open: root.calShown
            opacity: root.calProgress

            // Centrado a lo largo de la barra, pegado al lado de la barra
            x: root.pos === "left" ? root.pad
             : root.pos === "right" ? calBox.width - root.pad - width
             : Math.round((calBox.width - width) / 2)
            y: root.pos === "top" ? root.pad
             : root.pos === "bottom" ? calBox.height - root.pad - height
             : Math.round((calBox.height - height) / 2)
        }
    }

    // ---------- Notificaciones (bolsa de un borde fino lateral) ----------
    Item {
        id: notifBox
        clip: true
        visible: root.notifProgress > 0.01

        x: root.notifLeft ? root.edgeLeft : frame.width - root.edgeRight - root.notifDepthNow
        y: root.notifA0
        width: root.notifDepthNow
        height: root.notifAlong

        Column {
            id: notifColumn
            // Pegada al marco: sale desde el borde
            x: root.notifLeft ? root.notifPad : notifBox.width - root.notifPad - width
            y: root.notifPad
            width: Notifications.cardWidth
            opacity: root.notifProgress

            // Historial (campana)
            Item {
                id: notifHist
                width: parent.width

                property real open: Notifications.historyOpen ? 1 : 0
                Behavior on open {
                    NumberAnimation { duration: Theme.anim.slow; easing.type: Theme.anim.easing }
                }

                height: Math.round((histPage.implicitHeight + Theme.spacing.sm * 2) * notifHist.open)
                clip: true
                visible: notifHist.open > 0.01

                HoverHandler {
                    enabled: root.notifHere
                    onHoveredChanged: Notifications.historyHovered = hovered
                }

                NotificationHistory {
                    id: histPage
                    x: Theme.spacing.md
                    y: Theme.spacing.sm
                    opacity: notifHist.open
                }
            }

            // Globos
            Repeater {
                model: root.notifHere ? Notifications.popups : []

                NotificationCard {
                    required property var modelData
                    required property int index
                    notif: modelData
                    framed: false
                    divider: index > 0 || Notifications.historyOpen
                    paused: root.notifBlocked
                }
            }
        }
    }

    // ---------- Avisos de volumen/brillo (bolsa del borde lateral) ----------
    Item {
        id: osdBox
        clip: true
        visible: root.osdProgress > 0.01

        x: root.notifLeft ? root.edgeLeft : frame.width - root.edgeRight - root.osdDepthNow
        y: root.osdA0
        width: root.osdDepthNow
        height: root.osdA1 - root.osdA0

        HoverHandler {
            enabled: root.notifHere
            onHoveredChanged: Osd.hovered = hovered
        }

        OsdPage {
            id: osdPage
            opacity: root.osdProgress
            // Pegado al marco; entra deslizándose desde el borde
            readonly property real offset: (1 - root.osdProgress) * 24
            x: root.notifLeft ? root.pad - offset : osdBox.width - root.pad - width + offset
            y: Math.round((osdBox.height - height) / 2)
        }
    }

    // ---------- Reproductor: franja que lo abre ----------
    Item {
        id: playerEdge
        width: root.playerAlong
        height: root.thin
        x: Math.round(root.playerCenter - width / 2)
        y: root.playerOnTop ? 0 : frame.height - height

        HoverHandler { id: playerEdgeHover }
    }

    // ---------- Reproductor (bolsa centrada del borde contrario) ----------
    Item {
        id: playerBox
        clip: true
        visible: root.playerProgress > 0.01

        x: root.playerA0
        y: root.playerOnTop ? root.edgeTop : frame.height - root.edgeBottom - root.playerDepthNow
        width: root.playerA1 - root.playerA0
        height: root.playerDepthNow

        HoverHandler { id: playerHover }

        PlayerPage {
            id: playerPage
            open: root.playerShown
            pinned: root.playerPinned
            onPinToggle: root.playerPinned = !root.playerPinned
            opacity: root.playerProgress

            // Centrado, pegado al borde del que sale
            x: Math.round((playerBox.width - width) / 2)
            y: root.playerOnTop ? root.pad : playerBox.height - root.pad - height
        }
    }

    // ---------- Overview: al abrirse cierra calendario y menu ----------
    Connections {
        target: Overview
        function onShownChanged() {
            if (Overview.shown && root.ovHere) {
                closeTimer.stop();
                calCloseTimer.stop();
                clock.pinned = false;
                root.menuShown = false;
                root.calShown = false;
            }
        }
    }

    // ---------- Overview: un clic fuera lo cierra ----------
    Item {
        id: ovCatcher
        width: root.ovShown ? frame.width : 0
        height: root.ovShown ? frame.height : 0
        visible: root.ovShown

        MouseArea {
            anchors.fill: parent
            onClicked: Overview.close()
        }
    }

    // ---------- Overview (bolsa del marco, centrada) ----------
    Item {
        id: ovBox
        clip: true
        visible: root.ovProgress > 0.01

        readonly property real alongLen: root.ovA1 - root.ovA0
        x: root.ovA0
        y: root.ovPos === "top" ? root.edgeTop
        : frame.height - root.edgeBottom - root.ovDepthNow
        width: ovBox.alongLen
        height: root.ovDepthNow

        MouseArea {
            anchors.fill: parent
        }

        OverviewPage {
            id: ovPage
            unit: root.ovUnit
            contentW: frame.width * 0.40
            opacity: root.ovProgress

            x: Math.round((ovBox.width - width) / 2)
            y: root.ovPos === "top" ? root.pad
            : ovBox.height - root.pad - height
        }
    }
}
